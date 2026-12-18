export enum Source {
  Simple = '简明英文',
  VOA = 'VOA',
  English = '英文百科',
  UK = 'GOV.UK',
  NIST = 'NIST',
  Fed = '美联储'
}

export class Hit {
  source: Source;
  remoteId: string;
  title: string;
  summary: string;
  section: string = '';
  author: string = '';
  published: string = '';
  url: string;
  words: number;

  constructor(source: Source, remoteId: string, title: string, summary: string, url: string = '', words: number = 0) {
    this.source = source;
    this.remoteId = remoteId;
    this.title = title;
    this.summary = summary;
    this.url = url;
    this.words = words;
  }

  key(): string {
    return this.source + ':' + this.remoteId;
  }
}

export class SearchResult {
  items: Hit[];
  next: string;
  warning: string;

  constructor(items: Hit[], next: string = '', warning: string = '') {
    this.items = items;
    this.next = next;
    this.warning = warning;
  }
}

export class Block {
  text: string;
  heading: boolean;

  constructor(text: string, heading: boolean = false) {
    this.text = text;
    this.heading = heading;
  }
}

export class Story {
  key: string = '';
  title: string = '';
  source: string = '';
  url: string = '';
  published: string = '';
  credit: string = '';
  license: string = '';
  terms: string = '';
  revision: string = '';
  blocks: Block[] = [];
  words: number = 0;
  savedAt: number = 0;
  readAt: number = 0;
  listenAt: number = 0;
  // undefined = a pre-audio favorite; an empty string means no matching recording.
  audioUrl?: string;
  audioMs: number = 0;

  constructor(hit?: Hit) {
    if (hit) {
      this.key = hit.key();
      this.title = hit.title;
      this.source = hit.source;
      this.url = hit.url;
      this.published = hit.published;
    }
  }

  setBody(blocks: Block[]): void {
    const text = blocks.filter(b => !b.heading).map(b => b.text).join(' ').trim();
    if (text.length < 50 || !/[a-zA-Z]/.test(text)) {
      throw new Error('未找到可阅读的英文正文，请换一篇文章。');
    }
    if (text.length > 200000 || blocks.length > 5000) {
      throw new Error('文章过长，暂时无法完整保存。');
    }
    this.blocks = blocks;
    this.words = text.split(/\s+/).length;
  }
}

export class Book {
  key: string;
  source: string;
  title: string;
  words: number;
  readAt: number;
  size: number;
  author: string = '';
  published: string = '';
  difficulty: string = '';

  constructor(key: string, source: string, title: string, words: number, readAt: number, size: number) {
    this.key = key;
    this.source = source;
    this.title = title;
    this.words = words;
    this.readAt = readAt;
    this.size = size;
  }
}

export function errorMessage(error: Error, fallback: string): string {
  return error.message && /[\u4e00-\u9fff]/.test(error.message) ? error.message : fallback;
}
