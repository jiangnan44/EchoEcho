import { textToSpeech } from '@kit.CoreSpeechKit';

type Voice = textToSpeech.VoiceInfo;

function language(voice: Voice): string {
  return voice.language.trim().replace(/_/g, '-').toLowerCase();
}

export function voiceId(voice: Voice): string {
  return language(voice) + ':' + voice.person + ':' + voice.style;
}

export function isBritish(voice: Voice): boolean {
  return /^en-(?:latn-)?gb(?:-|$)/.test(language(voice));
}

export function voiceLocale(voice: Voice): string {
  if (isBritish(voice)) {
    return '英式英语';
  }
  switch (language(voice)) {
    case 'en-us': return '美式英语';
    case 'en-au': return '澳大利亚英语';
    case 'en-ca': return '加拿大英语';
    case 'en-in': return '印度英语';
    case 'en': return '英语';
    case 'zh-cn': return '普通话';
    default: return voice.language.replace(/_/g, '-');
  }
}

// The API provides a role ID and a free-form description, not a separate display name.
export function voiceName(voice: Voice): string {
  if (language(voice) === 'en-us' && voice.person === 8) {
    return 'Laura';
  }
  if (language(voice) === 'zh-cn') {
    if (voice.person === 13 || voice.person === 0) {
      return '聆小珊';
    }
    if (voice.person === 21) {
      return '凌飞哲';
    }
  }
  return voice.description?.trim() || '音色 ' + voice.person;
}

export function voiceDetails(voice: Voice): string {
  const gender = voice.gender?.toLowerCase();
  const suffix = gender === 'female' ? ' · 女声' : gender === 'male' ? ' · 男声' : '';
  const style = voice.style && voice.style !== 'interaction-broadcast' ? ' · ' + voice.style : '';
  return voiceLocale(voice) + suffix + style;
}

export function voiceStatus(voice: Voice): string {
  return voice.status === 'INSTALLED' ? '已安装' : voice.status === 'GA' ? '可下载' : '状态未知';
}

export class VoiceCatalog {
  readonly english: Voice[] = [];
  readonly others: Voice[] = [];

  constructor(voices: Voice[] = []) {
    const distinct = new Map<string, Voice>();
    for (const voice of voices) {
      if (voice.status === 'EOM') {
        continue;
      }
      const key = voiceId(voice);
      const prior = distinct.get(key);
      if (!prior || voice.status === 'INSTALLED' || (!prior.status && voice.status === 'GA')) {
        distinct.set(key, voice);
      }
    }
    distinct.forEach((voice: Voice) => {
      if (/^en(?:-|$)/.test(language(voice))) {
        this.english.push(voice);
      } else {
        this.others.push(voice);
      }
    });
    this.english.sort((a: Voice, b: Voice) => Number(isBritish(b)) - Number(isBritish(a)));
  }

  requireInstalled(key: string): Voice {
    const voice = this.english.find((v: Voice) => voiceId(v) === key);
    if (voice?.status !== 'INSTALLED') {
      throw new Error('未能确认该音色已安装，请重新检查');
    }
    return voice;
  }

  selected(preferred: string): Voice | undefined {
    return this.english.find((v: Voice) => voiceId(v) === preferred) ??
      this.english.find((v: Voice) => v.status === 'INSTALLED') ?? this.english[0];
  }
}
