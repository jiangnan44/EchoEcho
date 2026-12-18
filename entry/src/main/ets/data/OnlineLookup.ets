import { Definition, LookupAction, LookupResult, Meaning, OnlineEntry, OnlineSense } from '../article/Lookup';
import { singleWord } from '../article/DictionarySearch';
import { Network, SourceBusy } from './Network';

export const DICTIONARY_SITE = 'https://freedictionaryapi.com/';
export const TRANSLATION_SITE = 'https://mymemory.translated.net/';
const WIKI = 'https://en.wiktionary.org/wiki/';
const WORD = /^[A-Za-z]+(?:'[A-Za-z]+)*$/;

interface Language {
  code: string;
}

interface Translation {
  language: Language;
  word: string;
}

interface Sense {
  definition: string;
  examples?: string[];
  translations?: Translation[];
  tags?: string[];
  subsenses?: Sense[];
}

interface Pronunciation {
  type: string;
  text: string;
  tags?: string[];
}

interface Entry {
  language: Language;
  partOfSpeech: string;
  pronunciations?: Pronunciation[];
  senses: Sense[];
}

interface Source {
  url: string;
}

interface DictionaryReply {
  word: string;
  entries: Entry[];
  source?: Source;
}

interface TranslationData {
  translatedText: string;
}

interface TranslationReply {
  responseStatus: number | string;
  responseData?: TranslationData;
  quotaFinished?: boolean;
}

function clean(value: string): string {
  return typeof value === 'string' ? value.replace(/\s+/g, ' ').trim() : '';
}

function chinese(sense: Sense): string {
  const terms: string[] = [];
  for (const item of sense.translations ?? []) {
    const code = item.language?.code;
    if (code !== 'cmn' && code !== 'zh' && code !== 'zh-Hans' && code !== 'zh-Hant') {
      continue;
    }
    // Wiktionary frequently pairs traditional and simplified spellings, e.g. 變動 /变动.
    const spellings = clean(item.word).split(/\s*\/\s*/).filter((word: string) => /[\u3400-\u9fff]/.test(word));
    const term = spellings[spellings.length - 1];
    if (term && !terms.includes(term)) {
      terms.push(term);
    }
  }
  return terms.join('、');
}

// Only follow explicit form links. Never use a sentence or a URL as a lookup key.
function linkedWord(sense: Sense): string {
  if (!sense.tags?.includes('form of') && !sense.tags?.includes('alt of')) {
    return '';
  }
  const match = /\bof ([a-zA-Z'-]+(?: [a-zA-Z'-]+)?)(?:\.|:.*)?$/.exec(clean(sense.definition));
  return match && match[1].length <= 64 ? match[1] : '';
}

export function parseEntry(json: string, word: string): Definition {
  const reply = JSON.parse(json) as DictionaryReply;
  if (reply.word !== word || !Array.isArray(reply.entries)) {
    throw new Error('Unexpected dictionary response');
  }
  const data = new OnlineEntry();
  const result: Definition = { word: word, online: data };
  let onlyLinks = true;
  let base = '';
  const append = (senses: Sense[], part: string, depth: number): void => {
    if (depth > 4) {
      return;
    }
    for (const sense of senses) {
      if (data.senses.length >= 24) {
        return;
      }
      const gloss = clean(sense.definition);
      if (gloss) {
        const link = linkedWord(sense);
        if (!link || (base && base !== link)) {
          onlyLinks = false;
        }
        base = link;
        const item: OnlineSense = { part: part, english: gloss, chinese: chinese(sense),
          example: clean(sense.examples?.[0] ?? '') };
        data.senses.push(item);
      }
      append(sense.subsenses ?? [], part, depth + 1);
    }
  };
  for (const entry of reply.entries) {
    if (entry.language?.code !== 'en') {
      continue;
    }
    const sounds = entry.pronunciations?.filter((p: Pronunciation) => p.type === 'ipa' && !!clean(p.text)) ?? [];
    if (!result.ipa && sounds.length) {
      result.ipa = clean((sounds.find((p: Pronunciation) => p.tags?.includes('UK')) ?? sounds[0]).text);
    }
    append(entry.senses, clean(entry.partOfSpeech), 0);
  }
  // A spelling variant can split a compound (saltmarsh → salt marsh).
  // Do not send arbitrary multi-word definitions back to either provider.
  if (onlyLinks && (WORD.test(base) || base.replace(/[ -]/g, '') === word.replace(/[ -]/g, ''))) {
    data.base = base;
  }
  if (data.senses.length) {
    const url = reply.source?.url;
    data.source = url?.startsWith(WIKI) ? url : WIKI + encodeURIComponent(word.replace(/ /g, '_'));
  }
  return result;
}

export function parseReference(json: string): string {
  const reply = JSON.parse(json) as TranslationReply;
  if (reply.quotaFinished || Number(reply.responseStatus) === 429) {
    throw new SourceBusy();
  }
  if (Number(reply.responseStatus) !== 200) {
    throw new Error('Translation unavailable');
  }
  const text = clean(reply.responseData?.translatedText ?? '');
  return text.length <= 128 && /[\u3400-\u9fff]/.test(text) ? text : '';
}

