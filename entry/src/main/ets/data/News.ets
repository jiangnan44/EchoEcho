import { DomUtils, parseDocument, Parser } from 'htmlparser2';
import { Block, Hit, SearchResult, Source, Story } from '../article/Article';
import { cleanLine } from '../article/Text';
import { MarkupHandler, plainText, publicationDay } from './Markup';
import { Network } from './Network';

const UK = 'https://www.gov.uk';
const NIST = 'https://www.nist.gov';
const FED = 'https://www.federalreserve.gov';

export function isNews(source: string): boolean {
  return source === Source.UK || source === Source.NIST || source === Source.Fed;
}

// Never fetch an arbitrary URL from an RSS document or an API result.
export function newsId(source: Source, url: string): string {
  if (source === Source.UK) {
    return /^https:\/\/www\.gov\.uk\/government\/news\/([a-z0-9][a-z0-9-]*)$/.exec(url)?.[1] ?? '';
  }
  if (source === Source.NIST) {
    return /^https:\/\/www\.nist\.gov\/news-events\/news\/(\d{4}\/\d{2}\/[a-z0-9][a-z0-9-]*)$/.exec(url)?.[1] ?? '';
  }
  if (source === Source.Fed) {
    return /^https:\/\/www\.federalreserve\.gov\/newsevents\/pressreleases\/([a-z]+\d{8}[a-z]+)\.htm$/.exec(url)?.[1] ?? '';
  }
  return '';
}

interface UKResult {
  link: string;
  title: string;
  description?: string;
  public_timestamp?: string;
}

interface UKResponse {
  start: number;
  total: number;
  results: UKResult[];
}

interface UKBody {
  body?: string;
}

interface UKOrganisation {
  title: string;
}

interface UKLinks {
  organisations?: UKOrganisation[];
}

interface UKArticle {
  base_path: string;
  document_type: string;
  locale: string;
  first_published_at?: string;
  withdrawn_notice?: Record<string, string>;
  details?: UKBody;
  links?: UKLinks;
}

function ukResults(text: string, offset: number): SearchResult {
  const data = JSON.parse(text) as UKResponse;
  if (!Array.isArray(data.results) || data.start !== offset || !Number.isSafeInteger(data.total)) {
    throw new Error('无法识别英国新闻搜索结果。');
  }
  const items: Hit[] = [];
  const seen = new Set<string>();
  for (const item of data.results) {
    const url = UK + item.link;
    const id = newsId(Source.UK, url);
    if (!id || seen.has(id) || !item.title) {
      continue;
    }
    const hit = new Hit(Source.UK, id, cleanLine(item.title), cleanLine(item.description ?? ''), url);
    hit.published = publicationDay(item.public_timestamp ?? '');
    hit.section = '英国新闻';
    items.push(hit);
    seen.add(id);
  }
  if (data.results.length && !items.length) {
    throw new Error('未识别到可用的英国新闻链接。');
  }
  const next = offset + data.results.length;
  return new SearchResult(items, items.length && next < data.total ? next.toString() : '');
}

function feedResults(xml: string, source: Source, keyword: string): SearchResult {
  const doc = parseDocument(xml, { xmlMode: true });
  const feed = DomUtils.getFeed(doc.children);
  const authors = new Map<string, string>();
  if (source === Source.NIST) {
    for (const entry of DomUtils.getElementsByTagName('item', doc)) {
      const link = DomUtils.getElementsByTagName('link', entry)[0];
      const creator = DomUtils.getElementsByTagName('dc:creator', entry)[0];
      if (link && creator) {
        authors.set(DomUtils.textContent(link).trim(), cleanLine(DomUtils.textContent(creator)));
      }
    }
  }
  const hits: Hit[] = [];
  const seen = new Set<string>();
  const words = keyword.toLowerCase().split(/\s+/);
  for (const item of feed?.items ?? []) {
    const url = item.link ?? '';
    const id = newsId(source, url);
    const title = cleanLine(item.title ?? '');
    if (!id || !title || seen.has(id)) {
      continue;
    }
    seen.add(id);
    const summary = cleanLine(plainText(item.description ?? ''));
    const haystack = (title + ' ' + summary).toLowerCase();
    if (!words.every(word => word === 'ai' ? /\bai\b|artificial intelligence/.test(haystack) : haystack.includes(word))) {
      continue;
    }
    const hit = new Hit(source, id, title, title === summary ? '' : summary, url);
    hit.author = authors.get(url) ?? '';
    hit.section = source === Source.NIST ? '科技动态' : '财经公告';
    if (item.pubDate && Number.isFinite(item.pubDate.getTime())) {
      hit.published = item.pubDate.toISOString().slice(0, 10);
    }
    hits.push(hit);
  }
  if (!seen.size) {
    throw new Error('暂时无法识别新闻订阅，请稍后重试。');
  }
  return new SearchResult(hits);
}

// Cache the public feed within one search page. Keywords stay on the device for these two sources.
class Feed {
  text: string;
  expires: number = Date.now() + 15 * 60000;

  constructor(text: string) {
    this.text = text;
  }
}

export class News {
  private feeds = new Map<Source, Feed>();

