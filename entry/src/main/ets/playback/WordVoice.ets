import { common } from '@kit.AbilityKit';
import { textToSpeech } from '@kit.CoreSpeechKit';
import { CORI_ID } from './CoriAudio';
import { CoriReader, WordClip } from './CoriReader';
import { Pronunciation, WordOutcome, WordVoice } from './Pronunciation';
import { createSpeaker, englishVoice } from './Voices';

export function standaloneSpeaker(context: common.UIAbilityContext, voice: () => string): Pronunciation {
  const app = context.getApplicationContext();
  const clip = new WordClip();
  return new Pronunciation(() => new LocalWordVoice(app, voice(), clip), () => undefined, () => {});
}

// One utterance, with no article progress, repeats, media session or voice downloads.
export class LocalWordVoice implements WordVoice {
  private app: common.ApplicationContext;
  private preferred: string;
  private clip: WordClip;
  private closed: boolean = false;
  private cori?: CoriReader;
  private engine?: textToSpeech.TextToSpeechEngine;

  constructor(app: common.ApplicationContext, preferred: string, clip: WordClip) {
    this.app = app;
    this.preferred = preferred;
    this.clip = clip;
  }

  private async systemVoice(): Promise<textToSpeech.TextToSpeechEngine | undefined> {
    if (this.preferred !== CORI_ID) {
      try {
        const voice = await englishVoice(this.preferred);
        if (!this.closed && voice.status !== 'GA') {
          return await createSpeaker(voice);
        }
      } catch {
        // A missing system voice need not prevent offline pronunciation with Cori.
      }
    }
    return undefined;
  }

  async play(word: string, finish: (result: WordOutcome) => void): Promise<void> {
    const engine = await this.systemVoice();
    if (this.closed) {
      engine?.shutdown();
      return;
    }
    if (engine) {
      this.engine = engine;
      const request = 'W' + Date.now();
      engine.setListener({
        onStart: () => {},
        onComplete: (id: string, response: textToSpeech.CompleteResponse) => {
          if (id === request && response.type === 1) {
            finish('finished');
          }
        },
        onStop: (id: string) => {
          if (id === request) {
            finish('interrupted');
          }
        },
        onError: (id: string) => {
          if (id === request) {
            finish('failed');
          }
        }
      });
      try {
        engine.speak(word, { requestId: request });
      } catch {
        finish('failed');
      }
      return;
    }
    const reader = new CoriReader(1, () => word, {
      ready: () => this.cori?.play(),
      playing: () => {},
      finished: () => finish('finished'),
      interrupted: () => finish('interrupted'),
      failed: () => finish('failed')
    });
    this.cori = reader;
    await reader.open(this.app, 0, this.clip);
  }

  async close(): Promise<void> {
    this.closed = true;
    if (this.engine) {
      try {
        this.engine.stop();
      } catch {
        // A system interruption may have stopped the utterance already.
      }
      try {
        this.engine.shutdown();
      } catch {
        // The engine may already be unavailable.
      }
    }
    await this.cori?.close();
  }
}
