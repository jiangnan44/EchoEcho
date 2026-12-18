import { describe, expect, it } from '@ohos/hypium';
import { textToSpeech } from '@kit.CoreSpeechKit';
import { isBritish, VoiceCatalog, voiceId, voiceLocale, voiceName, voiceStatus } from '../main/ets/playback/VoiceCatalog';

// Synthetic roles exercise locales and installation states absent on some phones.
function voice(language: string, person: number, status?: string, style: string = 'interaction-broadcast'):
  textToSpeech.VoiceInfo {
  return { language, person, status, style, gender: 'Female', description: 'Sample' };
}

export default function voiceCatalogTest() {
  describe('VoiceCatalog', () => {
    it('recognizesEnglishWithoutInventingBritishVoices', 0, () => {
      const catalog = new VoiceCatalog([voice('en_US', 8, 'INSTALLED'), voice('zh-CN', 13, 'INSTALLED'),
        voice('zh_CN', 21, 'GA'), voice('en-GB', 42, 'EOM')]);
      expect(catalog.english.length).assertEqual(1);
      expect(catalog.others.length).assertEqual(2);
      expect(catalog.english.some(isBritish)).assertFalse();
      expect(voiceName(catalog.english[0])).assertEqual('Laura');
      expect(voiceLocale(catalog.english[0])).assertEqual('美式英语');
    });

    it('listsBritishFirstButKeepsAnInstalledVoiceOverAnUninstalledOne', 0, () => {
      const us = voice('en-US', 8, 'INSTALLED');
      const gb = voice('EN_gb', 42, 'GA');
      const catalog = new VoiceCatalog([us, voice('en-AU', 44, 'GA'), gb]);
      expect(voiceLocale(catalog.english[0])).assertEqual('英式英语');
      expect(catalog.selected('')?.person).assertEqual(8);
      expect(catalog.selected(voiceId(gb))?.person).assertEqual(42);
      expect(voiceStatus(gb)).assertEqual('可下载');
    });

    it('keepsTheChosenRoleAndStyleAcrossRefresh', 0, () => {
      const preferred = voice('en-GB', 42, 'INSTALLED', 'sample');
      const catalog = new VoiceCatalog([voice('en_GB', 42, 'INSTALLED'), voice('en-GB', 43, 'INSTALLED'),
        voice('en_gb', 42, 'INSTALLED', 'sample')]);
      expect(catalog.english.length).assertEqual(3);
      expect(catalog.selected(voiceId(preferred))?.style).assertEqual('sample');
      expect(catalog.requireInstalled(voiceId(preferred)).language).assertEqual('en_gb');
    });

    it('deduplicatesLocaleAliasesAndPrefersTheInstalledRecord', 0, () => {
      const catalog = new VoiceCatalog([voice('en_US', 8, 'GA'), voice('en-US', 8, 'INSTALLED'),
        voice('en-us', 8, 'GA')]);
      expect(catalog.english.length).assertEqual(1);
      expect(catalog.english[0].status).assertEqual('INSTALLED');
    });

    it('fallsBackToEnglishOnlyWhenAnOldSelectionIsMissing', 0, () => {
      const old = voiceId(voice('en-GB', 42, 'INSTALLED'));
      const cn = voice('zh-CN', 13, 'INSTALLED');
      expect(new VoiceCatalog([cn, voice('en-US', 8, 'INSTALLED')]).selected(old)?.person).assertEqual(8);
      expect(new VoiceCatalog([cn]).selected(old) === undefined).assertTrue();
      expect(new VoiceCatalog().selected('') === undefined).assertTrue();
    });

    it('requiresTheExactVoiceAfterDownload', 0, () => {
      const gb = voice('en-GB', 42, 'GA');
      const catalog = new VoiceCatalog([gb, voice('en-US', 8, 'INSTALLED')]);
      let rejected = false;
      try {
        catalog.requireInstalled(voiceId(gb));
      } catch {
        rejected = true;
      }
      expect(rejected).assertTrue();
      expect(voiceStatus(voice('en-GB', 42))).assertEqual('状态未知');
    });
  });
}
