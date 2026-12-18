import { MessageEvents, worker } from '@kit.ArkTS';
import { audio } from '@kit.AudioKit';
import { common } from '@kit.AbilityKit';
import { SpeechBuffer, SpeechJob, speechParts } from './CoriAudio';
import { coriFiles } from './CoriFiles';

export interface CoriEvents {
  ready: () => void;
  playing: (index: number) => void;
  finished: () => void;
  interrupted: () => void;
  failed: () => void;
}

// Retain at most the last single utterance for replay within one reader.
export class WordClip {
  word: string = '';
  audio?: ArrayBuffer;
}

export class CoriReader {
  private thread?: worker.ThreadWorker;
  private renderer?: audio.AudioRenderer;
  private root: string = '';
  private buffer = new SpeechBuffer();
  private parts: string[] = [];
  private index: number = 0;
  private loading: boolean = false;
  private closed: boolean = false;
  private waiting: boolean = true;
  private draining: boolean = false;
  private watchdog: number = -1;
  private count: number;
  private text: (i: number) => string;
  private events: CoriEvents;

  constructor(count: number, text: (i: number) => string, events: CoriEvents) {
    this.count = count;
    this.text = text;
    this.events = events;
  }

  async open(context: common.ApplicationContext, index: number, clip?: WordClip): Promise<void> {
    if (!canIUse('SystemCapability.Multimedia.Audio.Core') ||
      !canIUse('SystemCapability.Multimedia.Audio.Renderer')) {
      throw new Error('设备不支持本地音频播放');
    }
    const word = clip && this.count === 1 && index === 0 ? this.text(0) : '';
    const cached = word && clip?.word === word ? clip.audio : undefined;
    if (!cached) {
      this.root = await coriFiles(context);
    }
    if (this.closed) {
      return;
    }
    try {
      const renderer = await audio.createAudioRenderer({
        streamInfo: {
          samplingRate: audio.AudioSamplingRate.SAMPLE_RATE_22050,
          channels: audio.AudioChannel.CHANNEL_1,
          sampleFormat: audio.AudioSampleFormat.SAMPLE_FORMAT_S16LE,
          encodingType: audio.AudioEncodingType.ENCODING_TYPE_RAW
        },
        rendererInfo: { usage: audio.StreamUsage.STREAM_USAGE_AUDIOBOOK, rendererFlags: 0 }
      });
      if (this.closed) {
        await renderer.release();
        return;
      }
      this.renderer = renderer;
      renderer.on('audioInterrupt', (event: audio.InterruptEvent) => {
        if (!this.closed && (event.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE ||
          event.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP)) {
          this.events.interrupted();
        }
      });
      renderer.on('writeData', (data: ArrayBuffer) => this.write(data));
      if (cached) {
        this.receive(cached);
        return;
      }
      const thread = new worker.ThreadWorker('entry/ets/workers/CoriWorker.ets');
      this.thread = thread;
      thread.onexit = () => this.fail();
      thread.onerror = () => this.fail();
      thread.onmessageerror = () => this.fail();
      thread.onmessage = (event: MessageEvents) => {
        const data = event.data as ArrayBuffer;
        if (!this.closed && clip && word && data.byteLength && speechParts(word).length === 1) {
          clip.word = word;
          clip.audio = data;
        }
        this.receive(data);
      };
      this.prepare(index);
    } catch {
      this.fail();
    }
  }

  prepare(index: number): void {
    this.index = index;
    this.buffer = new SpeechBuffer();
    this.parts = [];
    this.waiting = true;
    this.draining = false;
    this.fetch();
  }

  private fail(): void {
    if (!this.closed) {
      this.events.failed();
    }
  }

  // At most one native inference at a time and three bounded chunks of PCM in memory.
  private fetch(): void {
    if (this.closed || this.loading || this.index >= this.count || this.buffer.size >= 3) {
      return;
    }
    if (!this.parts.length) {
      this.parts = speechParts(this.text(this.index));
    }
    const text = this.parts.shift();
    if (!text || !this.thread) {
      this.fail();
      return;
    }
    this.loading = true;
    this.watchdog = setTimeout(() => this.fail(), 30000);
    try {
      const job: SpeechJob = { root: this.root, text: text };
      this.thread.postMessage(job);
    } catch {
      this.fail();
    }
  }

  private receive(data: ArrayBuffer): void {
    if (this.closed) {
      return;
    }
    clearTimeout(this.watchdog);
    this.loading = false;
    if (!data.byteLength) {
      this.fail();
      return;
    }
    this.buffer.enqueue(this.index, new Int16Array(data));
    if (!this.parts.length) {
      this.index++;
    }
    if (this.waiting) {
      this.waiting = false;
      this.events.ready();
    }
    this.fetch();
  }

  async play(): Promise<void> {
    try {
      await this.renderer?.start();
    } catch {
      this.fail();
    }
  }

  private write(data: ArrayBuffer): audio.AudioDataCallbackResult {
    if (this.closed || !this.buffer.size) {
      return audio.AudioDataCallbackResult.INVALID;
    }
    const previous = this.buffer.current;
    const count = this.buffer.size;
    this.buffer.read(new Int16Array(data));
    // Renderer operations and UI callbacks must run outside writeData.
    if (previous !== this.buffer.current || count !== this.buffer.size) {
      const index = this.buffer.current;
      setTimeout(() => {
        if (this.closed) {
          return;
        }
        if (previous !== index) {
          this.events.playing(index);
        }
        this.fetch();
        if (this.index === this.count && !this.buffer.size && !this.draining) {
          this.finish();
        }
      }, 0);
    }
    return audio.AudioDataCallbackResult.VALID;
  }

  private async finish(): Promise<void> {
    this.draining = true;
    try {
      await this.renderer?.drain();
      await this.renderer?.stop();
      if (!this.closed) {
        this.events.finished();
      }
    } catch {
      this.fail();
    }
  }

  async close(): Promise<void> {
    this.closed = true;
    clearTimeout(this.watchdog);
    try {
      this.thread?.terminate();
    } catch {
      // A failed worker can already have exited.
    }
    this.thread = undefined;
    const renderer = this.renderer;
    this.renderer = undefined;
    if (renderer) {
      try {
        await renderer.release();
      } catch {
        // The device can revoke an interrupted stream before release.
      }
    }
  }
}
