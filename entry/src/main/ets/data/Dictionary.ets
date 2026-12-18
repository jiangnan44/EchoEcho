import { hilog } from '@kit.PerformanceAnalysisKit';
import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { Definition, LookupResult, WordToken, lookup } from '../article/Lookup';
import { DictionarySearch } from '../article/DictionarySearch';

const FILE = 'english-zh.bin';
const HEADER_SIZE = (1024 + 1) * 4;

async function readRange(fd: number, offset: number, length: number): Promise<ArrayBuffer> {
  const buffer = new ArrayBuffer(length);
  let count: number;
  try {
    count = await fs.read(fd, buffer, { offset });
  } catch {
    throw new Error('Cannot read bundled dictionary');
  }
  if (count !== length) {
    throw new Error('Incomplete dictionary data');
  }
  return buffer;
}

// Read only the requested buckets directly from the signed HAP. ResourceManager
// shares descriptors by path, so a second tap must not close an in-flight reader.
export class Dictionary {
  private static pending: Promise<void> = Promise.resolve();

  async prefixIndex(context: common.UIAbilityContext): Promise<DictionarySearch> {
    try {
      const data = await context.resourceManager.getRawFileContent('english-prefix.txt');
      return new DictionarySearch(util.TextDecoder.create('utf-8').decodeToString(data));
    } catch (error) {
      hilog.warn(0, 'EchoDictionary', 'Cannot load spelling index: %{private}s', (error as Error).message);
      throw error as Error;
    }
  }

  find(context: common.UIAbilityContext, token: WordToken): Promise<LookupResult> {
    const task = Dictionary.pending.then(() => this.query(context, token));
    Dictionary.pending = task.then(() => {}, () => {});
    return task;
  }

  private async query(context: common.UIAbilityContext, token: WordToken): Promise<LookupResult> {
    let opened = false;
    try {
      const file = await context.resourceManager.getRawFd(FILE);
      opened = true;
      const offsets = new Uint32Array(await readRange(file.fd, file.offset, HEADER_SIZE));
      if (offsets[0] !== HEADER_SIZE || offsets[1024] !== file.length) {
        throw new Error('Invalid dictionary index');
      }
      return await lookup(token, async (id: number): Promise<Definition[]> => {
        const start = offsets[id];
        const size = offsets[id + 1] - start;
        if (start < HEADER_SIZE || size <= 0 || start + size > file.length) {
          throw new Error('Invalid dictionary range');
        }
        const data = await readRange(file.fd, file.offset + start, size);
        const json = util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(data));
        return JSON.parse(json) as Definition[];
      });
    } catch (error) {
      hilog.error(0, 'EchoDictionary', 'Offline lookup failed: %{private}s', (error as Error).message);
      throw error as Error;
    } finally {
      if (opened) {
        try {
          await context.resourceManager.closeRawFd(FILE);
        } catch {
          hilog.warn(0, 'EchoDictionary', 'Cannot release dictionary descriptor');
        }
      }
    }
  }
}
