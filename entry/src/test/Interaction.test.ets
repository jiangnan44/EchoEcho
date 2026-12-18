import { describe, expect, it } from '@ohos/hypium';
import { Hit, Source } from '../main/ets/article/Article';
import { News, loadNews, newsId } from '../main/ets/data/News';
import { Network } from '../main/ets/data/Network';
import { TapGuard } from '../main/ets/ui/TapGuard';

class RequestStub extends Network {
  calls: string[] = [];
  response: string = '';

  async get(url: string): Promise<string> {
    this.calls.push(url);
    return this.response;
  }
}

const NIST = 'https://www.nist.gov/news-events/news/2026/03/ai-models';
const FED = 'https://www.federalreserve.gov/newsevents/pressreleases/monetary20260212a.htm';
const PARAGRAPH = 'A group of researchers presented the results of the new study on Tuesday.';

function item(url: string, title: string): string {
  return '<item><link><![CDATA[' + url + ']]></link><title>' + title + '</title>' +
    '<description>Recent research</description><pubDate>Tue, 04 Mar 2025 22:00:39 +0000</pubDate></item>';
}

export default function interactionTest() {
  describe('Interaction', () => {
    it('acceptsTheFirstTapAndDoesNotExtendTheDeadlineAcrossRenders', 0, () => {
      let now = 0;
      const guard = new TapGuard(() => now);
      let taps = 0;
      const increment = (): void => { taps++; };
      guard.wrap('play', increment)();
      now = 999;
      const play = guard.wrap('play', increment);
      play();
      expect(taps).assertEqual(1);
      guard.wrap('close', increment)();
      expect(taps).assertEqual(2);
      now = 1000;
      play();
      play();
      expect(taps).assertEqual(3);
    });

    it('stopsTheSecondTapLandingOnTheBackButtonAfterNavigation', 0, () => {
      let now = 0;
      const bar = new TapGuard(() => now);
      let depth = 0;
      const settings = bar.wrap('leading', () => { depth++; });
      const back = bar.wrap('leading', () => { depth--; });
      settings();
      now = 80;
      back();
      expect(depth).assertEqual(1);
      now = 1000;
      back();
      now = 1100;
      settings();
      expect(depth).assertEqual(0);
    });

    it('isolatesRowsAndSupportsAShorterInterval', 0, () => {
      let now = 200;
      const guard = new TapGuard(() => now);
      let taps = 0;
      const increment = (): void => { taps++; };
      const first = guard.wrap('save:1', increment, 100);
      first();
      guard.wrap('save:2', increment)();
      now = 299;
      first();
      expect(taps).assertEqual(2);
      now = 300;
      first();
      expect(taps).assertEqual(3);
    });

    it('queriesTheUKIndexAndReadsTheMatchingEnglishDocumentOnly', 0, async () => {
      const stub = new RequestStub();
      stub.response = '{"start":10,"total":30,"results":[{"link":"/government/news/ai","title":"AI",' +
        '"public_timestamp":"2026-03-09T00:10:00Z"},{"title":"Skip","link":"https://other.example/news"}]}';
      const page = await new News().search(stub, Source.UK, 'AI & business', '10');
      expect(page.items.length).assertEqual(1);
      expect(page.items[0].published).assertEqual('2026-03-09');
      expect(page.next).assertEqual('12');
      expect(stub.calls[0].includes('&q=AI%20%26%20business&')).assertTrue();
      expect(stub.calls[0].endsWith('&start=10')).assertTrue();
      stub.response = '{"base_path":"/government/news/ai","document_type":"news_story","locale":"en",' +
        '"details":{"body":"<h2>Study</h2><p>' + PARAGRAPH + '</p><figure><p>skip</p></figure>"}}';
      const story = await loadNews(stub, page.items[0]);
      expect(stub.calls[1]).assertEqual('https://www.gov.uk/api/content/government/news/ai');
      expect(story?.blocks.length).assertEqual(2);
      expect(story?.blocks[0].heading).assertTrue();
      expect(story?.credit.includes('Open Government Licence')).assertTrue();
      stub.response = stub.response.replace('"en"', '"cy"');
      expect(await loadNews(stub, page.items[0]) === undefined).assertTrue();
    });

    it('filtersRecentFeedsLocallyAndRejectsForeignAndDuplicateUrls', 0, async () => {
      const news = new News();
      const stub = new RequestStub();
      stub.response = '<rss><channel>' + item(NIST, 'Artificial intelligence').replace('</item>', '<dc:creator>Alice Green</dc:creator></item>') +
        item(NIST, 'Duplicate') +
        item(NIST.replace('ai-models', 'fair'), 'Fair') + item(FED, 'Other') + '</channel></rss>';
      const matches = await news.search(stub, Source.NIST, 'AI research', '');
      expect(matches.items.length).assertEqual(1);
      expect(matches.items[0].author).assertEqual('Alice Green');
      expect(matches.items[0].published).assertEqual('2025-03-04');
      expect(matches.next).assertEqual('');
      expect((await news.search(stub, Source.NIST, 'unknown', '')).items.length).assertEqual(0);
      expect((await news.search(stub, Source.NIST, '', '')).items.length).assertEqual(2);
      expect(stub.calls.length).assertEqual(1);
      expect(stub.calls[0]).assertEqual('https://www.nist.gov/news-events/news/rss.xml');
      expect(newsId(Source.NIST, NIST.replace('.gov/', '.gov.example/'))).assertEqual('');
      expect(newsId(Source.Fed, FED + '?redirect=1')).assertEqual('');
      expect(newsId(Source.UK, 'https://www.gov.uk/government/news/../other')).assertEqual('');
    });

    it('keepsArticleParagraphsAndFallsBackForRestrictedOrMissingBodies', 0, async () => {
      const stub = new RequestStub();
      const nist = new Hit(Source.NIST, newsId(Source.NIST, NIST), 'NIST', '', NIST);
      stub.response = '<div class="text-with-summary"><figure><p>Ignore</p></figure><p>' + PARAGRAPH +
        '</p><script>Ignore</script></div><p>Footer</p>';
      const article = await loadNews(stub, nist);
      expect(article?.blocks.length).assertEqual(1);
      expect(article?.blocks[0].text).assertEqual(PARAGRAPH);
      stub.response = stub.response.replace(PARAGRAPH, PARAGRAPH + ' All rights reserved');
      expect(await loadNews(stub, nist) === undefined).assertTrue();
      stub.response = '<rss><channel>' + item(FED, 'Policy') + '</channel></rss>';
      const page = await new News().search(stub, Source.Fed, '', '');
      expect(page.items.length).assertEqual(1);
      stub.response = '<div id="article"><div class="col-xs-12 col-sm-8 col-md-8"><p>' +
        PARAGRAPH + '</p><p>For media inquiries, please email the press office.</p></div></div>';
      const release = await loadNews(stub, page.items[0]);
      expect(release?.blocks[0].text).assertEqual(PARAGRAPH);
      expect(release?.blocks.length).assertEqual(1);
      stub.response = '<p>' + PARAGRAPH + '</p>';
      expect(await loadNews(stub, page.items[0]) === undefined).assertTrue();
    });
  });
}
