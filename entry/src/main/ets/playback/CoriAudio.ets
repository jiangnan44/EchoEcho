export const CORI_ID = 'local:piper:en_GB-cori-medium';
export const CORI_RATE = 22050;

export interface SpeechJob {
  root: string;
  text: string;
}

// Keep the original words and punctuation. Only split on whitespace, never inside a word.
export function speechParts(text: string): string[] {
  const parts: string[] = [];
  let rest = text.trim().replace(/\s+/g, ' ');
  while (rest.length > 110) {
    let cut = rest.lastIndexOf(' ', 110);
    if (cut < 1) {
      cut = rest.indexOf(' ');
    }
    if (cut < 1) {
      break;
    }
    parts.push(rest.substring(0, cut));
    rest = rest.substring(cut + 1);
  }
  if (rest) {
    parts.push(rest);
  }
  return parts;
}

// Never advance the reader on missing, malformed, or silent output.
export function speechPcm(samples: Float32Array, rate: number): Int16Array {
  if (rate !== CORI_RATE || samples.length < CORI_RATE / 20) {
    throw new Error('无有效语音');
  }
  const pcm = new Int16Array(samples.length);
  let peak = 0;
  for (let i = 0; i < samples.length; i++) {
    const sample = samples[i];
    if (!Number.isFinite(sample)) {
      throw new Error('语音数据异常');
    }
    peak = Math.max(peak, Math.abs(sample));
    pcm[i] = Math.round(Math.max(-1, Math.min(1, sample)) * 32767);
  }
  if (peak < 0.001) {
    throw new Error('朗读结果无声');
  }
  return pcm;
}

export class SpeechChunk {
  sentence: number;
  pcm: Int16Array;
  offset: number = 0;

  constructor(sentence: number, pcm: Int16Array) {
    this.sentence = sentence;
    this.pcm = pcm;
  }
}

// Only the audio callback consumes samples. Prefetching does not move the highlight.
export class SpeechBuffer {
  private chunks: SpeechChunk[] = [];
  current: number = -1;

  get size(): number {
    return this.chunks.length;
  }

  enqueue(sentence: number, pcm: Int16Array): void {
    this.chunks.push(new SpeechChunk(sentence, pcm));
  }

  read(output: Int16Array): void {
    let position = 0;
    while (position < output.length && this.chunks.length > 0) {
      const chunk = this.chunks[0];
      const count = Math.min(output.length - position, chunk.pcm.length - chunk.offset);
      output.set(chunk.pcm.subarray(chunk.offset, chunk.offset + count), position);
      this.current = chunk.sentence;
      position += count;
      chunk.offset += count;
      if (chunk.offset === chunk.pcm.length) {
        this.chunks.shift();
      }
    }
    output.fill(0, position);
  }
}
