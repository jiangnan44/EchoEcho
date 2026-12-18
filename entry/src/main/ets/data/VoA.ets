import { Hit, SearchResult, Source, Story } from '../article/Article';
import { ArticleTags } from '../article/ArticleTags';
import { Network } from './Network';
import { feedItems, lessonId, parseLesson, searchItems, VOA } from './Markup';

interface Channel {
  key: string;
  name: string;
}

const CHANNELS: Channel[] = [
  { key: 'zmg_pl-vomx-tpeymtm', name: '科学与技术' },
  { key: 'zti_qvl-vomx-tpekgvqr', name: 'Ask a Teacher' },
  { key: 'ztmp_l-vomx-tpek-__', name: '教育' },
  { key: 'zoroqql-vomx-tpeptpqq', name: 'Everyday Grammar' },
  { key: 'zmmpql-vomx-tpey-_q', name: '健康' },
  { key: 'zmypyl-vomx-tpeyry_', name: 'Words and Their Stories' }
];

export function topicKeyword(input: string): string {
  const word = input.trim();
  switch (word.toLowerCase()) {
    case '科学':
    case 'science':
      return 'science';
    case 'ai':
    case '人工智能':
    case 'artificial intelligence':
      return 'artificial intelligence';
    case '商业':
    case '商务':
    case 'business':
      return 'business';
    default:
      return word;
  }
}

// One starter per topic. These are links, not cached articles. Use the normal byline and audio checks on open.
function starter(keyword: string): Hit | undefined {
  let path = '';
  let title = '';
  if (keyword === 'science') {
    path = 'wilbur-and-orville-wright-the-first-airplane/7998765.html';
    title = 'Wilbur and Orville Wright: The First Airplane';
  } else if (keyword === 'artificial intelligence') {
    path = 'study-finds-ai-tools-help-but-also-hurt-worker-performance/7296498.html';
    title = 'Study Finds AI Tools Help but also Hurt Worker Performance';
  } else if (keyword === 'business') {
    path = 'tech-start-up-outside-silicon-valley/3627307.html';
    title = 'Can You Start a Technology Company Outside of Silicon Valley?';
  } else {
    return undefined;
  }
  const url = VOA + '/a/' + path;
  const hit = new Hit(Source.VOA, lessonId(url), title, '', url);
  hit.section = '主题选读';
  return hit;
}

export function mixChannels(parts: Hit[][]): Hit[] {
  const all: Hit[] = [];
  const seen = new Set<string>();
  for (let i = 0; parts.some(part => i < part.length); i++) {
    for (const part of parts) {
      const hit = part[i];
      if (hit && !seen.has(hit.remoteId)) {
        all.push(hit);
        seen.add(hit.remoteId);
      }
    }
  }
  return all;
}

export class Lessons {
  private cached: Hit[] = [];
  private expires: number = 0;
  private requests: Network[] = [];

  cancel(): void {
    this.requests.forEach((request: Network) => request.cancel());
    this.requests = [];
  }

  private async readFeed(net: Network, channel: Channel): Promise<Hit[]> {
    try {
      const items = feedItems(await net.get(VOA + '/api/' + channel.key));
      items.forEach(hit => { hit.section = channel.name; });
      return items;
    } catch {
      return [];
    }
  }

  private async browse(): Promise<SearchResult> {
    if (Date.now() < this.expires) {
      return new SearchResult(this.cached);
    }
    const requests = CHANNELS.map(() => new Network());
    this.requests = requests;
    const parts = await Promise.all(CHANNELS.map((channel: Channel, n: number) => this.readFeed(requests[n], channel)));
    if (this.requests !== requests) {
      throw new Error('已取消');
    }
    this.requests = [];
    const all = mixChannels(parts);
    if (!all.length) {
      throw new Error('暂时无法读取 VOA 栏目，请检查网络或稍后重试。');
    }
    if (parts.some(part => !part.length)) {
      return new SearchResult(all, '', '部分栏目暂时不可用，已显示其他栏目的文章。');
    }
    this.cached = all;
    this.expires = Date.now() + 15 * 60 * 1000;
    return new SearchResult(all);
  }

