import { common, wantAgent } from '@kit.AbilityKit';
import { avSession } from '@kit.AVSessionKit';
import { backgroundTaskManager } from '@kit.BackgroundTasksKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { Story } from '../article/Article';

type Mode = 'preparing' | 'playing' | 'paused' | 'closed';

export interface AudioControls {
  play: () => void;
  pause: () => void;
  stop: () => void;
  seek: (ms: number) => void;
  unavailable: () => void;
}

// A UIAbility may own only one audio session. Serialize changes even across a rapid article switch.
export class BackgroundAudio {
  private static pending: Promise<void> = Promise.resolve();
  private context: common.UIAbilityContext;
  private story: Story;
  private controls: AudioControls;
  private session?: avSession.AVSession;
  private taskId?: number;
  private mode: Mode = 'closed';
  private revision: number = 0;
  private duration: number = 0;
  private lastPosition: number = 0;
  private rate: number = 1;
  private lastUpdate: number = 0;
  private watching: boolean = false;
  private failed: boolean = false;

  get foregroundOnly(): boolean {
    return this.failed;
  }

  constructor(context: common.UIAbilityContext, story: Story, controls: AudioControls) {
    this.context = context;
    this.story = story;
    this.controls = controls;
  }

  private cancelled = (info: backgroundTaskManager.ContinuousTaskCancelInfo): void => {
    if (info.id === this.taskId) {
      this.taskId = undefined;
      this.controls.pause();
    }
  };

  private suspended = (info: backgroundTaskManager.ContinuousTaskSuspendInfo): void => {
    if (info.continuousTaskId === this.taskId && info.suspendState) {
      this.controls.pause();
    }
  };

  private async activate(): Promise<void> {
    try {
      const info = this.context.abilityInfo;
      const launch = await wantAgent.getWantAgent({
        wants: [{ bundleName: info.bundleName, abilityName: info.name }],
        operationType: wantAgent.OperationType.START_ABILITY,
        requestCode: 1,
        wantAgentFlags: [wantAgent.WantAgentFlags.UPDATE_PRESENT_FLAG]
      });
      if (!this.session) {
        const session = await avSession.createAVSession(this.context, 'EchoEcho', 'audio');
        this.session = session;
        session.on('play', () => {
          if (this.session === session && this.mode === 'paused') {
            this.controls.play();
          }
        });
        session.on('pause', () => {
          if (this.session === session && this.mode !== 'closed') {
            this.controls.pause();
          }
        });
        session.on('stop', () => {
          if (this.session === session && this.mode !== 'closed') {
            this.controls.stop();
          }
        });
        await session.setLaunchAbility(launch);
        await session.activate();
      }
      if (!this.watching) {
        this.watching = true;
        backgroundTaskManager.on('continuousTaskCancel', this.cancelled);
        backgroundTaskManager.on('continuousTaskSuspend', this.suspended);
      }
      // The reader has one audio task for this ability. Use the single-task API on both API 24 and 26.
      const task = await backgroundTaskManager.startBackgroundRunning(this.context, ['audioPlayback'], launch);
      this.taskId = task.continuousTaskId ?? -1;
      hilog.info(0, 'EchoAudio', 'Audio task started %{public}d', this.taskId);
    } catch (err) {
      throw new Error('activate: ' + (err as Error).message);
    }
  }

  private async stopTask(): Promise<void> {
    const id = this.taskId;
    this.taskId = undefined;
    if (id !== undefined) {
      try {
        await backgroundTaskManager.stopBackgroundRunning(this.context);
        hilog.info(0, 'EchoAudio', 'Audio task stopped %{public}d', id);
      } catch (err) {
        // The system may have already cancelled an interrupted audio task.
        hilog.warn(0, 'EchoAudio', 'Stop task %{public}d', (err as BusinessError).code);
      }
    }
  }

  private async destroy(): Promise<void> {
    const old = this.session;
    this.session = undefined;
    await this.stopTask();
    if (this.watching) {
      this.watching = false;
      try {
        backgroundTaskManager.off('continuousTaskCancel', this.cancelled);
        backgroundTaskManager.off('continuousTaskSuspend', this.suspended);
      } catch {
        // The ability may already be tearing down.
      }
    }
    try {
      await old?.destroy();
    } catch {
      // Already released by the system.
    }
    this.duration = 0;
  }

  private async apply(revision: number, mode: Mode, duration: number, rate: number): Promise<void> {
    try {
      if (mode === 'closed') {
        await this.destroy();
        return;
      }
      if (mode === 'paused') {
        await this.stopTask();
      } else if (this.taskId === undefined) {
        await this.activate();
      }
      const session = this.session;
      if (!session || revision !== this.revision) {
        return;
      }
      if (mode === 'preparing' || this.duration !== duration || !this.duration) {
        const metadata: avSession.AVMetadata = {
          assetId: this.story.key, title: this.story.title, artist: this.story.source
        };
        if (duration > 0) {
          metadata.duration = duration;
          if (!this.duration) {
            session.on('seek', (time: number) => {
              if (this.session === session && this.duration > 0 && this.mode !== 'closed') {
                this.controls.seek(time);
              }
            });
          }
        } else if (this.duration > 0) {
          session.off('seek');
        }
        await session.setAVMetadata(metadata);
        this.duration = duration;
      }
      const state: avSession.AVPlaybackState = {
        state: mode === 'playing' ? avSession.PlaybackState.PLAYBACK_STATE_PLAY :
          mode === 'paused' ? avSession.PlaybackState.PLAYBACK_STATE_PAUSE :
            avSession.PlaybackState.PLAYBACK_STATE_PREPARE
      };
      if (duration > 0) {
        state.position = { elapsedTime: this.story.audioMs, updateTime: Date.now() };
        state.speed = rate;
      }
      await session.setAVPlaybackState(state);
    } catch (err) {
      hilog.warn(0, 'EchoAudio', 'Cannot update audio session %{public}s', (err as Error).message);
      await this.destroy();
      if (revision === this.revision && mode !== 'closed') {
        this.failed = true;
        this.controls.unavailable();
      }
    }
  }

  update(mode: Mode, duration: number, stopped?: Promise<void>, rate: number = 1): Promise<void> {
    const position = duration > 0 ? this.story.audioMs : 0;
    const now = Date.now();
    if (this.mode === mode && this.duration === duration && this.rate === rate) {
      // The control center advances time from speed and updateTime. Publish seeks and correct drift.
      const elapsed = now - this.lastUpdate;
      const expected = this.lastPosition + (mode === 'playing' ? elapsed * rate : 0);
      if (duration === 0 || (elapsed < 15000 && Math.abs(position - expected) < 1000)) {
        return BackgroundAudio.pending;
      }
    }
    // A denied request has already notified the reader. Keep this pass foreground-only.
    if (this.failed && mode === 'playing') {
      return BackgroundAudio.pending;
    }
    if (mode !== this.mode) {
      this.failed = false;
    }
    this.mode = mode;
    this.rate = rate;
    this.lastPosition = position;
    this.lastUpdate = now;
    const revision = ++this.revision;
    BackgroundAudio.pending = BackgroundAudio.pending.then(async () => {
      await stopped;
      if (revision !== this.revision && mode !== 'closed') {
        return;
      }
      await this.apply(revision, mode, duration, rate);
    });
    return BackgroundAudio.pending;
  }
}
