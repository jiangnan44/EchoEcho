import { common } from '@kit.AbilityKit';
import { Phase } from './PlaybackPhase';
import { BackgroundAudio } from './BackgroundAudio';
import { ListeningDefaults, Repetitions } from './ListeningOptions';
import { AudioEvent, OriginalPlayer } from './OriginalPlayer';
import { canUseRecording } from '../data/Recording';
import { textToSpeech } from '@kit.CoreSpeechKit';
import { errorMessage, Story } from '../article/Article';
import { Sentence, sentences } from '../article/Text';
import { CORI_ID } from './CoriAudio';
import { CoriReader, WordClip } from './CoriReader';
import { Pronunciation } from './Pronunciation';
import { LocalWordVoice } from './WordVoice';
import { voiceId } from './VoiceCatalog';
import { createSpeaker, englishVoice, installVoice } from './Voices';

export class Playback {
  readonly queue: Sentence[];
  readonly words: Pronunciation;
  readonly repeat: Repetitions = new Repetitions();
  private sequence: number = 0;
  private story: Story;
  private cacheDir: string;
  private preferredVoice: string;
  private defaults: ListeningDefaults;
  private requestedSpeed?: number;
  private background: BackgroundAudio;
  private released?: Promise<void>;
  private synced: Promise<void> = Promise.resolve();
  private original?: OriginalPlayer;
  private useOriginal: boolean = false;
  private fallback: boolean = false;

  get foregroundOnly(): boolean {
    return this.background.foregroundOnly;
  }

  get isOriginal(): boolean {
    return this.useOriginal;
  }

  get usesCori(): boolean {
    return !this.useOriginal && !this.systemOverride && this.preferredVoice === CORI_ID;
  }

  retryWithSystem(): void {
    if (this.phase === Phase.Error && this.usesCori) {
      this.systemOverride = true;
      this.start();
    }
  }

  get speed(): number {
    return this.original?.speed ?? 1;
  }

  setSpeed(rate: number): boolean {
    if (!this.original?.setSpeed(rate)) {
      return false;
    }
    this.requestedSpeed = rate;
    return true;
  }

  get durationMs(): number {
    return this.original?.duration ?? 0;
  }

  get usedFallback(): boolean {
    return this.fallback;
  }

  private notify: (phase: Phase, index: number, message: string) => void;
  private phase: Phase = Phase.Closed;
  private index: number;
  private generation: number = 0;
  private request: string = '';
  private cori?: CoriReader;
  private app: common.ApplicationContext;
  private systemOverride: boolean = false;
  private engine?: textToSpeech.TextToSpeechEngine;
  private timeout: number = -1;

  constructor(story: Story, context: common.UIAbilityContext, preferredVoice: string,
    defaults: ListeningDefaults, notify: (phase: Phase, index: number, message: string) => void, unavailable: () => void) {
    this.story = story;
    this.preferredVoice = preferredVoice;
    this.defaults = defaults;
    this.cacheDir = context.cacheDir;
    this.app = context.getApplicationContext();
    const clip = new WordClip();
    this.words = new Pronunciation(() => new LocalWordVoice(this.app, this.preferredVoice, clip),
      () => this.pauseTrack(), () => {
        if (this.phase === Phase.Paused) {
          this.start();
        }
      });
    this.background = new BackgroundAudio(context, story, {
      play: () => this.start(),
      pause: () => this.pause(),
      stop: () => { this.close(); },
      seek: (time: number) => this.seek(time),
      unavailable: unavailable
    });
    this.notify = notify;
    this.queue = sentences(story.blocks);
    this.index = story.listenAt < this.queue.length ? story.listenAt : 0;
  }

  private set(phase: Phase, message: string = ''): void {
    this.phase = phase;
    this.story.listenAt = this.index;
    // Preparing the file or voice does not require holding an idle audio task.
    if (phase !== Phase.Preparing) {
      const mode = phase === Phase.Playing ? 'playing' : phase === Phase.Paused ? 'paused' : 'closed';
      this.synced = this.background.update(mode, this.durationMs, this.released, this.speed);
      this.released = undefined;
    }
    this.notify(phase, this.index, message);
  }

