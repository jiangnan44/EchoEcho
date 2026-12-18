import { describe, expect, it } from '@ohos/hypium';
import { Definition, LookupAction, LookupResult, Meaning } from '../main/ets/article/Lookup';
import { Network, SourceBusy } from '../main/ets/data/Network';
import { OnlineLookup, parseEntry, parseReference } from '../main/ets/data/OnlineLookup';

class WordService extends Network {
  urls: string[] = [];
  replies: string[] = [];
  active: boolean = false;

  async get(url: string, wordLookup: boolean = false): Promise<string> {
    this.urls.push(url);
    this.active = wordLookup;
    const text = this.replies.shift();
    if (text === 'busy') {
      throw new SourceBusy();
    }
    if (text === undefined) {
      throw new Error('Offline');
    }
    return text;
  }
}

function reply(word: string, senses: string): string {
  return '{"word":"' + word + '","entries":[{"language":{"code":"en"},"partOfSpeech":"verb",' +
    '"pronunciations":[{"type":"ipa","text":"/us/"},{"type":"ipa","text":"/uk/","tags":["UK"]}],' +
    '"senses":[' + senses + ']}],"source":{"url":"https://example.com/unsafe"}}';
}

function zh(term: string): string {
  return '{"language":{"code":"cmn"},"word":"' + term + '"}';
}

async function noLocal(_key: string): Promise<Meaning | undefined> {
  return undefined;
}

const ENGLISH = reply('officially', '{"definition":"In an official capacity.","examples":["They officially agreed."]}');
const REFERENCE = '{"responseStatus":200,"quotaFinished":false,"responseData":{"translatedText":"正式地"}}';

