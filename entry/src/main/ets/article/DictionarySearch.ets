const MAX_SUGGESTIONS = 20;
const MAX_RECENT_SEARCHES = 20;

// Only resolved lookups enter this list. Distinct headwords such as Turkey and turkey keep their case.
export function recentSearches(words: string[]): string[] {
  const recent: string[] = [];
  for (const word of words) {
    if (typeof word === 'string' && word.trim() && !recent.includes(word)) {
      recent.push(word);
      if (recent.length === MAX_RECENT_SEARCHES) {
        break;
      }
    }
  }
  return recent;
}

export function dictionaryInput(text: string): string {
  return text.trimStart().replace(/’/g, "'").replace(/[‐‑]/g, '-').replace(/\s+/g, ' ');
}

export function singleWord(text: string): boolean {
  return text.length <= 64 && /^[a-zA-Z]+(?:['-][a-zA-Z]+)*$/.test(text);
}

// The index is ASCII, one spelling per line in suggestion order. Both strings use identical offsets.
// Looking up newline-prefixed keys avoids parsing 120,000 objects or reading definition buckets as we type.
export class DictionarySearch {
  private words: string;
  private folded: string;

  constructor(index: string) {
    this.words = '\n' + index.trim() + '\n';
    this.folded = this.words.toLowerCase();
  }

  private exact(input: string): string {
    const token = '\n' + input + '\n';
    if (this.words.includes(token)) {
      return input;
    }
    const offset = this.folded.indexOf(token.toLowerCase());
    return offset < 0 ? '' : this.words.slice(offset + 1, offset + 1 + input.length);
  }

  // Allow an unknown single word but never submit arbitrary pasted text as a dictionary phrase.
  resolve(text: string): string {
    const input = dictionaryInput(text).trimEnd();
    if (!input || input.length > 64) {
      return '';
    }
    return this.exact(input) || (singleWord(input) ? input : '');
  }

  suggest(text: string): string[] {
    const input = dictionaryInput(text);
    if (!input || input.length > 64) {
      return [];
    }
    const key = '\n' + input.toLowerCase();
    const result: string[] = [];
    const seen = new Set<string>();
    const exact = this.exact(input);
    if (exact) {
      result.push(exact);
      seen.add(exact.toLowerCase());
    }
    let start = this.folded.indexOf(key);
    while (start >= 0 && result.length < MAX_SUGGESTIONS) {
      const end = this.folded.indexOf('\n', start + 1);
      const spelling = this.folded.slice(start + 1, end);
      if (!seen.has(spelling)) {
        seen.add(spelling);
        result.push(this.words.slice(start + 1, end));
      }
      start = this.folded.indexOf(key, end);
    }
    return result;
  }
}
