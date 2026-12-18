import { describe, expect, it } from '@ohos/hypium';
import { DictionarySearch, dictionaryInput, recentSearches } from '../main/ets/article/DictionarySearch';

const WORDS = "apple\napplication\napp\napplying\nOcean\nocean\nocelot\nAI\ndon't\nsea-level\nmachine learning\n";

export default function dictionarySearchTest() {
  describe('DictionarySearch', () => {
    it('movesRepeatedLookupsToTheFrontWhileKeepingDistinctHeadwords', 0, () => {
      const history = recentSearches(['Turkey', 'machine learning', 'turkey', 'apple']);
      expect(recentSearches(['apple', ...history]).join(',')).assertEqual('apple,Turkey,machine learning,turkey');
      expect(recentSearches(['Turkey', ...history]).join(',')).assertEqual(history.join(','));
    });

    it('keepsOnlyTheLatestTwentyDistinctLookups', 0, () => {
      const words: string[] = [];
      for (let i = 0; i < 26; i++) {
        words.push('lap' + String.fromCharCode(97 + i));
      }
      const history = recentSearches(['lapz', 'lapz', ...words]);
      expect(history.length).assertEqual(20);
      expect(history[0]).assertEqual('lapz');
      expect(history[19]).assertEqual('laps');
      expect(history.includes('lapt')).assertFalse();
      expect(recentSearches([]).length).assertEqual(0);
    });

    it('retainsResolvedPhrasesAndOnlineOnlyWordsAndSkipsRejectedQueries', 0, () => {
      const index = new DictionarySearch(WORDS);
      const history = recentSearches([' Machine  learning ', 'a full sentence', 'backpropagation',
        'machine learning', ' ', 'ai'].map((query: string) => index.resolve(query)));
      expect(history.join(',')).assertEqual('machine learning,backpropagation,AI');
    });

    it('showsAtMostTwentyPrefixMatchesWithAnExactHitFirstEvenIfRankedLast', 0, () => {
      let words = 'overlap\n';
      for (let i = 0; i < 26; i++) {
        words += 'lap' + String.fromCharCode(97 + i) + '\n';
      }
      const index = new DictionarySearch(words + 'lap');
      const suggestions = index.suggest('  laP');
      expect(suggestions.length).assertEqual(20);
      expect(suggestions[0]).assertEqual('lap');
      expect(suggestions[1]).assertEqual('lapa');
      expect(suggestions.includes('overlap')).assertFalse();
      expect(index.suggest('   ').length).assertEqual(0);
      expect(index.suggest('lapz')[0]).assertEqual('lapz');
    });

    it('keepsTheDictionarySpellingAndPrefersExactCapitalization', 0, () => {
      const index = new DictionarySearch(WORDS);
      expect(index.suggest('apP').join(',')).assertEqual('app,apple,application,applying');
      expect(index.suggest('Ocean').join(',')).assertEqual('Ocean');
      expect(index.resolve('ocean')).assertEqual('ocean');
      expect(index.resolve('ai')).assertEqual('AI');
      expect(index.suggest('oc').length).assertEqual(2);
      expect(index.suggest('don’')[0]).assertEqual("don't");
      expect(index.resolve('sea‑level')).assertEqual('sea-level');
      expect(dictionaryInput(' machine   ')).assertEqual('machine ');
      expect(index.resolve(' Machine    learning  ')).assertEqual('machine learning');
    });

    it('acceptsAnUnknownWordOnSubmitButNeverExpandsTheFirstSuggestionOrSendsFreeText', 0, () => {
      const index = new DictionarySearch(WORDS);
      expect(index.resolve('appl')).assertEqual('appl');
      expect(index.suggest('backpropagation').length).assertEqual(0);
      expect(index.resolve('backpropagation')).assertEqual('backpropagation');
      for (const text of ['', '   ', 'two words', 'a full sentence', 'user@example.org', 'word?', 'a'.repeat(65)]) {
        expect(index.resolve(text)).assertEqual('');
      }
      expect(new DictionarySearch('').resolve('still')).assertEqual('still');
    });
  });
}
