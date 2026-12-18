import { describe, expect, it } from '@ohos/hypium';
import { bucket, Definition, lookup, wordAt, WordToken } from '../main/ets/article/Lookup';

const SAMPLE: Definition[] = [
  { word: 'ocean', wiki: [['n.', '海洋', '洋']], wikdict: [['大海', 'large body of water']] },
  { word: 'Ocean', wiki: [['专名', '人名']] },
  { word: 'Atlantic Ocean', wiki: [['专名', '大西洋']] },
  { word: 'AI', wikdict: [['人工智能']] },
  { word: 'go', wikdict: [['去、走'], ['围棋']] },
  { word: 'went', bases: ['go'] },
  { word: 'was', bases: ['be'] },
  { word: 'Was', wiki: [['专名', '姓氏']] },
  { word: 'are', wiki: [['n.', '公亩']], bases: ['be'] },
  { word: 'be', wiki: [['v.', '是']] },
  { word: 'life', wiki: [['n.', '生命']] },
  { word: 'live', wiki: [['v.', '生活']] },
  { word: 'lives', bases: ['life', 'live'] },
  { word: 'question', wiki: [['n.', '问题']] },
  { word: 'Lippe', wiki: [['专名', '河名']] },
  { word: 'run', wiki: [['v.', '跑']] },
  { word: "don't", wikdict: [['别']] }
];

async function read(id: number): Promise<Definition[]> {
  return SAMPLE.filter((entry: Definition) => bucket(entry.word) === id);
}

export default function lookupTest() {
  describe('Lookup', () => {
    it('retainsUtf16AndInternalApostrophesEvenAtRightEdge', 0, async () => {
      const token = wordAt('📘 “don’t,” she said.', 9)!;
      expect(token.word).assertEqual('don’t');
      expect(token.start).assertEqual(4);
      expect(token.end).assertEqual(9);
      expect((await lookup(token, read)).matches[0].outline()).assertEqual('别');
      expect(wordAt('... 12, !', 3) === undefined).assertTrue();
    });

    it('onlyFormsPhrasesWithinUnpunctuatedText', 0, () => {
      const phrases = wordAt('deep–blue sea. The  Atlantic Ocean, again', 26)!.phrases;
      expect(phrases.includes('Atlantic Ocean')).assertTrue();
      expect(phrases.includes('The Atlantic Ocean')).assertTrue();
      expect(wordAt('ocean. Blue', 2)!.phrases.length).assertEqual(0);
      expect(wordAt('sea‑level', 6)!.phrases[0]).assertEqual('sea-level');
    });

    it('matchesTheGeneratorsCaseInsensitiveBucketKeys', 0, () => {
      expect(bucket('Ocean')).assertEqual(254);
      expect(bucket('AI')).assertEqual(40);
      expect(bucket('Atlantic Ocean')).assertEqual(294);
      expect(bucket("don't")).assertEqual(432);
    });

    it('showsCommonNounBeforeProperNameAndPreservesPhraseAndBothSources', 0, async () => {
      const result = await lookup(wordAt('The Atlantic Ocean', 16)!, read);
      expect(result.matches[0].entry.word).assertEqual('ocean');
      expect(result.matches[0].entry.wikdict![0][0]).assertEqual('大海');
      expect(result.matches.some(m => m.label === '文中短语' && m.entry.word === 'Atlantic Ocean')).assertTrue();
      expect(result.matches.some(m => m.entry.word === 'Ocean')).assertTrue();
    });

    it('canPrioritizeTheSelectedDictionarySpellingWithoutLosingTheCommonWord', 0, async () => {
      const result = await lookup(new WordToken('Ocean', 0), read);
      expect(result.matches[0].entry.word).assertEqual('ocean');
      result.preferExactSpelling();
      expect(result.matches[0].entry.word).assertEqual('Ocean');
      expect(result.matches[1].entry.word).assertEqual('ocean');
    });

    it('distinguishesAcronymsAndProperNamesFromUnrelatedLowercaseWords', 0, async () => {
      expect((await lookup(new WordToken('AI', 0), read)).matches[0].outline()).assertEqual('人工智能');
      expect((await lookup(new WordToken('ai', 0), read)).matches.length).assertEqual(0);
      expect((await lookup(new WordToken('lipped', 0), read)).matches.length).assertEqual(0);
    });

    it('prefersCommonIrregularVerbLinksAndKeepsOtherReadings', 0, async () => {
      for (const form of ['was', 'Was', 'are']) {
        const result = await lookup(new WordToken(form, 0), read);
        expect(result.matches[0].entry.word).assertEqual('be');
        expect(result.matches[0].label).assertEqual('原形');
      }
      const went = await lookup(new WordToken('went', 0), read);
      expect(went.matches[0].entry.word).assertEqual('go');
      const lives = await lookup(new WordToken('lives', 0), read);
      expect(lives.matches.length).assertEqual(2);
    });

    it('preservesTheCaseOfAPossessiveAndKeepsItsLowercaseReading', 0, async () => {
      const result = await lookup(new WordToken('Ocean’s', 0), read);
      expect(result.matches[0].entry.word).assertEqual('Ocean');
      expect(result.matches[1].entry.word).assertEqual('ocean');
    });

    it('labelsSuffixGuessesAndReportsMissingEntries', 0, async () => {
      for (const word of ['questions', 'life’s', 'running']) {
        const result = await lookup(new WordToken(word, 0), read);
        expect(result.matches[0].label).assertEqual('可能的原形');
      }
      const unknown = await lookup(new WordToken('unlistedword', 0), read);
      expect(unknown.message.length > 0).assertTrue();
      expect(unknown.matches.length).assertEqual(0);
    });
  });
}
