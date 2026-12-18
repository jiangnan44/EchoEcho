import { describe, expect, it } from '@ohos/hypium';
import { Block, Hit, Source, Story } from '../main/ets/article/Article';
import { ArticleTags, byline } from '../main/ets/article/ArticleTags';
import { readingScore, scoreLabel } from '../main/ets/article/Readability';
import { loadWiki, searchWiki } from '../main/ets/data/MediaWiki';
import { Network } from '../main/ets/data/Network';
import { LessonCandidates, suggestions } from '../main/ets/data/SearchOptions';

function lesson(id: string): Hit {
  return new Hit(Source.VOA, id, 'Lesson ' + id, '');
}

class WikiStub extends Network {
  async get(url: string): Promise<string> {
    if (url.includes('list=search')) {
      return '{"query":{"search":[{"pageid":6,"title":"Rain","snippet":"Rain","timestamp":"2023-05-05T14:45:08Z",' +
        '"wordcount":101}]}}';
    }
    if (!url.includes('rvprop=timestamp')) {
      throw new Error('Missing revision timestamp');
    }
    return '{"query":{"pages":[{"pageid":6,"lastrevid":123,"title":"Rain","fullurl":"https://en.wikipedia.org/wiki/Rain",' +
      '"revisions":[{"timestamp":"2023-05-08T22:44:12Z"}],"extract":"Rain is water falling from clouds. ' +
      'People in many countries collect and use rainwater."}]}}';
  }
}

export default function searchOptionsTest() {
  describe('SearchOptions', () => {
    it('rotatesThreeSuggestionsAtATimeOnEverySource', 0, () => {
      for (const source of [Source.UK, Source.NIST, Source.Fed, Source.VOA, Source.Simple, Source.English]) {
        for (let i = 0; i < 12; i++) {
          const batch = suggestions(source, i);
          expect(new Set(batch).size).assertEqual(3);
          expect(suggestions(source, i + 1).some(word => batch.includes(word))).assertFalse();
        }
      }
      expect(suggestions(Source.VOA, 0).join()).assertEqual('科学,AI,商业');
    });

    it('neverPublishesAnUncheckedOrRejectedLessonAndKeepsSourceOrder', 0, () => {
      const queue = new LessonCandidates();
      queue.append([lesson('1'), lesson('2'), lesson('3'), lesson('1')]);
      queue.begin();
      expect(queue.finish('VOA:2', true).length).assertEqual(0);
      expect(queue.pending().length).assertEqual(2);
      expect(queue.finish('VOA:1', false).map(h => h.remoteId).join()).assertEqual('2');
      expect(queue.finish('VOA:3', true).map(h => h.remoteId).join()).assertEqual('3');
      expect(queue.append([lesson('1'), lesson('2')])).assertFalse();
      expect(queue.hasFailures()).assertFalse();
    });

    it('keepsMoreAvailableWhenEveryItemInTheFirstBatchIsHidden', 0, () => {
      const queue = new LessonCandidates();
      queue.append(['1', '2', '3', '4', '5', '6', '7'].map(id => lesson(id)));
      queue.begin();
      expect(queue.pending().length).assertEqual(6);
      for (const hit of queue.pending()) {
        expect(queue.finish(hit.key(), false).length).assertEqual(0);
      }
      expect(queue.hasMore()).assertTrue();
      queue.begin();
      expect(queue.pending()[0].remoteId).assertEqual('7');
      expect(queue.hasMore()).assertFalse();
    });

    it('retriesNetworkFailuresWithoutRecheckingRejectedItems', 0, () => {
      const queue = new LessonCandidates();
      queue.append([lesson('1'), lesson('2')]);
      queue.begin();
      queue.finish('VOA:1', false);
      queue.finish('VOA:2', undefined);
      expect(queue.hasFailures()).assertTrue();
      queue.retry();
      expect(queue.pending().length).assertEqual(1);
      expect(queue.finish('VOA:2', true)[0].remoteId).assertEqual('2');
      expect(queue.hasFailures()).assertFalse();
    });

    it('usesSourceSpecificCreditsAndOmitsUnknownAuthors', 0, () => {
      expect(byline(Source.VOA, 'VOA Learning English · Jane Doe wrote this story for VOA.')).assertEqual('Jane Doe');
      expect(byline(Source.VOA, 'VOA · Alex Ray reported this story for VOA News. Sam Lee adapted her report for Learning English.'))
        .assertEqual('Alex Ray / Sam Lee');
      expect(byline(Source.VOA, 'VOA Learning English')).assertEqual('');
      expect(byline(Source.UK, 'GOV.UK · HM Treasury · Licence')).assertEqual('HM Treasury');
      expect(byline(Source.UK, 'GOV.UK · Licence')).assertEqual('');
      expect(byline(Source.NIST, 'NIST · A. Smith')).assertEqual('A. Smith');
      expect(byline(Source.English, '')).assertEqual('维基百科贡献者');
    });

    it('usesTheSameWordsAndScoreForAllArticleBodies', 0, () => {
      for (const source of [Source.UK, Source.NIST, Source.Fed, Source.VOA, Source.Simple, Source.English]) {
        const story = new Story(new Hit(source, '1', 'Story', ''));
        story.setBody([new Block('Title', true), new Block(('learn '.repeat(9) + 'learn. ').repeat(6))]);
        const tags = ArticleTags.fromStory(story);
        expect(tags.words).assertEqual(60);
        expect(tags.difficulty).assertEqual('适中 · ARI 7.1');
      }
      expect(scoreLabel(readingScore([new Block('Short.')]))).assertEqual('');
    });

    it('replacesTheWikiSearchEstimateWithTheSelectedRevision', 0, async () => {
      const net = new WikiStub();
      const hit = (await searchWiki(net, Source.English, 'rain', '')).items[0];
      expect(hit.published).assertEqual('2023-05-05');
      const story = await loadWiki(net, hit);
      const tags = ArticleTags.fromStory(story);
      expect(tags.published).assertEqual('2023-05-08');
      expect(tags.words === hit.words).assertFalse();
      expect(tags.difficulty).assertEqual('');
    });
  });
}
