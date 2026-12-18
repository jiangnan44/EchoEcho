import { Hit, SearchResult, Source, Story } from '../article/Article';
import { cleanLine, wikiBlocks } from '../article/Text';
import { Network } from './Network';
import { plainText, publicationDay } from './Markup';

interface WikiHit {
  pageid: number;
  title: string;
  snippet: string;
  wordcount: number;
  timestamp?: string;
}

interface Revision {
  timestamp: string;
}

interface PageProperties {
  disambiguation?: string;
}

interface WikiPage {
  pageid: number;
  title: string;
  lastrevid: number;
  revisions?: Revision[];
  extract: string;
  fullurl: string;
  pageprops?: PageProperties;
}

interface Query {
  search?: WikiHit[];
  pages?: WikiPage[];
}

interface Reply {
  query?: Query;
  continue?: Record<string, string | number>;
}

function host(source: Source): string {
  return source === Source.Simple ? 'https://simple.wikipedia.org' : 'https://en.wikipedia.org';
}

async function request(network: Network, source: Source, params: string): Promise<Reply> {
  const text = await network.get(host(source) + '/w/api.php?action=query&format=json&formatversion=2&' + params);
  const result = JSON.parse(text) as Reply;
  if (!result.query) {
    throw new Error('百科暂时无法处理这个请求，请稍后重试。');
  }
  return result;
}

export async function searchWiki(net: Network, source: Source, keyword: string, cursor: string): Promise<SearchResult> {
  const reply = await request(net, source,
    'list=search&srnamespace=0&srlimit=10&srsearch=' + encodeURIComponent(keyword) + cursor);
  const hits = reply.query?.search;
  if (!hits) {
    throw new Error('来源返回的搜索结果格式有误。');
  }
  let next = '';
  const token = reply.continue;
  if (token) {
    for (const name of Object.keys(token)) {
      next += '&' + encodeURIComponent(name) + '=' + encodeURIComponent(String(token[name]));
    }
  }
  return new SearchResult(hits.map((h: WikiHit) => {
    const hit = new Hit(source, String(h.pageid), h.title, cleanLine(plainText(h.snippet)), '', h.wordcount);
    hit.published = publicationDay(h.timestamp ?? '');
    return hit;
  }), next);
}

export async function loadWiki(net: Network, hit: Hit): Promise<Story> {
  const reply = await request(net, hit.source,
    'prop=pageprops%7Cinfo%7Cextracts%7Crevisions&rvprop=timestamp&ppprop=disambiguation&inprop=url&explaintext=1&exsectionformat=wiki&redirects=1&pageids=' +
    encodeURIComponent(hit.remoteId));
  const page = reply.query?.pages?.[0];
  if (!page?.extract || !page.lastrevid || !page.fullurl?.startsWith(host(hit.source) + '/') ||
    page.pageprops?.disambiguation !== undefined) {
    throw new Error('这是缺失页、消歧义页或无可读正文的条目，请选择其他结果。');
  }
  const story = new Story(new Hit(hit.source, String(page.pageid), page.title, '', page.fullurl));
  story.published = publicationDay(page.revisions?.[0]?.timestamp ?? '') || hit.published;
  story.credit = (hit.source === Source.Simple ? 'Simple English Wikipedia' : 'English Wikipedia') + ' 贡献者';
  story.revision = host(hit.source) + '/w/index.php?oldid=' + page.lastrevid;
  story.license = 'CC BY-SA 4.0';
  story.terms = 'https://creativecommons.org/licenses/by-sa/4.0/';
  story.setBody(wikiBlocks(page.extract));
  return story;
}