  // The AVPlayer is prepared or the speech engine has its listener. Wait for the task
  // before producing any sound, including a resume requested by the system media panel.
  private async beginAudio(): Promise<void> {
    const epoch = this.generation;
    this.synced = this.background.update('preparing', this.durationMs, this.released, this.speed);
    this.released = undefined;
    await this.synced;
    if (epoch !== this.generation || this.phase !== Phase.Preparing) {
      return;
    }
    if (this.original) {
      await this.original.resume();
    } else if (this.cori) {
      await this.cori.play();
    } else if (this.engine) {
      this.speak();
    }
  }

  private release(): void {
    // Invalidate callbacks before stop(), including a pending engine or voice download.
    this.generation++;
    this.request = '';
    clearTimeout(this.timeout);
    if (this.original) {
      this.released = this.original.close();
    }
    this.original = undefined;
    this.requestedSpeed = undefined;
    if (this.cori) {
      this.released = this.cori.close();
      this.cori = undefined;
    }
    const engine = this.engine;
    this.engine = undefined;
    if (engine) {
      try {
        engine.stop();
      } finally {
        engine.shutdown();
      }
    }
  }

  private fail(message: string): void {
    this.release();
    this.set(Phase.Error, message);
  }

  private listener(epoch: number): textToSpeech.SpeakListener {
    return {
      onStart: (id: string) => {
        if (epoch === this.generation && id === this.request) {
          clearTimeout(this.timeout);
          this.set(Phase.Playing);
        }
      },
      onComplete: (id: string, response: textToSpeech.CompleteResponse) => {
        if (epoch !== this.generation || id !== this.request || response.type !== 1) {
          return;
        }
        this.request = '';
        clearTimeout(this.timeout);
        if (++this.index === this.queue.length) {
          this.index = 0;
          this.finishPass();
        } else {
          this.speak();
        }
      },
      onStop: (id: string) => {
        if (epoch === this.generation && id === this.request) {
          this.pause();
        }
      },
      onError: (id: string, code: number) => {
        if (epoch === this.generation && id === this.request) {
          this.fail('朗读中断，请重试。(' + code + ')');
        }
      }
    };
  }

  private sentenceText(index: number): string {
    const sentence = this.queue[index];
    return this.story.blocks[sentence.block].text.substring(sentence.start, sentence.end);
  }

  private speak(): void {
    const text = this.sentenceText(this.index);
    const id = 'S' + this.generation + 'R' + (++this.sequence);
    this.request = id;
    this.timeout = setTimeout(() => {
      if (this.request === id) {
        this.fail('语音启动超时，请重试。');
      }
    }, 10000);
    try {
      this.engine?.speak(text, { requestId: id, extraParams: { 'isBackStage': true } });
    } catch {
      this.fail('这句话暂时无法播放，请重试或跳过。');
    }
  }

  private trackEvent(epoch: number, event: AudioEvent): void {
    if (epoch !== this.generation) {
      return;
    }
    if (event === 'speed') {
      // Only remember a user change confirmed by this player. A startup callback may arrive late.
      if (this.speed === this.requestedSpeed) {
        this.defaults.speed = this.speed;
        this.requestedSpeed = undefined;
      }
      if (this.phase === Phase.Playing || this.phase === Phase.Paused) {
        this.set(this.phase);
      }
    } else if (event === 'ready') {
      // AVPlayer accepts setSpeed once prepared. Keep 1x if this recording cannot change speed.
      if (this.defaults.speed !== 1) {
        this.original?.setSpeed(this.defaults.speed);
      }
      this.beginAudio();
    } else if (event === 'unavailable') {
      this.release();
      this.useOriginal = false;
      this.fallback = true;
      this.startSpeech(false);
    } else if (event === 'ended') {
      this.finishPass();
    } else {
      this.set(event === 'playing' ? Phase.Playing : Phase.Paused);
    }
  }

