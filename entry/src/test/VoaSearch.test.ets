import { describe, expect, it } from '@ohos/hypium';
import { Hit, Source } from '../main/ets/article/Article';
import { lessonId, searchItems, VOA } from '../main/ets/data/Markup';
import { Network } from '../main/ets/data/Network';
import { loadLesson, mixChannels, previewLesson, topicKeyword } from '../main/ets/data/VoA';

function card(url: string, icon: string = ''): string {
  return '<li><a href="' + url + '">' + icon + '</a><a href="' + url +
    '"><h4 class="media-block__title">Work &amp; <b>AI</b></h4><p>How <b>AI</b> helps.</p></a></li>';
}

class SampleLesson extends Network {
  text: string = '';

  async get(url: string): Promise<string> {
    return '<div id="article-content"><p>Scientists evaluated the results of an experiment on learning.</p>' +
      '<p>' + this.text + '</p></div>';
  }
}

export default function voaSearchTest() {
  describe('VoaSearch', () => {
    it('normalizesWholeTopicsAndPreservesOtherQueries', 0, () => {
      expect(topicKeyword(' 科学 ')).assertEqual('science');
      expect(topicKeyword('ai')).assertEqual('artificial intelligence');
      expect(topicKeyword('人工智能')).assertEqual(topicKeyword('AI'));
      expect(topicKeyword('商业')).assertEqual('business');
      expect(topicKeyword(' AI & business ')).assertEqual('AI & business');
      expect(topicKeyword('training')).assertEqual('training');
    });
    it('interleavesChannelsWithoutLosingUnevenTails', 0, () => {
      const a = new Hit(Source.VOA, '1', 'Science', '');
      const b = new Hit(Source.VOA, '2', 'Health', '');
      const c = new Hit(Source.VOA, '3', 'Words', '');
      const d = new Hit(Source.VOA, '4', 'Business', '');
      expect(mixChannels([[a, b], [], [c, a, d]]).map(hit => hit.remoteId).join()).assertEqual('1,3,2,4');
    });
    it('selectsOnlyUniqueArticleCardsInsideSearchResults', 0, () => {
      const url = '/a/ai-in-science/345.html';
      const html = '<ul>' + card('/a/footer/3.html') + '</ul><div id="search-results"><ul>' +
        card(url) + card(VOA + url) + card('https://example.org/a/foo/42.html') +
        card('/a/201.html', '<span class="ico ico-video ico--media-type"></span>') +
        card('/a/200.html', '<i class="ico-audio"></i>') + '</ul></div>';
      const found = searchItems(html, 1);
      expect(found.items.length).assertEqual(1);
      expect(found.items[0].title).assertEqual('Work & AI');
      expect(found.items[0].summary).assertEqual('How AI helps.');
      expect(found.items[0].url).assertEqual(VOA + url);
      expect(found.items[0].key()).assertEqual('VOA:345');
      expect(found.next).assertEqual('');
    });
    it('advancesFromOneBasedPageUsingZeroBasedNavigation', 0, () => {
      const html = '<div id="search-results"><ul>' + card('/a/work/12.html') + '</ul>' +
        '<a href="/s?k=business&amp;pi=0&amp;pp=10 ">1</a><a href="/s?k=business&amp;pi=1&amp;pp=10 ">2</a>' +
        '<a href="https://example.org/s?pi=2">3</a></div>';
      expect(searchItems(html, 1).next).assertEqual('2');
      expect(searchItems(html, 2).next).assertEqual('');
    });
    it('distinguishesEmptyResultsFromChangedMarkup', 0, () => {
      const empty = '<div id="search-results"><span class="srch-result__results-count">0</span></div>';
      expect(searchItems(empty, 1).items.length).assertEqual(0);
      for (const page of ['<h1>Service unavailable</h1>', empty.replace('>0<', '>8<')]) {
        let failed = false;
        try {
          searchItems(page, 1);
        } catch {
          failed = true;
        }
        expect(failed).assertTrue();
      }
    });
    it('rejectsOffsiteAndNonArticleUrls', 0, () => {
      expect(lessonId(VOA + '/a/one/4.html')).assertEqual('4');
      expect(lessonId(VOA + '.example.org/a/234.html')).assertEqual('');
      expect(lessonId(VOA + '/a/../23.html')).assertEqual('');
      expect(lessonId(VOA + '/a/path/23.html?dest=other')).assertEqual('');
    });
    it('allowsAVoaNewsAdaptationOnlyWithBothCreditsAndNoAgencyFlag', 0, async () => {
      const net = new SampleLesson();
      const hit = new Hit(Source.VOA, '17', 'News', '', VOA + '/a/news/17.html');
      const original = 'A reporter reported this story for VOA News. ';
      const adaptation = 'A colleague adapted her report for Learning English.';
      net.text = original + adaptation;
      const allowed = await previewLesson(net, hit);
      expect(allowed.story?.credit.includes('learningenglish.voanews.com')).assertTrue();
      expect(allowed.onlineReason).assertEqual('');
      for (const text of [original, adaptation, original + adaptation + ' Based on AFP.']) {
        net.text = text;
        const restricted = await previewLesson(net, hit);
        expect(restricted.story === undefined).assertTrue();
        expect(restricted.onlineReason.length > 0).assertTrue();
      }
    });
    it('keepsSyndicatedAndUncreditedReportsWebOnly', 0, async () => {
      const net = new SampleLesson();
      const hit = new Hit(Source.VOA, '42', 'Science', '', VOA + '/a/science/42.html');
      const byline = 'A writer wrote this report for VOA Learning English.';
      for (const credit of ['', byline + ' Based on Reuters.', byline + ' Based on The Associated Press.']) {
        net.text = credit;
        expect((await loadLesson(net, hit)) === undefined).assertTrue();
      }
      net.text = byline;
      expect((await loadLesson(net, hit))?.key).assertEqual('VOA:42');
    });
  });
}
