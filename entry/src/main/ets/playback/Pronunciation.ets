export type WordOutcome = 'finished' | 'failed' | 'interrupted';

export interface WordVoice {
  play: (word: string, finish: (result: WordOutcome) => void) => Promise<void>;
  close: () => Promise<void>;
}

// A reader and its dictionary page share one foreground-only pronunciation.
// Replacing a word transfers the original resume request to the latest word.
export class Pronunciation {
  private voice?: WordVoice;
  private completed?: (failed: boolean) => void;
  private revision: number = 0;
  private pending: Promise<void> = Promise.resolve();
  private held: boolean = false;
  private timer: number = -1;
  private create: () => WordVoice;
  private hold: () => Promise<void> | undefined;
  private resume: () => void;

  constructor(create: () => WordVoice, hold: () => Promise<void> | undefined, resume: () => void) {
    this.create = create;
    this.hold = hold;
    this.resume = resume;
  }

  private release(failed: boolean): void {
    clearTimeout(this.timer);
    if (this.voice) {
      this.pending = this.voice.close();
      this.voice = undefined;
    }
    const done = this.completed;
    this.completed = undefined;
    done?.(failed);
  }

  async play(word: string, done: (failed: boolean) => void): Promise<void> {
    const id = ++this.revision;
    this.release(false);
    this.completed = done;
    const finish = (outcome: WordOutcome): void => {
      if (id === this.revision) {
        this.stop(outcome !== 'interrupted', outcome === 'failed');
      }
    };
    try {
      if (!this.held) {
        const paused = this.hold();
        if (paused) {
          this.held = true;
          this.pending = paused;
        }
      }
      await this.pending;
      if (id !== this.revision) {
        return;
      }
      this.voice = this.create();
      this.timer = setTimeout(() => finish('failed'), 15000);
      await this.voice.play(word, finish);
    } catch {
      finish('failed');
    }
  }

  async stop(allowResume: boolean = true, failed: boolean = false): Promise<void> {
    const id = ++this.revision;
    this.release(failed);
    if (!allowResume) {
      this.held = false;
    }
    await this.pending;
    if (id === this.revision && this.held) {
      this.held = false;
      this.resume();
    }
  }
}
