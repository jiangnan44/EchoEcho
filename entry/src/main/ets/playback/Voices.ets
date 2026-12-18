import { textToSpeech } from '@kit.CoreSpeechKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { VoiceCatalog } from './VoiceCatalog';

export async function listVoices(): Promise<VoiceCatalog> {
  if (!canIUse('SystemCapability.AI.TextToSpeech')) {
    throw new Error('本设备不支持系统朗读');
  }
  return new VoiceCatalog(await textToSpeech.listVoices({ online: 1, requestId: 'V' + Date.now() }));
}

export async function englishVoice(preferred: string): Promise<textToSpeech.VoiceInfo> {
  const voice = (await listVoices()).selected(preferred);
  if (!voice) {
    throw new Error('系统暂无可用的英文音色');
  }
  return voice;
}

export async function installVoice(voice: textToSpeech.VoiceInfo): Promise<VoiceCatalog> {
  await downloadVoice(voice);
  return listVoices();
}

function downloadVoice(voice: textToSpeech.VoiceInfo): Promise<void> {
  return new Promise<void>((resolve, reject) => {
    textToSpeech.downloadVoice({
      requestId: 'D' + Date.now(), language: voice.language, person: voice.person, style: voice.style
    }, (error: BusinessError, download: textToSpeech.DownloadResponse) => {
      if (error) {
        if (error.code === 1002300010) {
          resolve();
        } else {
          reject(new Error('语音包下载失败 (' + error.code + ')'));
        }
        return;
      }
      const release = (): void => {
        download.off('complete');
        download.off('cancel');
        download.off('error');
      };
      download.on('complete', () => {
        resolve();
        release();
      });
      download.on('cancel', () => {
        reject(new Error('已取消下载'));
        release();
      });
      download.on('error', (failure: BusinessError) => {
        reject(new Error('语音包下载失败 (' + failure.code + ')'));
        release();
      });
    });
  });
}

export async function createSpeaker(voice: textToSpeech.VoiceInfo): Promise<textToSpeech.TextToSpeechEngine> {
  try {
    return await textToSpeech.createEngine({
      language: voice.language, person: voice.person, online: 1, extraParams: { 'style': voice.style, 'isBackStage': true }
    });
  } catch {
    throw new Error('无法启动英文语音，请在设置中检查音色。');
  }
}