  async search(net: Network, source: Source, query: string, cursor: string): Promise<SearchResult> {
    const keyword = query.trim();
    if (source === Source.UK) {
      const offset = Number(cursor);
      if (!Number.isSafeInteger(offset) || offset < 0) {
        throw new Error('无效的新闻页码。');
      }
      const filter = keyword ? '&q=' + encodeURIComponent(keyword) : '&order=-public_timestamp';
      const url = UK + '/api/search.json?filter_content_store_document_type=news_story' + filter +
        '&count=10&fields=title,link,description,public_timestamp&start=' + offset;
      return ukResults(await net.get(url), offset);
    }
    if (source !== Source.NIST && source !== Source.Fed) {
      throw new Error('未知新闻来源。');
    }
    const cached = this.feeds.get(source);
    if (cached && cached.expires > Date.now()) {
      return feedResults(cached.text, source, keyword);
    }
    const text = await net.get(source === Source.NIST ? NIST + '/news-events/news/rss.xml' : FED + '/feeds/press_all.xml');
    const result = feedResults(text, source, keyword);
    this.feeds.set(source, new Feed(text));
    return result;
  }
}

function articleHtml(source: Source, text: string): string {
  const doc = parseDocument(text);
  if (source === Source.NIST) {
    const body = DomUtils.getElementsByClassName('text-with-summary', doc)[0];
    return body ? DomUtils.getInnerHTML(body) : '';
  }
  const article = DomUtils.getElementById('article', doc);
  if (!article) {
    return '';
  }
  const body = DomUtils.getElementsByClassName((classes: string) =>
    (classes ?? '').trim().replace(/\s+/g, ' ') === 'col-xs-12 col-sm-8 col-md-8', article)[0];
  return body ? DomUtils.getInnerHTML(body) : '';
}

// Keep English paragraphs, subheads and list items. Do not include embeds or media credits as article text.
function newsBlocks(html: string, source: Source): Block[] {
  const blocks: Block[] = [];
  let buffer = '';
  let depth = 0;
  let skip = 0;
  let paragraph = 0;
  const handler: MarkupHandler = {
    onopentag: (name: string, attrs: Record<string, string>) => {
      depth++;
      if (skip) {
        return;
      }
      if (['script', 'style', 'aside', 'nav', 'iframe', 'figure', 'video', 'audio', 'table', 'form'].includes(name) ||
        /nist-image|caption|attachment|contact-block|share-menu/.test(attrs['class'] ?? '')) {
        skip = depth;
      } else if (!paragraph && ['p', 'h2', 'h3', 'li'].includes(name)) {
        paragraph = depth;
        buffer = '';
      } else if (name === 'br' || name === 'li' || name === 'p') {
        buffer += ' ';
      }
    },
    ontext: (text: string) => {
      if (paragraph && !skip) {
        buffer += text;
      }
    },
    onclosetag: (name: string) => {
      if (depth === paragraph) {
        const line = cleanLine(buffer);
        if (line && !(source === Source.Fed && /^For media inquiries\b/i.test(line))) {
          blocks.push(new Block(line, name === 'h2' || name === 'h3'));
        }
        paragraph = 0;
      }
      if (depth === skip) {
        skip = 0;
      }
      depth--;
    }
  };
  new Parser(handler).end(html);
  return blocks;
}

export async function loadNews(net: Network, hit: Hit): Promise<Story | undefined> {
  if (!hit.remoteId || newsId(hit.source, hit.url) !== hit.remoteId) {
    throw new Error('无法确认新闻链接。');
  }
  const story = new Story(hit);
  let html: string;
  if (hit.source === Source.UK) {
    const path = hit.url.substring(UK.length);
    const page = JSON.parse(await net.get(UK + '/api/content' + path)) as UKArticle;
    if (page.base_path !== path || page.locale !== 'en' || page.document_type !== 'news_story' ||
      (page.withdrawn_notice && Object.keys(page.withdrawn_notice).length)) {
      return undefined;
    }
    html = page.details?.body ?? '';
    const names = page.links?.organisations?.map(org => org.title).join(', ') ?? '';
    story.credit = 'GOV.UK' + (names ? ' · ' + names : '') +
      ' · Contains public sector information licensed under the Open Government Licence v3.0.';
    story.license = 'Open Government Licence v3.0';
    story.terms = 'https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/';
    story.published = publicationDay(page.first_published_at ?? '') || hit.published;
  } else {
    html = articleHtml(hit.source, await net.get(hit.url));
    if (hit.source === Source.NIST) {
      story.credit = 'National Institute of Standards and Technology (NIST)' + (hit.author ? ' · ' + hit.author : '');
      story.license = 'NIST 使用说明';
      story.terms = NIST + '/copyrights-disclaimers';
    } else {
      story.credit = 'Board of Governors of the Federal Reserve System';
      story.license = '美联储使用说明';
      story.terms = FED + '/disclaimer.htm';
    }
  }
  if (!html || /©|&copy;|copyright|all rights reserved|reprinted (?:by|with) permission/i.test(html)) {
    return undefined;
  }
  try {
    story.setBody(newsBlocks(html, hit.source));
  } catch {
    return undefined;
  }
  return story;
}
