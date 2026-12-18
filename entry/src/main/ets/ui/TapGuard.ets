import { systemDateTime } from '@kit.BasicServicesKit';

export const DEFAULT_TAP_INTERVAL_MS: number = 1000;

function uptime(): number {
  return systemDateTime.getUptime(systemDateTime.TimeType.STARTUP);
}

// Keep the deadline on the component so rebuilding a callback cannot reset it.
// Rejected taps do not extend the interval. Different controls have independent keys.
export class TapGuard {
  private deadlines = new Map<string, number>();
  private now: () => number;

  constructor(now: () => number = uptime) {
    this.now = now;
  }

  wrap(key: string, action: () => void, intervalMs: number = DEFAULT_TAP_INTERVAL_MS): () => void {
    return (): void => {
      const now = this.now();
      if ((this.deadlines.get(key) ?? 0) > now) {
        return;
      }
      this.deadlines.forEach((until: number, id: string) => {
        if (until <= now) {
          this.deadlines.delete(id);
        }
      });
      this.deadlines.set(key, now + intervalMs);
      action();
    };
  }
}
