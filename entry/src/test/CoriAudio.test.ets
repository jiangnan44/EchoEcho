import { describe, expect, it } from '@ohos/hypium';
import { CORI_RATE, SpeechBuffer, speechParts, speechPcm } from '../main/ets/playback/CoriAudio';

function rejected(samples: Float32Array, rate: number): boolean {
  try {
    speechPcm(samples, rate);
    return false;
  } catch {
    return true;
  }
}

export default function coriAudioTest() {
  describe('BritishSpeech', () => {
    it('keepsNamesAndInflectionsInLongSentences', 0, () => {
      const sentence = 'Wilbur and Orville asked ChatGPT questions about companies and investments, ' +
        'then discussed OpenAI’s AI projects with Qelvorix on March 12, 2026.';
      const parts = speechParts(sentence);
      expect(parts.length > 1).assertTrue();
      expect(parts.join(' ')).assertEqual(sentence);
      expect(speechParts('  VOICE  test  ').join(' ')).assertEqual('VOICE test');
      expect(speechParts('    ').length).assertEqual(0);
    });

    it('neverCutsAnUnknownWordAtTheChunkLimit', 0, () => {
      const word = 'X'.repeat(119);
      expect(speechParts(word + ' today.')[0]).assertEqual(word);
      expect(speechParts(word)[0]).assertEqual(word);
    });

    it('failsClosedOnEmptySilentTruncatedOrInvalidOutput', 0, () => {
      expect(rejected(new Float32Array(0), CORI_RATE)).assertTrue();
      expect(rejected(new Float32Array(2205), CORI_RATE)).assertTrue();
      expect(rejected(new Float32Array([0.3]), CORI_RATE)).assertTrue();
      const data = new Float32Array(2205).fill(0.1);
      expect(rejected(data, 24000)).assertTrue();
      data[701] = Number.NaN;
      expect(rejected(data, CORI_RATE)).assertTrue();
    });

    it('clipsWithoutWrappingAndKeepsEveryFrame', 0, () => {
      const data = new Float32Array(2205);
      data[0] = 1.5;
      data[2204] = -1.5;
      const pcm = speechPcm(data, CORI_RATE);
      expect(pcm.length).assertEqual(data.length);
      expect(pcm[0]).assertEqual(32767);
      expect(pcm[2204]).assertEqual(-32767);
    });

    it('movesTheIndexOnlyOnConsumptionAndPadsTheTail', 0, () => {
      const q = new SpeechBuffer();
      q.enqueue(3, new Int16Array([1, 2, 3]));
      q.enqueue(3, new Int16Array([4, 5]));
      q.enqueue(4, new Int16Array([6, 7]));
      const out = new Int16Array(4);
      expect(q.current).assertEqual(-1);
      q.read(out);
      expect(q.current).assertEqual(3);
      expect(out.join(',')).assertEqual('1,2,3,4');
      expect(q.size).assertEqual(2);
      q.read(out);
      expect(q.current).assertEqual(4);
      expect(out.join(',')).assertEqual('5,6,7,0');
      expect(q.size).assertEqual(0);
    });
  });
}
