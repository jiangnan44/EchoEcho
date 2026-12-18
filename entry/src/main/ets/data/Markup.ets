import { DomUtils, parseDocument, parseFeed, Parser } from 'htmlparser2';
import { Block, Hit, SearchResult, Source } from '../article/Article';
import { cleanLine } from '../article/Text';

export interface MarkupHandler {
  onopentag?: (tag: string, attrs: Record<string, string>) => void;
  ontext: (text: string) => void;
  onclosetag?: (tag: string) => void;
}

export function plainText(html: string): string {
  let result = '';
  const handler: MarkupHandler = {
    ontext: (text: string): void => {
      result += text;
    }
  };
  new Parser(handler).end(html);
  return result;
}

export const VOA = 'https://learningenglish.voanews.com';

export function lessonId(url: string): string {
  const match = /^https:\/\/learningenglish\.voanews\.com\/a\/(?:[a-zA-Z0-9_-]+\/)?(\d+)\.html$/.exec(url);
  return match ? match[1] : '';
}

const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December'];

// Keep the source calendar day, even when the device is several hours ahead of VOA.
export function publicationDay(value: string): string {
  const named = /^([A-Za-z]+) (\d{1,2}), (\d{4})$/.exec(value);
  const iso = /^(\d{4}-\d{2}-\d{2})(?:T|\s|$)/.exec(value);
  let day = iso ? iso[1] : '';
  if (named) {
    const month = MONTHS.indexOf(named[1]) + 1;
    day = named[3] + '-' + month.toString().padStart(2, '0') + '-' + named[2].padStart(2, '0');
  }
  if (!day) {
    return '';
  }
  const date = new Date(day + 'T00:00:00Z');
  return Number.isFinite(date.getTime()) && date.toISOString().slice(0, 10) === day ? day : '';
}

// Read only result cards. Pagination links advertise the next index, never a URL to request.
export function searchItems(html: string, page: number): SearchResult {
  const doc = parseDocument(html);
  const results = DomUtils.getElementById('search-results', doc);
  if (!results) {
    throw new Error('无法识别 VOA 搜索页，请稍后重试。');
  }
  const hits: Hit[] = [];
  const seen = new Set<string>();
  const cards = DomUtils.getElementsByTagName('li', results);
  for (const card of cards) {
    const titleNode = DomUtils.getElementsByTagName('h4', card)[0];
    if (!titleNode || DomUtils.getElementsByClassName((s: string) =>
      /(?:^|\s)ico-(?:video|audio)(?:\s|$)/.test(s), card).length) {
      continue;
    }
    const title = cleanLine(DomUtils.textContent(titleNode));
    const href = DomUtils.getElementsByTagName('a', card)[0]?.attribs['href'] ?? '';
    const url = href.startsWith('/a/') ? VOA + href : href;
    const id = lessonId(url);
    if (!title || !id || seen.has(id)) {
      continue;
    }
    const description = DomUtils.getElementsByTagName('p', card)[0];
    const summary = description ? cleanLine(DomUtils.textContent(description)) : '';
    const hit = new Hit(Source.VOA, id, title, summary, url);
    hit.section = '站内搜索';
    const date = DomUtils.getElementsByClassName((s: string) => /(?:^|\s)date(?:\s|$)/.test(s), card)[0];
    if (date) {
      hit.published = publicationDay(cleanLine(DomUtils.textContent(date)));
    }
    hits.push(hit);
    seen.add(id);
  }
  const count = DomUtils.getElementsByClassName('srch-result__results-count', results)[0];
  if (!hits.length && (!count || cleanLine(DomUtils.textContent(count)) !== '0')) {
    throw new Error('未识别到 VOA 文字报道，请换个关键词或稍后重试。');
  }
  // The HTML uses zero-based link indices, but /s accepts one-based pages (0 and 1 both serve page 1).
  const hasMore = DomUtils.getElementsByTagName('a', results).some(link => {
    const href = (link.attribs['href'] ?? '').trim();
    return href.startsWith('/s?') && /[?&]pi=(\d+)(?:&|$)/.exec(href)?.[1] === page.toString();
  });
  return new SearchResult(hits, hasMore ? (page + 1).toString() : '');
}

