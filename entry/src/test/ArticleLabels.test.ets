import { describe, expect, it } from '@ohos/hypium';
import { Block, Hit, Source, Story } from '../main/ets/article/Article';
import { readingDifficulty, readingScore, scoreLabel } from '../main/ets/article/Readability';
import { LessonPreviews } from '../main/ets/data/LessonPreviews';
import { feedItems, parseLesson, searchItems, VOA } from '../main/ets/data/Markup';
import { Network } from '../main/ets/data/Network';
import { LessonPreview, previewLesson } from '../main/ets/data/VoA';

function article(id: string): Hit {
  return new Hit(Source.VOA, id, 'Test', '', VOA + '/a/sample/' + id + '.html');
}

class SamplePage extends Network {
  async get(url: string): Promise<string> {
    return '<time pubdate="pubdate" datetime="2025-03-04T22:00:39&#x2B;00:00"></time>' +
      '<div id="article-content"><h2>The heading</h2><p>' + 'The big dog can run. '.repeat(12) +
      '</p><p>Someone wrote this story for VOA Learning English.' +
      (url.endsWith('/2.html') ? ' Source: Reuters.' : '') + '</p></div>';
  }
}

export default function articleLabelsTest() {
  describe('ArticleLabels', () => {
    it('usesTheDayPrintedOnTheCardAndSkipsInvalidDates', 0, () => {
      const html = '<div id="search-results"><ul><li><a href="/a/one/1.html"><h4>A title</h4></a>' +
        '<span class="date date--mb date--size-3"> September 07, 2023 </span></li></ul></div>';
      expect(searchItems(html, 1).items[0].published).assertEqual('2023-09-07');
      expect(searchItems(html.replace('September 07, 2023', 'February 29, 2023'), 1).items[0].published)
        .assertEqual('');
    });

    it('keepsTheFeedDayAcrossMidnightInChina', 0, () => {
      const xml = '<rss><channel><item><title>One</title><description>Text</description><link>' +
        article('7').url + '</link><pubDate>Tue, 04 Mar 2025 22:00:39 +0000</pubDate></item></channel></rss>';
      expect(feedItems(xml)[0].published).assertEqual('2025-03-04');
      expect(feedItems(xml.replace('Tue, 04 Mar 2025 22:00:39 +0000', 'unknown'))[0].published).assertEqual('');
      expect(parseLesson('<time datetime="2025-03-05">Last updated</time>').published).assertEqual('');
    });

    it('matchesReaderWordsAndUsesPublishedTimeForCuratedResults', 0, async () => {
      const preview = await previewLesson(new SamplePage(), article('1'));
      expect(preview.tags.words).assertEqual(68);
      expect(preview.story?.words).assertEqual(preview.tags.words);
      expect(preview.tags.difficulty.startsWith('较易 · ARI ')).assertTrue();
      expect(preview.tags.published).assertEqual('2025-03-04');
      expect(preview.story?.published).assertEqual(preview.tags.published);
    });

    it('retainsMetricsButNoSyndicatedBody', 0, async () => {
      const preview = await previewLesson(new SamplePage(), article('2'));
      expect(preview.tags.words).assertEqual(70);
      expect(preview.onlineReason).assertEqual('含通讯社来源标记');
      expect(preview.story === undefined).assertTrue();
      expect(preview.tags.difficulty.startsWith('较易 · ARI ')).assertTrue();
    });

    it('matchesTheSettingsGuideAndClassifiesBeforeRounding', 0, () => {
      expect(scoreLabel(5.99)).assertEqual('较易 · ARI 6.0');
      expect(scoreLabel(6)).assertEqual('适中 · ARI 6.0');
      expect(scoreLabel(8.5)).assertEqual('适中 · ARI 8.5');
      expect(scoreLabel(9)).assertEqual('较难 · ARI 9.0');
      const first = 'word '.repeat(15) + 'word. ';
      expect(readingScore([new Block(first.repeat(2) + 'word '.repeat(16) + 'word.')]) === undefined).assertTrue();
      expect(readingScore([new Block(first.repeat(2) + 'word '.repeat(17) + 'word.')]) !== undefined).assertTrue();
      expect(readingScore([new Block(('word '.repeat(24) + 'word. ').repeat(2))]) === undefined).assertTrue();
    });

    it('usesBothWordAndSentenceLengthAndIgnoresHeadings', 0, () => {
      const heading = new Block('Internationalization '.repeat(300), true);
      expect(readingDifficulty([heading, new Block('A short note.')])).assertEqual('');
      expect(readingDifficulty([new Block('Short words '.repeat(45))])).assertEqual('');
      expect(readingDifficulty([heading, new Block('The big dog can run. '.repeat(10))])).assertEqual('较易');
      expect(readingDifficulty([new Block(('learn '.repeat(9) + 'learn. ').repeat(6))])).assertEqual('适中');
      expect(readingDifficulty([new Block(('learn '.repeat(19) + 'learn. ').repeat(3))])).assertEqual('较难');
      expect(readingDifficulty([new Block('Astronomers investigated extraordinary observations carefully. '.repeat(10))]))
        .assertEqual('较难');
    });

    it('keepsVocabularyButDropsPageActionsAndRelatedHeadlines', 0, () => {
      const body = '<div id="article-content"><p>Share</p><p>Share ideas with your friends.</p>' +
        '<h2>Words in This Story</h2><p>Related words are connected.</p>';
      const actions = '<li>Share</li><li>Share</li><li>See comments</li><li>Follow us</li><li>Print</li>';
      const related = '<h2>Related</h2><li>Another headline</li></div>';
      for (const footer of [related, actions + related, '<p>This item is part of</p><li>Science</li>' + actions + related]) {
        const lesson = parseLesson(body + footer);
        expect(lesson.blocks.length).assertEqual(4);
        expect(lesson.blocks[3].text).assertEqual('Related words are connected.');
      }
    });

    it('limitsConcurrentFetchesAndIgnoresLateCallbacks', 0, async () => {
      const started: string[] = [];
      const reported: string[] = [];
      const queue = new LessonPreviews(async (net: Network, hit: Hit) => {
        started.push(hit.remoteId);
        return new LessonPreview(new Story(hit));
      }, (key: string) => { reported.push(key); });
      queue.show([article('1'), article('2'), article('3')]);
      expect(started.join()).assertEqual('1,2');
      queue.show([article('2'), article('3')]);
      expect(started.join()).assertEqual('1,2,3');
      await Promise.resolve();
      expect(reported.join()).assertEqual('VOA:2,VOA:3');
      const found = await queue.take(article('2'));
      expect(found.story?.key).assertEqual('VOA:2');
      expect(started.length).assertEqual(3);
      queue.show([article('4')]);
      queue.clear();
      await Promise.resolve();
      expect(reported.length).assertEqual(2);
    });

    it('handsOffAnInFlightPreviewWithoutCachingMutableProgress', 0, async () => {
      let requests = 0;
      let reports = 0;
      const queue = new LessonPreviews(async (net: Network, hit: Hit) => {
        requests++;
        return new LessonPreview(new Story(hit));
      }, () => { reports++; });
      queue.show([article('1')]);
      const opened = await queue.take(article('1'));
      expect(requests).assertEqual(1);
      expect(reports).assertEqual(0);
      opened.story!.savedAt = 123;
      const again = await queue.take(article('1'));
      expect(requests).assertEqual(2);
      expect(again.story?.savedAt).assertEqual(0);
    });

    it('allowsExplicitRetryAfterPreviewFailure', 0, async () => {
      let attempts = 0;
      const queue = new LessonPreviews(async (net: Network, hit: Hit) => {
        if (++attempts === 1) {
          throw new Error('Offline');
        }
        return new LessonPreview(new Story(hit));
      }, () => {});
      queue.show([article('1')]);
      await Promise.resolve();
      const result = await queue.take(article('1'));
      expect(result.story?.key).assertEqual('VOA:1');
      expect(attempts).assertEqual(2);
    });
  });
}
