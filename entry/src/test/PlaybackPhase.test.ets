import { describe, expect, it } from '@ohos/hypium';
import { panelPhase, Phase } from '../main/ets/playback/PlaybackPhase';

export default function playbackPhaseTest() {
  describe('PlaybackPanel', () => {
    it('keepsThePausedControlsUntilResumeIsConfirmed', 0, () => {
      const preparing = panelPhase(Phase.Paused, Phase.Preparing, true);
      expect(preparing).assertEqual(Phase.Paused);
      expect(panelPhase(preparing, Phase.Playing, true)).assertEqual(Phase.Playing);
    });

    it('keepsThePlayingControlsBetweenPasses', 0, () => {
      expect(panelPhase(Phase.Playing, Phase.Preparing, true)).assertEqual(Phase.Playing);
    });

    it('showsLoadingOnFirstOpenReplayAndAudioSourceChange', 0, () => {
      expect(panelPhase(Phase.Closed, Phase.Preparing, true)).assertEqual(Phase.Preparing);
      expect(panelPhase(Phase.Ended, Phase.Preparing, true)).assertEqual(Phase.Preparing);
      expect(panelPhase(Phase.Paused, Phase.Preparing, false)).assertEqual(Phase.Preparing);
      expect(panelPhase(Phase.Playing, Phase.Preparing, false)).assertEqual(Phase.Preparing);
    });

    it('allowsMissingVoiceErrorsAndCloseToReplaceTheControls', 0, () => {
      expect(panelPhase(Phase.Paused, Phase.NeedsVoice, true)).assertEqual(Phase.NeedsVoice);
      expect(panelPhase(Phase.Paused, Phase.Error, true)).assertEqual(Phase.Error);
      expect(panelPhase(Phase.Playing, Phase.Closed, true)).assertEqual(Phase.Closed);
    });
  });
}
