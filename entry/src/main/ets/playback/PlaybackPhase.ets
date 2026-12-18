export enum Phase {
  Closed, Preparing, NeedsVoice, Downloading, Playing, Paused, Ended, Error
}

// The audio engine prepares again on resume and repeat. Keep the current
// controls mounted until it confirms playback or switches to a different source.
export function panelPhase(current: Phase, incoming: Phase, sameSource: boolean): Phase {
  if (incoming === Phase.Preparing && sameSource && (current === Phase.Paused || current === Phase.Playing)) {
    return current;
  }
  return incoming;
}
