import { Block } from './Article';
import { sentences } from './Text';

export const ARI_MIN_WORDS: number = 50;
export const ARI_MIN_SENTENCES: number = 3;
export const ARI_MEDIUM: number = 6;
export const ARI_HARD: number = 9;

// Approximate the Automated Readability Index on the reader's paragraphs.
// The three bands are local reading hints, not VOA or CEFR levels.
export function readingScore(blocks: Block[]): number | undefined {
  let letters = 0;
  let words = 0;
  for (const block of blocks) {
    if (block.heading) {
      continue;
    }
    for (const token of block.text.split(/\s+/)) {
      const length = token.replace(/[^a-zA-Z0-9]/g, '').length;
      if (length > 0) {
        words++;
        letters += length;
      }
    }
  }
  if (words < ARI_MIN_WORDS) {
    return undefined;
  }
  const count = sentences(blocks).length;
  if (count < ARI_MIN_SENTENCES) {
    return undefined;
  }
  return 4.71 * letters / words + 0.5 * words / count - 21.43;
}

function band(score: number): string {
  return score < ARI_MEDIUM ? '较易' : score < ARI_HARD ? '适中' : '较难';
}

export function scoreLabel(score?: number): string {
  return score === undefined ? '' : band(score) + ' · ARI ' + score.toFixed(1);
}

export function readingDifficulty(blocks: Block[]): string {
  const score = readingScore(blocks);
  return score === undefined ? '' : band(score);
}
