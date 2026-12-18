// All positions refer to the unmodified UTF-16 string used by Text and the speech queue.
export class WordToken {
  word: string;
  start: number;
  end: number;
  phrases: string[] = [];

  constructor(word: string, start: number) {
    this.word = word;
    this.start = start;
    this.end = start + word.length;
  }
}

function normalize(text: string): string {
  return text.replace(/’/g, "'").replace(/[\u2010\u2011]/g, '-').replace(/\s+/g, ' ');
}

// A glyph hit can return the caret after the last letter. The caller also checks its painted rect.
export function wordAt(text: string, caret: number): WordToken | undefined {
  const regex = /[a-zA-Z]+(?:['’][a-zA-Z]+)*/g;
  const tokens: WordToken[] = [];
  let selected = -1;
  let match = regex.exec(text);
  while (match) {
    const token = new WordToken(match[0], match.index);
    if (caret >= token.start && caret <= token.end) {
      selected = tokens.length;
    }
    tokens.push(token);
    if (selected >= 0 && tokens.length >= selected + 3) {
      break;
    }
    match = regex.exec(text);
  }
  if (selected < 0) {
    return undefined;
  }
  const target = tokens[selected];
  for (let length = 3; length >= 2; length--) {
    for (let i = Math.max(0, selected - length + 1); i <= selected && i + length <= tokens.length; i++) {
      const phrase = normalize(text.slice(tokens[i].start, tokens[i + length - 1].end));
      if (/^[a-zA-Z']+(?:[ -][a-zA-Z']+)+$/.test(phrase)) {
        target.phrases.push(phrase);
      }
    }
  }
  return target;
}

export interface OnlineSense {
  part: string;
  english: string;
  chinese: string;
  example: string;
}

export class OnlineEntry {
  senses: OnlineSense[] = [];
  reference: string = '';
  base: string = '';
  source: string = '';

  chinese(): string {
    return this.senses.find((sense: OnlineSense) => !!sense.chinese)?.chinese ?? '';
  }
}

// Grouped data from prepare_dictionary.py. Wiki rows start with a part of speech,
// WikDict rows start with a Chinese translation followed by its English sense hints.
export interface Definition {
  word: string;
  ipa?: string;
  wiki?: string[][];
  wikdict?: string[][];
  bases?: string[];
  online?: OnlineEntry;
}

export class Meaning {
  entry: Definition;
  label: string;

  constructor(entry: Definition, label: string) {
    this.entry = entry;
    this.label = label;
  }

  outline(): string {
    const online = this.entry.online;
    if (online) {
      const gloss = online.senses[0]?.english ?? '';
      return online.chinese() || gloss.replace(/^\([^)]{1,60}\)\s+/, '');
    }
    const wiki = this.entry.wiki;
    const dict = this.entry.wikdict;
    if (wiki && !(dict && (this.entry.word === 'do' || this.entry.word.endsWith("n't")))) {
      return (wiki[0][0] ? wiki[0][0] + '  ' : '') + wiki[0][1];
    }
    if (dict) {
      const terms: string[] = [];
      for (const group of dict.slice(0, 3)) {
        for (const term of group[0].split('、')) {
          if (!terms.includes(term) && terms.length < 3) {
            terms.push(term);
          }
        }
      }
      return terms.join('、');
    }
    return '';
  }
}

export enum LookupAction {
  None,
  Loading,
  Enable,
  Retry
}

export class LookupResult {
  action: LookupAction = LookupAction.None;
  word: string;
  matches: Meaning[] = [];
  message: string = '';

  constructor(word: string) {
    this.word = word;
  }

  // A dictionary search selects a specific spelling. Reader taps may instead be sentence-initial.
  preferExactSpelling(): void {
    const index = this.matches.findIndex((m: Meaning) => m.entry.word === this.word);
    if (index > 0) {
      this.matches.unshift(this.matches.splice(index, 1)[0]);
    }
  }
}

export function bucket(word: string): number {
  const key = word.toLowerCase();
  let hash = 0;
  for (let i = 0; i < key.length; i++) {
    hash = (hash * 31 + key.charCodeAt(i)) % 1024;
  }
  return hash;
}

function candidates(spelling: string): string[] {
  const word = spelling.toLowerCase();
  if (word.endsWith("'s")) {
    const base = spelling.slice(0, -2);
    return base === base.toLowerCase() ? [base] : [base, base.toLowerCase()];
  }
  if (word.length < 4 || word.includes("'")) {
    return [];
  }
  if (/i(es|ed)$/.test(word)) {
    return [word.slice(0, -3) + 'y', word.slice(0, -1)];
  }
  if (word.endsWith('s') && !/(ss|us|is)$/.test(word)) {
    return /(ches|shes|xes|zes|oes|sses)$/.test(word) ?
      [word.slice(0, -2), word.slice(0, -1)] : [word.slice(0, -1)];
  }
  if (word.endsWith('ing') || word.endsWith('ed')) {
    const stem = word.replace(/(ing|ed)$/, '');
    if (stem.length >= 3) {
      const roots = [stem, stem + 'e'];
      if (/([bcdfghjklmnpqrstvwxyz])\1$/.test(stem)) {
        roots.unshift(stem.slice(0, -1));
      }
      return roots;
    }
  }
  return [];
}

export type ReadBucket = (id: number) => Promise<Definition[]>;

export async function lookup(token: WordToken, read: ReadBucket): Promise<LookupResult> {
  const result = new LookupResult(token.word);
  const add = (entry: Definition | undefined, label: string): void => {
    if (entry && (entry.wiki || entry.wikdict) && !result.matches.some((m: Meaning) => m.entry.word === entry.word)) {
      result.matches.push(new Meaning(entry, label));
    }
  };
  const word = normalize(token.word);
  const lower = word.toLowerCase();
  const rows = await read(bucket(word));
  const exact = rows.find((row: Definition) => row.word === word);
  const common = rows.find((row: Definition) => row.word === lower);
  // Sentence-initial Was/Are can also be names. Keep those readings after the verb.
  const verbFirst = /^(am|are|been|was|were|went|gone|has|had|did|does)$/.test(lower) &&
    word !== word.toUpperCase();
  const preferCommon = verbFirst || word === 'A' || exact?.wiki?.[0][0] === '专名';
  const main = preferCommon && common ? common : exact ?? common;
  if (!verbFirst) {
    add(main, '词条');
  }
  for (const base of main?.bases ?? []) {
    add((await read(bucket(base))).find((row: Definition) => row.word === base), '原形');
  }
  if (verbFirst) {
    add(main, '词条');
  }
  if (!result.matches.length) {
    for (const base of candidates(word)) {
      add((await read(bucket(base))).find((row: Definition) => row.word === base), '可能的原形');
    }
  }
  for (const phrase of token.phrases) {
    const group = await read(bucket(phrase));
    add(group.find((row: Definition) => row.word === phrase) ??
      group.find((row: Definition) => row.word === phrase.toLowerCase()), '文中短语');
  }
  add(exact, '词条');
  if (word !== word.toUpperCase()) {
    add(common, '词条');
  }
  if (!result.matches.length) {
    result.message = '离线词典暂未收录这个词';
  }
  return result;
}