export function feedItems(xml: string): Hit[] {
  const feed = parseFeed(xml, { xmlMode: true });
  const hits: Hit[] = [];
  const titles = new Set<string>();
  if (feed) {
    for (const item of feed.items) {
      const url = item.link ?? '';
      const id = lessonId(url);
      // RSS feeds mix audio-only entries and lessons, often with the same title.
      const title = cleanLine(item.title ?? '');
      const summary = cleanLine(plainText(item.description ?? ''));
      if (id && title && summary && !titles.has(title.toLowerCase())) {
        titles.add(title.toLowerCase());
        const hit = new Hit(Source.VOA, id, title, summary, url);
        if (item.pubDate && Number.isFinite(item.pubDate.getTime())) {
          hit.published = item.pubDate.toISOString().slice(0, 10);
        }
        hits.push(hit);
      }
    }
  }
  if (hits.length === 0) {
    throw new Error('栏目暂时没有可识别的文章。');
  }
  return hits;
}

export function isVoaMp3(url: string): boolean {
  return /^https:\/\/voa-audio\.voanews\.(?:eu|com)\/vle\/(?:[\w-]+\/)*[\w-]+\.mp3(?:\?download=1)?$/i.test(url);
}

export class LessonContent {
  published: string = '';
  blocks: Block[] = [];
  audioUrl: string = '';
}

// The official player is nested inside an embed. Keep its MP3 separate from lesson text.
export function parseLesson(html: string): LessonContent {
  const lesson = new LessonContent();
  let audioDepth = 0;
  let foundPlayer = false;
  let depth = 0;
  let root = 0;
  let skip = 0;
  let paragraph = 0;
  let buffer = '';
  const ignored = ['script', 'style', 'iframe', 'audio', 'video', 'figure', 'aside', 'noscript', 'nav', 'form'];
  const handler: MarkupHandler = {
    onopentag: (name: string, attrs: Record<string, string>): void => {
      depth++;
      if (!lesson.published && name === 'time' && attrs['pubdate'] !== undefined) {
        lesson.published = publicationDay(attrs['datetime'] ?? '');
      }
      if (!root && attrs['id'] === 'article-content') {
        root = depth;
      }
      if (!root) {
        return;
      }
      if (!foundPlayer && (attrs['class'] ?? '').split(/\s+/).includes('media-pholder--audio')) {
        foundPlayer = true;
        audioDepth = depth;
      }
      if (audioDepth) {
        const url = name === 'a' ? attrs['href'] : (name === 'source' || name === 'audio') ? attrs['src'] : '';
        // Select the smaller of VOA's 64/128 kbps variants when both are available.
        if (url && isVoaMp3(url) && (!lesson.audioUrl || /_hq\.mp3/i.test(lesson.audioUrl))) {
          lesson.audioUrl = url;
        }
      }
      if (skip) {
        return;
      }
      if (ignored.includes(name) || /wsw__embed|media-pholder|share-menu/.test(attrs['class'] ?? '')) {
        skip = depth;
      } else if (name === 'p' || name === 'h2' || name === 'h3' || name === 'li') {
        paragraph = depth;
        buffer = '';
      } else if (name === 'br') {
        buffer += ' ';
      }
    },
    ontext: (chunk: string): void => {
      if (paragraph && !skip) {
        buffer += chunk;
      }
    },
    onclosetag: (tag: string): void => {
      if (depth === paragraph) {
        const text = cleanLine(buffer);
        if (text && !/^[_\-\s]+$/.test(text)) {
          lesson.blocks.push(new Block(text, tag === 'h2' || tag === 'h3'));
        }
        paragraph = 0;
      }
      if (depth === skip) {
        skip = 0;
      }
      if (depth === audioDepth) {
        audioDepth = 0;
      }
      if (depth === root) {
        root = 0;
      }
      depth--;
    }
  };
  new Parser(handler).end(html);
  // VOA sometimes places its category links, share controls and recommendations
  // inside article-content, after the lesson's vocabulary notes.
  const footer = lesson.blocks.findIndex((block: Block, index: number) => {
    if (block.heading && block.text === 'Related') {
      return true;
    }
    if (block.text === 'This item is part of') {
      return true;
    }
    return block.text === 'Share' && /^(See comments|Follow us|Print)$/.test(lesson.blocks[index + 1]?.text ?? '');
  });
  if (footer >= 0) {
    lesson.blocks.splice(footer);
    while (lesson.blocks.length && lesson.blocks[lesson.blocks.length - 1].text === 'Share') {
      lesson.blocks.pop();
    }
  }
  return lesson;
}
