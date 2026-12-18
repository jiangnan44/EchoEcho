import { audio } from '@kit.AudioKit';
import { media } from '@kit.MediaKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { Story } from '../article/Article';
import { Recording, removeRecording } from '../data/Recording';
import { PLAYBACK_RATES } from './ListeningOptions';

export type AudioEvent = 'speed' | 'ready' | 'playing' | 'paused' | 'ended' | 'unavailable';

export function timeLabel(milliseconds: number): string {
  const total = Math.floor(Math.max(0, milliseconds) / 1000);
  return Math.floor(total / 60).toString().padStart(2, '0') + ':' + (total % 60).toString().padStart(2, '0');
}

// Each instance is single-use. A release also invalidates a fetch or native player creation in flight.
export class OriginalPlayer {
  private story: Story;
  private directory: string;
  private notify: (event: AudioEvent) => void;
  private recording: Recording = new Recording();
  private player?: media.AVPlayer;
  private file?: fs.File;
  private disposed: boolean = false;
  private timer: number = -1;
  private seeking: boolean = false;
  private modes: media.PlaybackSpeed[] = [];
  duration: number = 0;
  speed: number = 1;

  constructor(story: Story, directory: string, notify: (event: AudioEvent) => void) {
    this.story = story;
    this.directory = directory;
    this.notify = notify;
  }

  async open(): Promise<void> {
    if (!canIUse('SystemCapability.Multimedia.Media.Core') || !canIUse('SystemCapability.Multimedia.Audio.Core')) {
      this.fail();
      return;
    }
    this.timer = setTimeout(() => this.fail(), 10000);
    try {
      const file = await this.recording.open(this.story, this.directory);
      if (!file) {
        this.fail();
        return;
      }
      if (this.disposed) {
        await fs.close(file);
        return;
      }
      this.file = file;
      let player: media.AVPlayer;
      if (canIUse('SystemCapability.Multimedia.Media.AVPlayer')) {
        player = await media.createAVPlayer();
      } else {
        this.fail();
        return;
      }
      if (this.disposed) {
        await player.release();
        return;
      }
      this.player = player;
      // The PlaybackSpeed enum belongs to the video player capability even for MP3.
      if (canIUse('SystemCapability.Multimedia.Media.VideoPlayer') && canIUse('SystemCapability.Multimedia.Media.Core')) {
        this.modes = [
          media.PlaybackSpeed.SPEED_FORWARD_0_50_X, media.PlaybackSpeed.SPEED_FORWARD_0_75_X,
          media.PlaybackSpeed.SPEED_FORWARD_1_00_X, media.PlaybackSpeed.SPEED_FORWARD_1_25_X,
          media.PlaybackSpeed.SPEED_FORWARD_1_50_X, media.PlaybackSpeed.SPEED_FORWARD_2_00_X,
          media.PlaybackSpeed.SPEED_FORWARD_3_00_X
        ];
      }
      player.on('error', () => this.fail(true));
      player.on('audioInterrupt', (event: audio.InterruptEvent) => {
        if (!this.disposed && player.state === 'playing' &&
          (event.hintType === audio.InterruptHint.INTERRUPT_HINT_PAUSE ||
          event.hintType === audio.InterruptHint.INTERRUPT_HINT_STOP)) {
          this.pause();
        }
      });
      player.on('stateChange', (state: media.AVPlayerState) => this.change(player, state));
      player.on('speedDone', (mode: number) => {
        const index = this.modes.indexOf(mode);
        if (!this.disposed && index >= 0) {
          this.speed = PLAYBACK_RATES[index];
          this.notify('speed');
        }
      });
      player.on('timeUpdate', (ms: number) => {
        if (!this.disposed && !this.seeking && player.state === 'playing' && ms >= 0) {
          const oldSecond = Math.floor(this.story.audioMs / 1000);
          this.story.audioMs = ms;
          if (Math.floor(ms / 1000) !== oldSecond) {
            this.notify('playing');
          }
        }
      });
      player.on('seekDone', (ms: number) => {
        if (!this.disposed) {
          this.seeking = false;
          this.story.audioMs = Math.max(0, ms);
          if (player.state === 'paused') {
            this.notify('paused');
          }
        }
      });
      player.fdSrc = { fd: file.fd, offset: 0 };
    } catch {
      this.fail();
    }
  }

  private async change(player: media.AVPlayer, state: media.AVPlayerState): Promise<void> {
    if (this.disposed) {
      return;
    }
    try {
      switch (state) {
        case 'initialized':
          player.audioRendererInfo = { usage: audio.StreamUsage.STREAM_USAGE_AUDIOBOOK, rendererFlags: 0 };
          await player.prepare();
          break;
        case 'prepared':
          this.duration = player.duration;
          if (this.duration <= 0) {
            this.fail(true);
            return;
          }
          if (this.story.audioMs > 0 && this.story.audioMs < this.duration) {
            this.seek(this.story.audioMs);
          } else {
            this.story.audioMs = 0;
          }
          this.notify('ready');
          break;
        case 'playing':
          clearTimeout(this.timer);
          this.notify('playing');
          break;
        case 'paused':
          clearTimeout(this.timer);
          this.notify('paused');
          break;
        case 'completed':
          this.seeking = false;
          this.story.audioMs = 0;
          this.notify('ended');
          break;
        case 'error':
          this.fail(true);
          break;
      }
    } catch {
      this.fail();
    }
  }

  setSpeed(rate: number): boolean {
    const index = PLAYBACK_RATES.indexOf(rate);
    const player = this.player;
    if (this.disposed || !player || index < 0 || index >= this.modes.length || this.duration <= 0) {
      return false;
    }
    try {
      player.setSpeed(this.modes[index]);
      return true;
    } catch {
      return false;
    }
  }

  seek(ms: number): void {
    const player = this.player;
    if (!player || this.disposed || this.duration <= 0) {
      return;
    }
    const target = Math.min(this.duration - 1, Math.max(0, Math.round(ms)));
    try {
      this.seeking = true;
      player.seek(target);
      this.story.audioMs = target;
    } catch {
      this.seeking = false;
    }
  }

  async pause(): Promise<void> {
    try {
      await this.player?.pause();
    } catch {
      await this.close();
      this.notify('paused');
    }
  }

  async resume(): Promise<void> {
    if (this.disposed) {
      this.notify('unavailable');
      return;
    }
    try {
      clearTimeout(this.timer);
      this.timer = setTimeout(() => this.fail(), 10000);
      await this.player?.play();
    } catch {
      this.fail();
    }
  }

  private async fail(invalid: boolean = false): Promise<void> {
    if (this.disposed) {
      return;
    }
    await this.close();
    if (invalid && this.story.savedAt) {
      await removeRecording(this.directory, this.story.key);
    }
    this.notify('unavailable');
  }

  async close(): Promise<void> {
    if (this.disposed) {
      return;
    }
    this.disposed = true;
    clearTimeout(this.timer);
    this.recording.cancel();
    try {
      await this.player?.release();
    } catch {
      // A decode error can have released the native resources already.
    }
    if (this.file) {
      try {
        await fs.close(this.file);
      } catch {
        // The descriptor belongs only to this instance.
      }
    }
  }
}
