import { LookupResult, Meaning, OnlineEntry } from './Lookup';

// Keep the spelling a reader selected, even when the first definition is for a base form.
export function wordKey(word: string): string {
  return word.trim().replace(/’/g, "'").toLowerCase();
}

export class SavedWord {
  key: string;
  word: string;
  gloss: string;
  savedAt: number;

  constructor(word: string, gloss: string, savedAt: number) {
    this.key = wordKey(word);
    this.word = word;
    this.gloss = gloss;
    this.savedAt = savedAt;
  }

  get collectionDay(): string {
    const date = new Date(this.savedAt);
    const month = (date.getMonth() + 1).toString().padStart(2, '0');
    return date.getFullYear() + '-' + month + '-' + date.getDate().toString().padStart(2, '0');
  }
}

function restoreMeaning(value: Meaning): Meaning {
  const entry = value.entry;
  if (entry.online) {
    const online = new OnlineEntry();
    online.senses = entry.online.senses;
    online.reference = entry.online.reference;
    online.source = entry.online.source;
    online.base = entry.online.base;
    entry.online = online;
  }
  return new Meaning(entry, value.label);
}

interface SavedDefinitions {
  matches: Meaning[];
  addition?: Meaning;
}

// Never save a transient error, a prompt to enable the network, or a loading state.
export class WordDetails {
  result: LookupResult;
  addition?: Meaning;

  constructor(result: LookupResult, addition?: Meaning) {
    this.result = result;
    this.addition = addition;
  }

  summary(savedAt: number): SavedWord {
    const first = this.result.matches[0] ?? this.addition;
    const reference = first?.entry.online?.reference;
    const gloss = first?.outline() || (reference ? '参考翻译 · ' + reference : '');
    return new SavedWord(this.result.word, gloss.slice(0, 180), savedAt);
  }

  encode(): string {
    const data: SavedDefinitions = { matches: this.result.matches, addition: this.addition };
    return JSON.stringify(data);
  }

  static decode(word: string, json: string): WordDetails {
    const data = JSON.parse(json) as SavedDefinitions;
    const result = new LookupResult(word);
    result.matches = data.matches.map((item: Meaning) => restoreMeaning(item));
    return new WordDetails(result, data.addition ? restoreMeaning(data.addition) : undefined);
  }
}

export interface WordStorage {
  listWords(): Promise<SavedWord[]>;
  readWord(key: string): Promise<string>;
  writeWord(item: SavedWord, details: string): Promise<void>;
  removeWord(key: string): Promise<void>;
}

// The drawer, preview and dictionary share the lightweight index. Load a full entry only on demand.
export class WordBook {
  items: SavedWord[] = [];
  ready: boolean = false;
  failed: boolean = false;
  private store: WordStorage;
  private pending: Promise<void> = Promise.resolve();

  constructor(store: WordStorage) {
    this.store = store;
  }

  async load(): Promise<void> {
    this.failed = false;
    try {
      this.items = await this.store.listWords();
      this.ready = true;
    } catch {
      this.failed = true;
    }
  }

  has(word: string): boolean {
    const key = wordKey(word);
    return this.items.some((item: SavedWord) => item.key === key);
  }

  filter(text: string): SavedWord[] {
    const query = wordKey(text);
    return query ? this.items.filter((item: SavedWord) => item.key.includes(query) ||
      wordKey(item.gloss).includes(query)) : this.items;
  }

  async open(item: SavedWord): Promise<WordDetails> {
    return WordDetails.decode(item.word, await this.store.readWord(item.key));
  }

  // Serialize edits so that a late definition can neither recreate a removed word nor lose a just-saved one.
  private edit(task: () => Promise<void>): Promise<void> {
    const next = this.pending.then(task);
    this.pending = next.catch(() => {});
    return next;
  }

  add(details: WordDetails): Promise<void> {
    return this.edit(async () => {
      const item = details.summary(Date.now());
      if (!item.key || this.has(item.word)) {
        return;
      }
      await this.store.writeWord(item, details.encode());
      this.items = [item, ...this.items];
    });
  }

  remove(word: string): Promise<void> {
    const key = wordKey(word);
    return this.edit(async () => {
      await this.store.removeWord(key);
      this.items = this.items.filter((item: SavedWord) => item.key !== key);
    });
  }

  appendOnline(word: string, addition: Meaning): Promise<void> {
    const key = wordKey(word);
    return this.edit(async () => {
      const index = this.items.findIndex((entry: SavedWord) => entry.key === key);
      if (index < 0) {
        return;
      }
      const saved = this.items[index];
      const details = await this.open(saved);
      if (details.result.matches[0]?.entry.online) {
        return;
      }
      details.addition = addition;
      const item = details.summary(saved.savedAt);
      await this.store.writeWord(item, details.encode());
      if (item.gloss !== saved.gloss) {
        const updated = this.items.slice();
        updated[index] = item;
        this.items = updated;
      }
    });
  }
}
