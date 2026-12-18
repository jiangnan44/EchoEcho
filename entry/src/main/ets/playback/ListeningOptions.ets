export const PLAYBACK_RATES: number[] = [0.5, 0.75, 1, 1.25, 1.5, 2, 3];

// Only choices survive a relaunch. The active pass and the sleep deadline belong to the session.
export class ListeningDefaults {
  repeat: number;
  sleepMinutes: number;
  speed: number;

  constructor(repeat: number = 1, sleepMinutes: number = 15, speed: number = 1) {
    this.repeat = Number.isSafeInteger(repeat) && repeat > 0 ? repeat : 1;
    this.sleepMinutes = validMinutes(sleepMinutes) ? sleepMinutes : 15;
    this.speed = PLAYBACK_RATES.includes(speed) ? speed : 1;
  }
}

function validMinutes(amount: number): boolean {
  return Number.isSafeInteger(amount) && amount > 0 && amount % 5 === 0 && Number.isSafeInteger(amount * 60000);
}

export function speedLabel(rate: number): string {
  return (Number.isInteger(rate) ? rate.toFixed(1) : rate.toString()) + 'x';
}

// Counts include the current pass. A newly confirmed count starts at the current pass.
export class Repetitions {
  total: number = 1;
  current: number = 1;

  reset(total: number = 1): void {
    this.total = total;
    this.current = 1;
  }

  advance(): boolean {
    if (this.current >= this.total) {
      return false;
    }
    this.current++;
    return true;
  }
}

export function readAmount(text: string, minutes: boolean): number | undefined {
  const value = text.trim();
  if (!/^\d+$/.test(value)) {
    return undefined;
  }
  const amount = Number(value);
  if (!Number.isSafeInteger(amount) || amount <= 0) {
    return undefined;
  }
  if (minutes && !validMinutes(amount)) {
    return undefined;
  }
  return amount;
}

// The application owns one deadline. It survives a player close, pause or article change.
export class SleepTimer {
  seconds: number = 0;
  beforeExit?: () => Promise<void>;
  private deadline: number = 0;
  private interval: number = -1;
  private now: () => number;
  private expire: () => void;

  constructor(now: () => number, expire: () => void) {
    this.now = now;
    this.expire = expire;
  }

  start(minutes: number): boolean {
    const deadline = this.now() + minutes * 60000;
    if (!validMinutes(minutes) || !Number.isSafeInteger(deadline)) {
      return false;
    }
    this.cancel();
    this.deadline = deadline;
    this.seconds = minutes * 60;
    this.interval = setInterval(() => this.refresh(), 1000);
    return true;
  }

  refresh(): void {
    if (!this.deadline) {
      return;
    }
    const remaining = this.deadline - this.now();
    if (remaining > 0) {
      this.seconds = Math.ceil(remaining / 1000);
      return;
    }
    this.cancel();
    this.expire();
  }

  cancel(): void {
    clearInterval(this.interval);
    this.interval = -1;
    this.deadline = 0;
    this.seconds = 0;
  }
}

export function sleepLabel(seconds: number): string {
  return '睡眠 : ' + Math.ceil(seconds / 60);
}

export function countdown(seconds: number): string {
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor(seconds / 60) % 60;
  return (hours > 0 ? hours.toString() + ':' : '') + minutes.toString().padStart(2, '0') + ':' +
    (seconds % 60).toString().padStart(2, '0');
}
