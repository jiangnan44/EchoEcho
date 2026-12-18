import { describe, expect, it } from '@ohos/hypium';
import { LookupAction, LookupResult, Meaning, OnlineEntry } from '../main/ets/article/Lookup';
import { SavedWord, WordBook, WordDetails, WordStorage } from '../main/ets/article/WordBook';

class MemoryWords implements WordStorage {
  items: SavedWord[] = [];
  definitions: Map<string, string> = new Map();
  fail: boolean = false;

  async listWords(): Promise<SavedWord[]> {
    return this.items.slice();
  }

  async readWord(key: string): Promise<string> {
    return this.definitions.get(key)!;
  }

  async writeWord(item: SavedWord, details: string): Promise<void> {
    if (this.fail) {
      throw new Error('Storage unavailable');
    }
    this.items = [item, ...this.items.filter((row: SavedWord) => row.key !== item.key)];
    this.definitions.set(item.key, details);
  }

  async removeWord(key: string): Promise<void> {
    if (this.fail) {
      throw new Error('Storage unavailable');
    }
    this.definitions.delete(key);
    this.items = this.items.filter((item: SavedWord) => item.key !== key);
  }
}

function sample(): WordDetails {
  const result = new LookupResult('Ocean');
  result.matches.push(new Meaning({ word: 'ocean', wiki: [['n.', '海洋，大洋']] }, '词条'));
  result.matches.push(new Meaning({ word: 'Atlantic Ocean', wikdict: [['大西洋']] }, '文中短语'));
  return new WordDetails(result);
}

function online(): Meaning {
  const entry = new OnlineEntry();
  entry.source = 'https://en.wiktionary.org/wiki/ocean';
  entry.senses = [{ part: 'noun', chinese: '大洋', english: 'A body of water', example: 'An island in the ocean.' }];
  return new Meaning({ word: 'ocean', online: entry }, '在线释义');
}

export default function wordBookTest() {
  describe('WordBook', () => {
    it('showsTheLocalCollectionDayWithNoTimeOfDay', 0, () => {
      const start = new Date(2026, 0, 9, 0, 1).getTime();
      const end = new Date(2026, 0, 9, 23, 59).getTime();
      expect(sample().summary(start).collectionDay).assertEqual('2026-01-09');
      expect(sample().summary(end).collectionDay).assertEqual('2026-01-09');
    });

    it('combinesCaseAndApostrophesButKeepsTheSelectedForm', 0, async () => {
      const book = new WordBook(new MemoryWords());
      await book.load();
      await Promise.all([book.add(sample()), book.add(new WordDetails(new LookupResult('ocean')))]);
      await book.add(new WordDetails(new LookupResult('don’t')));
      expect(book.items.length).assertEqual(2);
      expect(book.has("don't")).assertTrue();
      expect(book.items[1].word).assertEqual('Ocean');
      const result = new LookupResult('went');
      result.matches.push(new Meaning({ word: 'go', wiki: [['v.', '去']] }, '原形'));
      await book.add(new WordDetails(result));
      expect(book.items[0].word).assertEqual('went');
      expect(book.has('go')).assertFalse();
      expect(book.filter(' WENT ')[0].gloss).assertEqual('v.  去');
      expect(book.filter('海洋')[0].word).assertEqual('Ocean');
    });

    it('restoresTheOriginalPhrasesAndLaterOnlineSensesWithoutNetworkAccess', 0, async () => {
      const store = new MemoryWords();
      const book = new WordBook(store);
      await book.load();
      const adding = book.add(sample());
      const appending = book.appendOnline('ocean', online());
      await Promise.all([adding, appending]);
      const reopened = new WordBook(store);
      await reopened.load();
      const details = await reopened.open(reopened.items[0]);
      expect(details.result.word).assertEqual('Ocean');
      expect(details.result.matches[1].outline()).assertEqual('大西洋');
      expect(details.addition!.outline()).assertEqual('大洋');
      expect(details.addition!.entry.online!.senses[0].example).assertEqual('An island in the ocean.');
      expect(details.addition!.entry.online!.source).assertEqual('https://en.wiktionary.org/wiki/ocean');
    });

    it('keepsAnOnlineOnlyTranslationLabelledAndDoesNotSaveLookupPrompts', 0, () => {
      const onlineOnly = new LookupResult('sample');
      const data = new OnlineEntry();
      data.reference = '示例';
      onlineOnly.matches.push(new Meaning({ word: 'sample', online: data }, '在线释义'));
      const copy = WordDetails.decode('sample', new WordDetails(onlineOnly).encode());
      expect(copy.summary(15).gloss).assertEqual('参考翻译 · 示例');
      const unknown = new LookupResult('unlisted');
      unknown.action = LookupAction.Enable;
      unknown.message = '开启在线查词';
      const restored = WordDetails.decode('unlisted', new WordDetails(unknown).encode());
      expect(restored.result.action).assertEqual(LookupAction.None);
      expect(restored.result.message).assertEqual('');
      expect(restored.summary(11).gloss).assertEqual('');
    });

    it('enrichesAnEmptyWordWithoutMovingItOrRestoringARemovedWord', 0, async () => {
      const book = new WordBook(new MemoryWords());
      await book.load();
      await book.add(new WordDetails(new LookupResult('ocean')));
      const timestamp = book.items[0].savedAt;
      await book.add(new WordDetails(new LookupResult('island')));
      await book.appendOnline('ocean', online());
      expect(book.items[1].savedAt).assertEqual(timestamp);
      expect(book.items[1].gloss).assertEqual('大洋');
      await Promise.all([book.remove('Ocean'), book.appendOnline('ocean', online())]);
      expect(book.has('ocean')).assertFalse();
      expect(book.items.length).assertEqual(1);
    });

    it('publishesOnlySuccessfulEditsAndAcceptsRetries', 0, async () => {
      const store = new MemoryWords();
      const book = new WordBook(store);
      await book.load();
      store.fail = true;
      await book.add(sample()).catch(() => {});
      expect(book.has('Ocean')).assertFalse();
      store.fail = false;
      await book.add(sample());
      store.fail = true;
      await book.remove('ocean').catch(() => {});
      expect(book.has('ocean')).assertTrue();
      store.fail = false;
      await book.remove('Ocean');
      expect(book.has('ocean')).assertFalse();
    });
  });
}