type LocalWord = (word: string) => Promise<Meaning | undefined>;

// Each reader owns its requests. An old lookup must never cancel or start work for the next tap.
export class OnlineLookup {
  private dictionary: Network;
  private translator: Network;
  private generation: number = 0;
  private cache: Map<string, Meaning> = new Map<string, Meaning>();

  constructor(dictionary: Network = new Network(), translator: Network = new Network()) {
    this.dictionary = dictionary;
    this.translator = translator;
  }

  cancel(): void {
    this.generation++;
    this.dictionary.cancel();
    this.translator.cancel();
  }

  complete(result: LookupResult, enabled: boolean, local: LocalWord): Promise<LookupResult> {
    return this.query(result, enabled, true, local);
  }

  // Explicit searches and the detail button can request an entry even for a local hit.
  definitions(word: string, allowReference: boolean, entries: Meaning[] = []): Promise<LookupResult> {
    const result = new LookupResult(word);
    result.message = '请查询英文单词或词典收录的短语';
    const phrase = word.includes(' ');
    let match = entries[0]?.entry.word === word ? entries[0] : undefined;
    if (phrase) {
      // Only send a matched dictionary phrase or its explicit base, never arbitrary input or a guessed stem.
      match = entries.find((m: Meaning) => m.entry.word === word) ?? entries.find((m: Meaning) => m.label === '原形');
    }
    return this.query(result, true, allowReference && !phrase, undefined, match?.entry.word);
  }

  private async query(result: LookupResult, enabled: boolean, allowReference: boolean,
    local?: LocalWord, headword?: string): Promise<LookupResult> {
    this.cancel();
    const id = this.generation;
    const spelling = headword ?? result.word.replace(/’/g, "'");
    const valid = singleWord(spelling) ||
      (!!headword && spelling.length <= 64 && /^[a-zA-Z'-]+(?: [a-zA-Z'-]+){1,2}$/.test(spelling));
    if (result.matches.length || !valid) {
      return result;
    }
    if (!enabled) {
      result.message = '离线未收录，点此开启在线查词';
      result.action = LookupAction.Enable;
      return result;
    }
    const word = !headword && /^[A-Z][a-z]+$/.test(spelling) ? spelling.toLowerCase() : spelling;
    let meaning = local ? this.cache.get(word) : undefined;
    if (!meaning) {
      try {
        meaning = await this.resolve(word, id, allowReference, local);
      } catch (err) {
        result.action = LookupAction.Retry;
        const reason = err instanceof SourceBusy ? '查词服务繁忙' : '暂时无法在线查词';
        result.message = reason + (local ? '，点此重试' : '，请稍后重试');
        return result;
      }
      const data = meaning?.entry.online;
      // Cache completed results only for this reading session. A partial failure is retryable.
      if (local && id === this.generation && meaning &&
        (!data || data.chinese() || (data.senses.length && data.reference))) {
        if (this.cache.size >= 48) {
          this.cache.delete(this.cache.keys().next().value);
        }
        this.cache.set(word, meaning);
      }
    }
    if (id === this.generation && meaning) {
      result.matches.push(meaning);
      result.message = '';
    } else {
      result.message = '词典暂未收录这个词';
    }
    return result;
  }

  private async resolve(word: string, id: number, allowReference: boolean, local?: LocalWord): Promise<Meaning | undefined> {
    let entry: Definition = { word: word, online: new OnlineEntry() };
    let key = word;
    const visited = new Set<string>();
    let failure: Error | undefined;
    try {
      while (id === this.generation && !visited.has(key) && visited.size < 3) {
        visited.add(key);
        const url = DICTIONARY_SITE + 'api/v1/entries/en/' + encodeURIComponent(key) + '?translations=true';
        const candidate = parseEntry(await this.dictionary.get(url, true), key);
        if (id !== this.generation || !candidate.online?.senses.length) {
          break;
        }
        entry = candidate;
        const base = candidate.online.base;
        if (!base || candidate.online.chinese() || visited.has(base)) {
          break;
        }
        const saved = await local?.(base);
        if (saved) {
          return new Meaning(saved.entry, '原形');
        }
        key = base;
      }
    } catch (err) {
      failure = err as Error;
    }
    if (id !== this.generation) {
      return undefined;
    }
    const data = entry.online!;
    if (allowReference && !data.chinese()) {
      try {
        const url = 'https://api.mymemory.translated.net/get?q=' + encodeURIComponent(entry.word) + '&langpair=en%7Czh-CN';
        data.reference = parseReference(await this.translator.get(url, true));
      } catch (err) {
        failure = err as Error;
      }
    }
    if (data.senses.length || data.reference) {
      return new Meaning(entry, entry.word === word ? '在线释义' : '原形');
    }
    if (failure) {
      throw failure;
    }
    return undefined;
  }
}
