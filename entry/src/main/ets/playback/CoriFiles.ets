import { common } from '@kit.AbilityKit';
import { fileIo as fs } from '@kit.CoreFileKit';

// Byte counts correspond to the verified Cori archive in tools/prepare_cori.py.
const assets: Record<string, number> = {
  'en_GB-cori-medium.onnx': 19349803,
  'tokens.txt': 940,
  'espeak-ng-data/en_dict': 166944,
  'espeak-ng-data/intonations': 2040,
  'espeak-ng-data/phondata': 550424,
  'espeak-ng-data/phonindex': 39074,
  'espeak-ng-data/phontab': 55796,
  'espeak-ng-data/lang/gmw/en': 140
};

let installing: Promise<string> | undefined;

// Native eSpeak needs a filesystem path. Rebuild this disposable cache on first use
// and after OS cleanup. Publish the complete set together, even across rapid resumes.
async function unpack(context: common.ApplicationContext): Promise<string> {
  const root = context.cacheDir + '/cori-169ca8aff3ad';
  const pending = root + '.part';
  const names = Object.keys(assets);
  if (names.every((name: string) => {
    try {
      return fs.statSync(root + '/' + name).size === assets[name];
    } catch {
      return false;
    }
  })) {
    return root;
  }
  try {
    if (fs.accessSync(pending)) {
      await fs.rmdir(pending);
    }
    await fs.mkdir(pending + '/espeak-ng-data/lang/gmw', true);
    for (const name of names) {
      const data = await context.resourceManager.getRawFileContent('cori/' + name);
      if (data.byteLength !== assets[name]) {
        throw new Error('离线语音资源不完整');
      }
      const file = await fs.open(pending + '/' + name, fs.OpenMode.CREATE | fs.OpenMode.WRITE_ONLY);
      try {
        if (await fs.write(file.fd, data.buffer as ArrayBuffer) !== data.byteLength) {
          throw new Error('离线语音写入不完整');
        }
      } finally {
        await fs.close(file);
      }
    }
    if (fs.accessSync(root)) {
      await fs.rmdir(root);
    }
    await fs.rename(pending, root);
  } catch (error) {
    try {
      if (fs.accessSync(pending)) {
        await fs.rmdir(pending);
      }
    } catch {
      // Retry removing the incomplete directory on the next request.
    }
    throw error as Error;
  }
  return root;
}

export function coriFiles(context: common.ApplicationContext): Promise<string> {
  if (!installing) {
    installing = unpack(context).finally(() => {
      installing = undefined;
    });
  }
  return installing;
}
