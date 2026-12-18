import { fileIo as fs } from '@kit.CoreFileKit';
import { Hit, Source, Story } from '../article/Article';
import { isVoaMp3 } from './Markup';
import { Network } from './Network';
import { loadLesson } from './VoA';

export function canUseRecording(story: Story): boolean {
  return story.source === Source.VOA && (story.audioUrl === undefined || isVoaMp3(story.audioUrl));
}

function audioPath(dir: string, key: string): string {
  const id = /^VOA:(\d+)$/.exec(key);
  if (!id || !dir) {
    throw new Error('无效的原声缓存路径');
  }
  return dir + '/echo-voa-' + id[1] + '.mp3';
}

async function discard(path: string): Promise<void> {
  try {
    await fs.unlink(path);
  } catch {
    // The OS is allowed to evict entries in cacheDir.
  }
}

export async function removeRecording(dir: string, key: string): Promise<void> {
  if (dir && /^VOA:\d+$/.test(key)) {
    await discard(audioPath(dir, key));
  }
}

export function isMp3(data: ArrayBuffer): boolean {
  const bytes = new Uint8Array(data);
  return bytes.length > 1024 && ((bytes[0] === 0x49 && bytes[1] === 0x44 && bytes[2] === 0x33) ||
    (bytes[0] === 0xff && (bytes[1] & 0xe0) === 0xe0));
}

// A single listening attempt owns one request and one temporary file.
export class Recording {
  private net: Network = new Network();
  private cancelled: boolean = false;

  cancel(): void {
    this.cancelled = true;
    this.net.cancel();
  }

  async open(story: Story, dir: string): Promise<fs.File | undefined> {
    const path = audioPath(dir, story.key);
    if (story.audioUrl === undefined) {
      // Older favorites retain their original text. Only look up audio on an explicit listen.
      const hit = new Hit(Source.VOA, story.key.slice(4), story.title, '', story.url);
      const lesson = await loadLesson(this.net, hit);
      if (this.cancelled) {
        return undefined;
      }
      story.audioUrl = lesson?.audioUrl ?? '';
    }
    if (!story.audioUrl || !isVoaMp3(story.audioUrl)) {
      return undefined;
    }
    if (story.savedAt) {
      try {
        return await fs.open(path, fs.OpenMode.READ_ONLY);
      } catch {
        // Cache misses and OS eviction both require a fresh copy.
      }
    }
    if (this.cancelled) {
      return undefined;
    }
    const bytes = await this.net.audio(story.audioUrl);
    if (this.cancelled || !isMp3(bytes)) {
      return undefined;
    }
    const pending = path + '.' + Date.now() + '.part';
    let file: fs.File;
    try {
      file = await fs.open(pending, fs.OpenMode.READ_WRITE | fs.OpenMode.CREATE | fs.OpenMode.TRUNC);
    } catch {
      return undefined;
    }
    let keep = false;
    let complete = false;
    try {
      const written = await fs.write(file.fd, bytes);
      if (written !== bytes.byteLength || this.cancelled) {
        throw new Error('未能完整加载原声');
      }
      if (story.savedAt) {
        await fs.rename(pending, path);
        keep = true;
      }
      complete = true;
      return file;
    } catch {
      return undefined;
    } finally {
      // Unsaved previews are playable via the open descriptor, without a persistent copy.
      if (!complete) {
        try {
          await fs.close(file);
        } catch {
          // Discard the partial path even if close failed.
        }
      }
      if (!keep) {
        await discard(pending);
      }
    }
  }
}
