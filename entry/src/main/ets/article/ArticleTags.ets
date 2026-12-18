import { Source, Story } from './Article';
import { readingScore, scoreLabel } from './Readability';

export function isEncyclopedia(source: string): boolean {
  return source === Source.English || source === Source.Simple;
}

// Keep the original credit intact for the attribution section. These names are presentation only.
export function byline(source: string, credit: string): string {
  if (isEncyclopedia(source)) {
    return '维基百科贡献者';
  }
  const parts = credit.split(' · ');
  if (source === Source.UK) {
    return parts.length >= 3 ? parts[1] : '';
  }
  if (source === Source.NIST) {
    return parts[1] ?? '';
  }
  if (source === Source.Fed) {
    return 'Federal Reserve Board';
  }
  if (source === Source.VOA) {
    const line = parts[parts.length - 1];
    const name = /^(.{1,80}?) (?:wrote|reported) (?:this|the) /i.exec(line)?.[1] ?? '';
    const adapter = /for VOA News\.\s+(.{1,60}?) adapted /i.exec(line)?.[1] ?? '';
    return name && adapter ? name + ' / ' + adapter : name;
  }
  return '';
}

export class ArticleTags {
  author: string = '';
  published: string = '';
  words: number = 0;
  difficulty: string = '';

  static fromStory(story: Story): ArticleTags {
    const tags = new ArticleTags();
    tags.author = byline(story.source, story.credit);
    tags.words = story.words;
    tags.published = story.published;
    tags.difficulty = scoreLabel(readingScore(story.blocks));
    return tags;
  }
}