  private finishPass(): void {
    if (!this.repeat.advance()) {
      this.release();
      this.set(Phase.Ended);
      return;
    }
    // Reuse the prepared recording or speech engine. No fetch or voice lookup between passes.
    this.set(Phase.Preparing);
    if (this.cori) {
      this.cori.prepare(0);
    } else {
      this.beginAudio();
    }
  }

  seek(ms: number): void {
    this.words.stop();
    this.original?.seek(ms);
  }

  start(download: boolean = false): void {
    this.words.stop(false);
    if (this.phase === Phase.Playing || this.phase === Phase.Preparing || this.phase === Phase.Downloading) {
      return;
    }
    if (this.phase === Phase.Closed || this.phase === Phase.Ended) {
      this.repeat.reset(this.defaults.repeat);
      this.useOriginal = canUseRecording(this.story);
      this.fallback = false;
      this.systemOverride = false;
    }
    if (this.useOriginal) {
      if (this.original) {
        this.set(Phase.Preparing);
        this.beginAudio();
      } else {
        const epoch = ++this.generation;
        this.original = new OriginalPlayer(this.story, this.cacheDir, (event: AudioEvent) => this.trackEvent(epoch, event));
        this.set(Phase.Preparing);
        this.original.open();
      }
      return;
    }
    this.startSpeech(download);
  }

  private async startSpeech(download: boolean): Promise<void> {
    if (!this.queue.length) {
      this.fail('没有可朗读的正文');
      return;
    }
    const epoch = ++this.generation;
    this.set(Phase.Preparing);
    try {
      if (this.usesCori) {
        const reader = new CoriReader(this.queue.length, (i: number) => this.sentenceText(i), {
          ready: () => this.beginAudio(),
          playing: (i: number) => {
            this.index = i;
            this.set(Phase.Playing);
          },
          finished: () => {
            this.index = 0;
            this.finishPass();
          },
          interrupted: () => this.pause(),
          failed: () => this.fail('Cori 未能完整朗读，请重试或改用系统语音。')
        });
        this.cori = reader;
        await reader.open(this.app, this.index);
        return;
      }
      let voice = await englishVoice(this.preferredVoice);
      if (epoch !== this.generation) {
        return;
      }
      if (voice.status === 'GA' && download) {
        this.set(Phase.Downloading);
        const catalog = await installVoice(voice);
        if (epoch !== this.generation) {
          return;
        }
        voice = catalog.requireInstalled(voiceId(voice));
      }
      if (voice.status === 'GA') {
        this.set(Phase.NeedsVoice);
        return;
      }
      const engine = await createSpeaker(voice);
      if (epoch !== this.generation) {
        engine.shutdown();
        return;
      }
      this.engine = engine;
      engine.setListener(this.listener(epoch));
      await this.beginAudio();
    } catch (error) {
      if (epoch === this.generation) {
        this.fail(this.usesCori ? '无法启动 Cori，请重试或改用系统语音。' :
          errorMessage(error as Error, '无法启动朗读，请检查英文语音包。'));
      }
    }
  }

  pause(): void {
    this.words.stop(false);
    this.pauseTrack(true);
  }

  private pauseTrack(cancelDownload: boolean = false): Promise<void> | undefined {
    if (this.useOriginal && this.original && this.phase === Phase.Playing) {
      return this.original.pause();
    }
    if (this.phase === Phase.Playing || this.phase === Phase.Preparing ||
      (cancelDownload && this.phase === Phase.Downloading)) {
      this.release();
      this.set(Phase.Paused);
      return this.synced;
    }
    return undefined;
  }

  move(step: number): void {
    const next = this.index + step;
    if (this.useOriginal || next < 0 || next >= this.queue.length) {
      return;
    }
    this.words.stop();
    const resume = this.phase === Phase.Playing || this.phase === Phase.Preparing;
    this.release();
    this.index = next;
    this.set(Phase.Paused);
    if (resume) {
      this.start();
    }
  }

  close(): Promise<void> {
    const quiet = this.words.stop(false);
    this.release();
    this.useOriginal = false;
    this.repeat.reset(this.defaults.repeat);
    this.set(Phase.Closed);
    return Promise.all([this.synced, quiet]).then(() => {});
  }
}
