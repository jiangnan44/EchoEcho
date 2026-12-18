import { Hit } from '../article/Article';
import { Network } from './Network';
import { LessonPreview } from './VoA';

type FetchPreview = (net: Network, hit: Hit) => Promise<LessonPreview>;
type ReportPreview = (key: string, result?: LessonPreview) => void;

class Lookup {
  net: Network = new Network();
  result: Promise<LessonPreview>;

  constructor(hit: Hit, fetch: FetchPreview) {
    this.result = fetch(this.net, hit);
  }
}

// A search page owns this queue. Check a small batch for VOA, or just the visible rows for other sources.
export class LessonPreviews {
  private active = new Map<string, Lookup>();
  private selected?: Lookup;
  private waiting: Hit[] = [];
  private recent = new Map<string, LessonPreview>();
  private fetch: FetchPreview;
  private report: ReportPreview;

  constructor(fetch: FetchPreview, report: ReportPreview) {
    this.fetch = fetch;
    this.report = report;
  }

  show(hits: Hit[]): void {
    const keys = new Set(hits.map(hit => hit.key()));
    this.active.forEach((lookup: Lookup, key: string) => {
      if (!keys.has(key)) {
        this.active.delete(key);
        lookup.net.cancel();
      }
    });
    this.waiting = hits.filter(hit => !this.active.has(hit.key()));
    this.pump();
  }

  private pump(): void {
    while (this.active.size < 2 && this.waiting.length > 0) {
      const hit = this.waiting.shift()!;
      const lookup = new Lookup(hit, this.fetch);
      this.active.set(hit.key(), lookup);
      this.finish(hit.key(), lookup);
    }
  }

  private async finish(key: string, lookup: Lookup): Promise<void> {
    let result: LessonPreview | undefined = undefined;
    try {
      result = await lookup.result;
    } catch {
      // A failed label must never prevent opening the article normally.
    }
    if (this.active.get(key) !== lookup) {
      return;
    }
    this.active.delete(key);
    if (result?.story && !result.story.savedAt) {
      if (this.recent.size >= 6) {
        this.recent.delete(this.recent.keys().next().value);
      }
      this.recent.set(key, result);
    }
    this.report(key, result);
    this.pump();
  }

  // Prioritize the tapped result. Transfer a running request or consume a ready
  // preview once, since the reader mutates progress and favorite state.
  async take(hit: Hit): Promise<LessonPreview> {
    const key = hit.key();
    const cached = this.recent.get(key);
    this.recent.delete(key);
    const lookup = this.active.get(key);
    this.active.delete(key);
    this.show([]);
    if (cached) {
      return cached;
    }
    const selected = lookup ?? new Lookup(hit, this.fetch);
    this.selected = selected;
    try {
      return await selected.result;
    } finally {
      if (this.selected === selected) {
        this.selected = undefined;
      }
    }
  }

  clear(): void {
    this.selected?.net.cancel();
    this.selected = undefined;
    this.show([]);
    this.recent.clear();
  }
}
