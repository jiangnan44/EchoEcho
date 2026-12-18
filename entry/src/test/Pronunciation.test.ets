import { describe, expect, it } from '@ohos/hypium';
import { Pronunciation, WordOutcome, WordVoice } from '../main/ets/playback/Pronunciation';

class TestVoice implements WordVoice {
  text: string = '';
  closed: number = 0;
  finish: (result: WordOutcome) => void = () => {};

  async play(text: string, finish: (result: WordOutcome) => void): Promise<void> {
    this.text = text;
    this.finish = finish;
  }

  async close(): Promise<void> {
    this.closed++;
  }
}

class ArticleAudio {
  playing: boolean = true;
  pauses: number = 0;
  resumes: number = 0;
  errors: number = 0;
  voices: TestVoice[] = [];
  speaker = new Pronunciation(() => {
    const voice = new TestVoice();
    this.voices.push(voice);
    return voice;
  }, () => {
    if (!this.playing) {
      return undefined;
    }
    this.pauses++;
    this.playing = false;
    return Promise.resolve();
  }, () => {
    this.resumes++;
    this.playing = true;
  });

  say(text: string): Promise<void> {
    return this.speaker.play(text, (failed: boolean) => {
      if (failed) {
        this.errors++;
      }
    });
  }
}

export default function pronunciationTest() {
  describe('Pronunciation', () => {
    it('keepsTheSelectedInflectionAndDoesNotStartAPausedArticle', 0, async () => {
      const audio = new ArticleAudio();
      audio.playing = false;
      await audio.say('fluctuations');
      const voice = audio.voices[0];
      expect(voice.text).assertEqual('fluctuations');
      voice.finish('finished');
      await Promise.resolve();
      expect(voice.closed).assertEqual(1);
      expect(audio.pauses + audio.resumes).assertEqual(0);
    });

    it('holdsOnceAcrossWordAndPhraseAndIgnoresOldCompletion', 0, async () => {
      const audio = new ArticleAudio();
      await audio.say('Ocean');
      await audio.say('Atlantic Ocean');
      expect(audio.voices[0].closed).assertEqual(1);
      expect(audio.voices[1].text).assertEqual('Atlantic Ocean');
      audio.voices[0].finish('finished');
      await Promise.resolve();
      expect(audio.playing).assertFalse();
      audio.voices[1].finish('finished');
      await Promise.resolve();
      expect(audio.pauses).assertEqual(1);
      expect(audio.resumes).assertEqual(1);
      expect(audio.voices[1].closed).assertEqual(1);
    });

    it('cancelsBeforeVoiceStartupWhenReaderIsClosed', 0, async () => {
      const audio = new ArticleAudio();
      const starting = audio.say('ocean');
      await audio.speaker.stop(false);
      await starting;
      expect(audio.voices.length).assertEqual(0);
      expect(audio.resumes).assertEqual(0);
    });

    it('resumesAfterFailureButNeverAfterAnAudioInterruption', 0, async () => {
      const audio = new ArticleAudio();
      await audio.say('ocean');
      audio.voices[0].finish('failed');
      await Promise.resolve();
      expect(audio.errors).assertEqual(1);
      expect(audio.resumes).assertEqual(1);
      await audio.say('ocean');
      audio.voices[1].finish('interrupted');
      await Promise.resolve();
      expect(audio.resumes).assertEqual(1);
      expect(audio.playing).assertFalse();
    });

    it('letsAManualStopOverrideAPendingResume', 0, async () => {
      const audio = new ArticleAudio();
      await audio.say('ocean');
      audio.voices[0].finish('finished');
      await audio.speaker.stop(false);
      expect(audio.resumes).assertEqual(0);
    });
  });
}
