import { Hit, Source } from '../article/Article';

const WIKI_WORDS: string[][] = [
  ['ocean', 'music', 'sleep'], ['science', 'space', 'energy'], ['climate', 'food', 'history'],
  ['travel', 'art', 'culture'], ['AI', 'robots', 'nature'], ['sport', 'health', 'cities']
];
const VOA_WORDS: string[][] = [
  ['科学', 'AI', '商业'], ['grammar', 'sew', 'words'], ['health', 'travel', 'music'],
  ['space', 'climate', 'food'], ['nature', 'jobs', 'culture']
];
const UK_WORDS: string[][] = [
  ['AI', 'business', 'science'], ['climate', 'health', 'trade'], ['schools', 'rail', 'energy'],
  ['food', 'travel', 'water'], ['jobs', 'space', 'sport']
];
const NIST_WORDS: string[][] = [
  ['AI', 'privacy', 'security'], ['science', 'data', 'chips'], ['quantum', 'time', 'light'],
  ['research', 'risk', 'tech']
];
const FED_WORDS: string[][] = [
  ['bank', 'policy', 'rate'], ['credit', 'capital', 'rule'], ['finance', 'risk', 'loan'],
  ['market', 'survey', 'Board']
];

export function suggestions(source: Source, index: number): string[] {
  const groups = source === Source.VOA ? VOA_WORDS : source === Source.UK ? UK_WORDS :
    source === Source.NIST ? NIST_WORDS : source === Source.Fed ? FED_WORDS : WIKI_WORDS;
  return groups[index % groups.length];
}

// Preserve publisher order even when the two concurrent detail requests finish out of order.
// Only validated stories become rows. Loading more never reintroduces rejected or duplicate IDs.
export class LessonCandidates {
  private seen = new Set<string>();
  private remaining: Hit[] = [];
  private batch: Hit[] = [];
  private ready = new Map<string, boolean>();
  private failed: Hit[] = [];

  append(hits: Hit[]): boolean {
    const before = this.seen.size;
    for (const hit of hits) {
      if (!this.seen.has(hit.key())) {
        this.remaining.push(hit);
        this.seen.add(hit.key());
      }
    }
    return this.seen.size > before;
  }

  begin(): void {
    if (!this.batch.length) {
      this.batch = this.remaining.splice(0, 6);
    }
  }

  pending(): Hit[] {
    return this.batch.filter(hit => !this.ready.has(hit.key()));
  }

  hasMore(): boolean {
    return this.remaining.length > 0;
  }

  retry(): void {
    this.remaining = this.failed.concat(this.remaining);
    this.failed = [];
    this.begin();
  }

  hasFailures(): boolean {
    return this.failed.length > 0;
  }

  finish(key: string, allowed?: boolean): Hit[] {
    const match = this.batch.find(hit => hit.key() === key);
    if (!match || this.ready.has(key)) {
      return [];
    }
    if (allowed === undefined) {
      this.failed.push(match);
    }
    this.ready.set(key, allowed === true);
    const accepted: Hit[] = [];
    while (this.batch.length && this.ready.has(this.batch[0].key())) {
      const hit = this.batch.shift()!;
      if (this.ready.get(hit.key())) {
        accepted.push(hit);
      }
      this.ready.delete(hit.key());
    }
    return accepted;
  }
}
