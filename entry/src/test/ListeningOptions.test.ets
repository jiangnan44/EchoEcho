import { describe, expect, it } from '@ohos/hypium';
import {
  countdown, ListeningDefaults, PLAYBACK_RATES, readAmount, Repetitions, sleepLabel, SleepTimer, speedLabel
} from '../main/ets/playback/ListeningOptions';

export default function listeningOptionsTest() {
  describe('ListeningOptions', () => {
    it('usesInitialDefaultsUntilAChoiceIsSaved', 0, () => {
      const defaults = new ListeningDefaults();
      expect(defaults.repeat).assertEqual(1);
      expect(defaults.sleepMinutes).assertEqual(15);
      expect(defaults.speed).assertEqual(1);
    });

    it('restoresEverySupportedSpeedWithTheChosenAmounts', 0, () => {
      for (const speed of PLAYBACK_RATES) {
        const restored = new ListeningDefaults(3, 125, speed);
        expect(restored.repeat).assertEqual(3);
        expect(restored.sleepMinutes).assertEqual(125);
        expect(restored.speed).assertEqual(speed);
      }
    });

    it('fallsBackOnlyForInvalidStoredFields', 0, () => {
      const restored = new ListeningDefaults(-1, 45, 1.25);
      expect(restored.repeat).assertEqual(1);
      expect(restored.sleepMinutes).assertEqual(45);
      expect(restored.speed).assertEqual(1.25);
      const invalid = new ListeningDefaults(4, 7, 1.1);
      expect(invalid.repeat).assertEqual(4);
      expect(invalid.sleepMinutes).assertEqual(15);
      expect(invalid.speed).assertEqual(1);
      const overflow = new ListeningDefaults(1.5, Number.MAX_SAFE_INTEGER - 1, Number.NaN);
      expect(overflow.repeat).assertEqual(1);
      expect(overflow.sleepMinutes).assertEqual(15);
      expect(overflow.speed).assertEqual(1);
    });

    it('keepsTheSavedDurationSeparateFromTheCountdown', 0, () => {
      const defaults = new ListeningDefaults(2, 25, 1.5);
      const timer = new SleepTimer(() => 1000, () => {});
      expect(timer.seconds).assertEqual(0);
      expect(timer.start(defaults.sleepMinutes)).assertTrue();
      expect(timer.start(6)).assertFalse();
      expect(timer.seconds).assertEqual(1500);
      timer.cancel();
      expect(defaults.sleepMinutes).assertEqual(25);
      expect(timer.seconds).assertEqual(0);
    });

    it('offersExactlySevenRecordingSpeedsInOrder', 0, () => {
      expect(PLAYBACK_RATES.map(rate => speedLabel(rate)).join(',')).assertEqual('0.5x,0.75x,1.0x,1.25x,1.5x,2.0x,3.0x');
    });

    it('acceptsOnlyPositiveWholeCounts', 0, () => {
      expect(readAmount('1', false)).assertEqual(1);
      expect(readAmount(' 003 ', false)).assertEqual(3);
      const bad = ['', '0', '-5', '1.5', '1e2', '+1', 'xyz', '9007199254740992'];
      bad.forEach((value: string) => expect(readAmount(value, false) === undefined).assertTrue());
    });

    it('acceptsOnlyPositiveFiveMinuteSteps', 0, () => {
      expect(readAmount('5', true)).assertEqual(5);
      expect(readAmount('125', true)).assertEqual(125);
      const bad = ['', '0', '-5', '4', '8', '10.0', '0xA', '1000000000000000'];
      bad.forEach((value: string) => expect(readAmount(value, true) === undefined).assertTrue());
    });

    it('countsTheCurrentPassAndStopsOnThree', 0, () => {
      const repeat = new Repetitions();
      expect(repeat.advance()).assertFalse();
      repeat.reset(3);
      expect(repeat.current).assertEqual(1);
      expect(repeat.advance()).assertTrue();
      expect(repeat.current).assertEqual(2);
      expect(repeat.advance()).assertTrue();
      expect(repeat.current).assertEqual(3);
      expect(repeat.advance()).assertFalse();
      expect(repeat.advance()).assertFalse();
    });

    it('canChangeOrCancelRemainingPasses', 0, () => {
      const repeat = new Repetitions();
      repeat.reset(6);
      repeat.advance();
      repeat.reset(2);
      expect(repeat.current).assertEqual(1);
      expect(repeat.advance()).assertTrue();
      repeat.reset();
      expect(repeat.total).assertEqual(1);
      expect(repeat.advance()).assertFalse();
    });

    it('expiresOnceAtTheDeadlineEvenWhenRefreshesAreLate', 0, () => {
      let now = 10000;
      let exits = 0;
      const timer = new SleepTimer(() => now, () => { exits++; });
      timer.start(5);
      expect(timer.seconds).assertEqual(300);
      now += 299999;
      timer.refresh();
      expect(timer.seconds).assertEqual(1);
      expect(exits).assertEqual(0);
      now++;
      timer.refresh();
      timer.refresh();
      expect(timer.seconds).assertEqual(0);
      expect(exits).assertEqual(1);
      timer.start(10);
      now += 900000;
      timer.refresh();
      expect(exits).assertEqual(2);
    });

    it('replacementAndCancellationInvalidateOldDeadlines', 0, () => {
      let now = 0;
      let exits = 0;
      const timer = new SleepTimer(() => now, () => { exits++; });
      timer.start(5);
      now += 60000;
      timer.start(10);
      timer.start(6);
      now += 240000;
      timer.refresh();
      expect(timer.seconds).assertEqual(360);
      timer.cancel();
      now += 600000;
      timer.refresh();
      expect(timer.seconds).assertEqual(0);
      expect(exits).assertEqual(0);
    });

    it('showsRemainingWholeMinutesUntilExpiry', 0, () => {
      expect(sleepLabel(0)).assertEqual('睡眠 : 0');
      expect(sleepLabel(1)).assertEqual('睡眠 : 1');
      expect(sleepLabel(60)).assertEqual('睡眠 : 1');
      expect(sleepLabel(61)).assertEqual('睡眠 : 2');
      expect(sleepLabel(300)).assertEqual('睡眠 : 5');
      expect(sleepLabel(7500)).assertEqual('睡眠 : 125');
    });

    it('displaysMinutesSecondsAndLongTimers', 0, () => {
      expect(countdown(5)).assertEqual('00:05');
      expect(countdown(300)).assertEqual('05:00');
      expect(countdown(3902)).assertEqual('1:05:02');
    });
  });
}