  async search(input: string, cursor: string = ''): Promise<SearchResult> {
    this.cancel();
    const keyword = topicKeyword(input);
    if (!keyword) {
      return this.browse();
    }
    const page = cursor ? Number(cursor) : 1;
    const net = new Network();
    const requests = [net];
    this.requests = requests;
    const selected = page === 1 ? starter(keyword) : undefined;
    try {
      const url = VOA + '/s?k=' + encodeURIComponent(keyword) + '&tab=news&pi=' + page + '&r=any&pp=10&ordering=mostrelevant';
      const result = searchItems(await net.get(url), page);
      if (selected) {
        selected.published = result.items.find(hit => hit.remoteId === selected.remoteId)?.published ?? '';
        result.items = [selected].concat(result.items.filter(hit => hit.remoteId !== selected.remoteId));
      }
      return result;
    } catch (error) {
      if (page > 1 || this.requests !== requests) {
        throw error as Error;
      }
      const q = keyword.toLowerCase();
      const local = this.cached.filter(hit => {
        const text = (hit.title + ' ' + hit.summary).toLowerCase();
        return text.includes(q) || (q === 'artificial intelligence' && /\bai\b/.test(text));
      });
      if (!local.length && !selected) {
        throw error as Error;
      }
      const fallback = selected ? [selected].concat(local.filter(hit => hit.remoteId !== selected.remoteId)) : local;
      return new SearchResult(fallback, '', 'VOA 站内搜索暂不可用，仅显示选读或最近浏览的栏目匹配项。');
    } finally {
      if (this.requests === requests) {
        this.requests = [];
      }
    }
  }
}

export class LessonPreview {
  tags: ArticleTags;
  story?: Story;
  onlineReason: string;

  constructor(story?: Story, reason: string = '') {
    this.onlineReason = reason;
    this.tags = story ? ArticleTags.fromStory(story) : new ArticleTags();
    if (!reason) {
      this.story = story;
    }
  }
}

export async function previewLesson(net: Network, hit: Hit): Promise<LessonPreview> {
  if (!hit.remoteId || lessonId(hit.url) !== hit.remoteId) {
    throw new Error('无法确认 VOA 文章地址。');
  }
  const lesson = parseLesson(await net.get(hit.url));
  const blocks = lesson.blocks;
  // Some lessons credit a VOA News report followed by a Learning English adaptation.
  const written = /\bwrote (?:this|the) .{0,55}(?:VOA|Learning English)\b/i;
  const reported = /\breported (?:this|the) (?:story|report) for VOA News\b/i;
  const adapted = /\badapted (?:his|her|their|this|the) (?:report|story) for (?:VOA )?Learning English\b/i;
  const credit = blocks.find(block => written.test(block.text) ||
    (reported.test(block.text) && adapted.test(block.text)));
  const syndicated = blocks.some(block => /\b(?:Reuters|Associated Press|Agence France-Presse|AFP|AP)\b/.test(block.text));
  // This is a conservative import heuristic. A wire-service mention alone does not establish authorship.
  const reason = syndicated ? '含通讯社来源标记' : (!credit ? '未确认 VOA 原创署名' : '');
  const story = new Story(hit);
  story.published = hit.published || lesson.published;
  try {
    story.setBody(blocks);
  } catch {
    return new LessonPreview(undefined, reason || '未提取到完整正文');
  }
  if (!credit || syndicated) {
    return new LessonPreview(story, reason);
  }
  story.credit = 'VOA Learning English · learningenglish.voanews.com · ' + credit.text;
  story.terms = VOA + '/p/6861.html';
  story.license = 'VOA 原创教材 · 使用说明';
  story.audioUrl = lesson.audioUrl;
  return new LessonPreview(story);
}

export async function loadLesson(net: Network, hit: Hit): Promise<Story | undefined> {
  return (await previewLesson(net, hit)).story;
}
