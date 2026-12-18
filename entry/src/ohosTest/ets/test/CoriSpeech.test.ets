import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry } from '@kit.TestKit';
import { describe, expect, it } from '@ohos/hypium';
import { CORI_RATE } from '../../../main/ets/playback/CoriAudio';
import { createCori, synthesize } from '../../../main/ets/playback/CoriEngine';
import { coriFiles } from '../../../main/ets/playback/CoriFiles';

export default function coriSpeechTest() {
  describe('CoriOfflineSpeech', () => {
    // No speaker output. The old dictionary path returned an empty result in isolation
    // and almost the same length as the control for the sentence containing the word.
    it('rendersMissingWordsAloneAndInContext', 0, async () => {
      const context = abilityDelegatorRegistry.getAbilityDelegator().getAppContext() as common.ApplicationContext;
      const root = await coriFiles(context);
      const engine = createCori(root);
      const duration = (text: string): number => synthesize(engine, text).length / CORI_RATE;
      const control = duration('We studied today.');
      expect(control > 0.5).assertTrue();
      for (const word of ['ChatGPT', 'questions', 'Wilbur', 'Orville', 'companies', 'Qelvorix']) {
        expect(duration(word) > 0.15).assertTrue();
        expect(duration('We studied ' + word + ' today.') > control + 0.12).assertTrue();
        // Let the test runner process events between native calls.
        await new Promise<void>((resolve) => setTimeout(resolve, 1));
      }
    });
  });
}