export default function onlineLookupTest() {
  describe('OnlineLookup', () => {
    it('onlyLooksUpVerifiedPhrasesAndDoesNotForwardThemToTheTranslator', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      const entry = new Meaning({ word: 'machine learning', wiki: [['n.', '机器学习']] }, '词条');
      await online.definitions('machine learning', true);
      await online.definitions('other text', true, [entry]);
      expect(dict.urls.length).assertEqual(0);
      dict.replies = [reply('machine learning', '{"definition":"A field of computer science."}')];
      const result = await online.definitions('machine learning', true, [entry]);
      expect(dict.urls.length).assertEqual(1);
      expect(dict.urls[0].includes('/machine%20learning?')).assertTrue();
      expect(result.matches[0].outline()).assertEqual('A field of computer science.');
      expect(mt.urls.length).assertEqual(0);
    });

    it('preservesTheCaseOfAnExplicitlySelectedHeadword', 0, async () => {
      const dict = new WordService();
      const online = new OnlineLookup(dict, new WordService());
      const name = new Meaning({ word: 'Turkey', wiki: [['专名', '土耳其']] }, '词条');
      const bird = new Meaning({ word: 'turkey', wiki: [['n.', '火鸡']] }, '词条');
      dict.replies = [reply('Turkey', '{"definition":"A country."}'), reply('turkey', '{"definition":"A bird."}')];
      const country = await online.definitions('Turkey', false, [name, bird]);
      const animal = await online.definitions('turkey', false, [bird]);
      expect(country.matches[0].outline()).assertEqual('A country.');
      expect(animal.matches[0].outline()).assertEqual('A bird.');
    });

    it('usesOnlyExplicitPhraseBasesAndKeepsTheSelectedSpelling', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      const entry: Definition = { word: 'action plan', wiki: [['n.', '行动计划']] };
      await online.definitions('action plans', true, [new Meaning(entry, '可能的原形')]);
      expect(dict.urls.length).assertEqual(0);
      dict.replies = [reply('action plan', '{"definition":"A sequence of steps."}')];
      const result = await online.definitions('action plans', true, [new Meaning(entry, '原形')]);
      expect(dict.urls[0].includes('/action%20plan?')).assertTrue();
      expect(result.word).assertEqual('action plans');
      expect(result.matches[0].entry.word).assertEqual('action plan');
      expect(mt.urls.length).assertEqual(0);
    });

    it('loadsAnOnlineDefinitionOnDemandWithoutChangingTheLocalEntryOrOptingIn', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      const local = new LookupResult('Officially');
      local.matches.push(new Meaning({ word: 'officially', wiki: [['adv.', '正式地']] }, '词条'));
      await online.complete(local, true, noLocal);
      expect(dict.urls.length).assertEqual(0);
      dict.replies = [ENGLISH];
      const remote = await online.definitions(local.word, false);
      expect(remote.word).assertEqual('Officially');
      expect(remote.matches[0].entry.online!.senses[0].english).assertEqual('In an official capacity.');
      expect(local.matches.length).assertEqual(1);
      expect(local.matches[0].entry.online === undefined).assertTrue();
      expect(mt.urls.length).assertEqual(0);
      const miss = await online.complete(new LookupResult(local.word), false, noLocal);
      expect(miss.action).assertEqual(LookupAction.Enable);
      expect(dict.urls.length).assertEqual(1);
    });

    it('followsTheOnlineBaseEvenWhenAnAutomaticLookupCachedAnOfflineBase', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      const link = reply('earliest', '{"definition":"superlative form of early: most early","tags":["form of"]}');
      dict.replies = [link, link, reply('early', '{"definition":"Before the expected time."}')];
      await online.complete(new LookupResult('earliest'), true,
        async (word: string): Promise<Meaning> => new Meaning({ word, wiki: [['adv.', '早']] }, '词条'));
      const manual = await online.definitions('earliest', false);
      expect(manual.matches[0].entry.word).assertEqual('early');
      expect(manual.matches[0].entry.online!.senses[0].english).assertEqual('Before the expected time.');
      expect(dict.urls.length).assertEqual(3);
      expect(mt.urls.length).assertEqual(0);
    });

    it('retriesOnDemandAndOnlyUsesMyMemoryWithTheSavedOptIn', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      dict.replies = ['busy', ENGLISH];
      mt.replies = [REFERENCE];
      expect((await online.definitions('officially', false)).action).assertEqual(LookupAction.Retry);
      expect(mt.urls.length).assertEqual(0);
      const retried = await online.definitions('officially', true);
      expect(retried.matches[0].entry.online!.reference).assertEqual('正式地');
      expect(mt.urls.length).assertEqual(1);
    });

    it('cancelsAnExplicitLookupAndRejectsArticleText', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      expect((await online.definitions('a full sentence', true)).matches.length).assertEqual(0);
      expect(dict.urls.length).assertEqual(0);
      dict.replies = [ENGLISH];
      const pending = online.definitions('officially', true);
      online.cancel();
      expect((await pending).matches.length).assertEqual(0);
      expect(mt.urls.length).assertEqual(0);
    });

    it('makesNoRequestsForOfflineHitsDisabledFallbackOrArticleText', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const online = new OnlineLookup(dict, mt);
      const hit = new LookupResult('word');
      hit.matches.push(new Meaning({ word: 'word', wiki: [['n.', '单词']] }, '词条'));
      expect((await online.complete(hit, true, noLocal)).matches.length).assertEqual(1);
      const disabled = await online.complete(new LookupResult('missing'), false, noLocal);
      expect(disabled.action).assertEqual(LookupAction.Enable);
      for (const token of ['this article', 'https://example.com', 'word?more', 'a'.repeat(65)]) {
        await online.complete(new LookupResult(token), true, noLocal);
      }
      expect(dict.urls.length + mt.urls.length).assertEqual(0);
    });

    it('usesNestedMandarinSensesAndDoesNotSendAnExtraTranslationRequest', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      dict.replies = [reply('fluctuate', '{"definition":"To vary.","translations":[' +
        '{"language":{"code":"yue"},"word":"其他"}],"subsenses":[{"definition":"To change.",' +
        '"translations":[' + zh('波動 /波动') + ',' + zh('波动') + ']}]}')];
      const online = new OnlineLookup(dict, mt);
      const result = await online.complete(new LookupResult('Fluctuate'), true, noLocal);
      const item = result.matches[0];
      expect(item.outline()).assertEqual('波动');
      expect(item.entry.online!.senses.length).assertEqual(2);
      expect(item.entry.online!.senses[0].chinese).assertEqual('');
      expect(item.entry.online!.source).assertEqual('https://en.wiktionary.org/wiki/fluctuate');
      expect(item.entry.ipa).assertEqual('/uk/');
      expect(dict.active).assertTrue();
      expect(dict.urls[0]).assertEqual('https://freedictionaryapi.com/api/v1/entries/en/fluctuate?translations=true');
      await online.complete(new LookupResult('fluctuate'), true, noLocal);
      expect(dict.urls.length).assertEqual(1);
      expect(mt.urls.length).assertEqual(0);
    });

    it('showsReferenceSeparatelyAndKeepsEnglishAndExamplesWhenTranslationFails', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      dict.replies = [ENGLISH, ENGLISH];
      mt.replies = [REFERENCE, 'busy'];
      const result = await new OnlineLookup(dict, mt).complete(new LookupResult('officially'), true, noLocal);
      expect(result.matches[0].outline()).assertEqual('In an official capacity.');
      expect(result.matches[0].entry.online!.reference).assertEqual('正式地');
      expect(result.matches[0].entry.online!.senses[0].example).assertEqual('They officially agreed.');
      expect(mt.urls[0]).assertEqual('https://api.mymemory.translated.net/get?q=officially&langpair=en%7Czh-CN');
      const partial = await new OnlineLookup(dict, mt).complete(new LookupResult('officially'), true, noLocal);
      expect(partial.matches[0].entry.online!.reference).assertEqual('');
      expect(partial.matches[0].outline()).assertEqual('In an official capacity.');
    });

    it('checksLocalBaseBeforeFollowingExplicitLinksAndTerminatesCycles', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      const link = reply('earliest', '{"definition":"superlative form of early: most early","tags":["form of"]}');
      dict.replies = [link, link, reply('early', '{"definition":"plural of earliest","tags":["form of"]}')];
      const online = new OnlineLookup(dict, mt);
      const found = await online.complete(new LookupResult('earliest'), true,
        async (key: string): Promise<Meaning> => new Meaning({ word: key, wiki: [['adv.', '早']] }, '词条'));
      expect(found.matches[0].entry.word).assertEqual('early');
      expect(found.matches[0].label).assertEqual('原形');
      expect(dict.urls.length).assertEqual(1);
      expect(mt.urls.length).assertEqual(0);
      const resolved = await new OnlineLookup(dict, mt).complete(new LookupResult('earliest'), true, noLocal);
      expect(dict.urls.length).assertEqual(3);
      expect(resolved.matches.length).assertEqual(1);
      expect(parseEntry(reply('a', '{"definition":"plural of words"}'), 'a').online!.base).assertEqual('');
    });

    it('followsAnInflectionToItsDictionarySenseAndRejectsUnrelatedPhrases', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      dict.replies = [reply('fluctuations', '{"definition":"plural of fluctuation","tags":["form of"]}'),
        reply('fluctuation', '{"definition":"A change.","translations":[' + zh('波动') + ']}')];
      const online = new OnlineLookup(dict, mt);
      const found = await online.complete(new LookupResult('fluctuations'), true, noLocal);
      expect(found.matches[0].entry.word).assertEqual('fluctuation');
      expect(found.matches[0].outline()).assertEqual('波动');
      expect(mt.urls.length).assertEqual(0);
      expect(parseEntry(reply('a', '{"definition":"plural of unrelated words","tags":["form of"]}'), 'a')
        .online!.base).assertEqual('');
      expect(parseEntry(reply('saltmarsh', '{"definition":"Alternative form of salt marsh.","tags":["alt of"]}'),
        'saltmarsh').online!.base).assertEqual('salt marsh');
    });

    it('rejectsEchoesAndDistinguishesAnEmptyDictionaryFromAnOutage', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      dict.replies = ['{"word":"xyzzz","entries":[]}', 'busy'];
      mt.replies = ['{"responseStatus":200,"responseData":{"translatedText":"xyzzz"}}', 'busy'];
      const online = new OnlineLookup(dict, mt);
      const miss = await online.complete(new LookupResult('xyzzz'), true, noLocal);
      expect(miss.matches.length).assertEqual(0);
      expect(miss.action).assertEqual(LookupAction.None);
      const limited = await online.complete(new LookupResult('xyzzz'), true, noLocal);
      expect(limited.action).assertEqual(LookupAction.Retry);
      expect(limited.message.includes('繁忙')).assertTrue();
      const failed = await online.complete(new LookupResult('xyzzz'), true, noLocal);
      expect(failed.action).assertEqual(LookupAction.Retry);
      expect(parseReference('{"responseStatus":200,"responseData":{}}')).assertEqual('');
    });

    it('onlyUsesTheSelectedWordWhenOneProviderIsUnavailable', 0, async () => {
      const mt = new WordService();
      mt.replies = [REFERENCE];
      const result = await new OnlineLookup(new WordService(), mt).complete(new LookupResult('officially'), true, noLocal);
      expect(result.matches[0].entry.online!.reference).assertEqual('正式地');
      expect(result.matches[0].entry.online!.senses.length).assertEqual(0);
      expect(result.matches[0].entry.online!.source).assertEqual('');
    });

    it('neverStartsATranslationForACancelledRequest', 0, async () => {
      const dict = new WordService();
      const mt = new WordService();
      dict.replies = [ENGLISH];
      const online = new OnlineLookup(dict, mt);
      const pending = online.complete(new LookupResult('officially'), true, noLocal);
      online.cancel();
      expect((await pending).matches.length).assertEqual(0);
      expect(mt.urls.length).assertEqual(0);
    });
  });
}
