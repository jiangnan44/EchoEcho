import { Block } from './Article';

export function cleanLine(line: string): string {
  return line.replace(/[\u0000-\u001F\u200B\uFEFF]/g, ' ').replace(/\s+/g, ' ').trim();
}

const END_SECTIONS: string[] = ['references', 'related pages', 'other websites', 'external links',
  'see also', 'notes', 'further reading', 'bibliography', 'sources', 'citations', 'notes and references'];

export function wikiBlocks(text: string): Block[] {
  const result: Block[] = [];
  let skipLevel = 0;
  for (const raw of text.split(/\r?\n/)) {
    const line = cleanLine(raw);
    if (!line) {
      continue;
    }
    const title = /^(={2,6})\s*(.+?)\s*\1$/.exec(line);
    if (title) {
      const level = title[1].length;
      if (skipLevel && level > skipLevel) {
        continue;
      }
      const label = title[2].trim();
      const omit = END_SECTIONS.includes(label.toLowerCase().replace(/[.:]+$/, ''));
      skipLevel = omit ? level : 0;
      if (!omit) {
        result.push(new Block(label, true));
      }
    } else if (!skipLevel) {
      result.push(new Block(line));
    }
  }
  while (result.length && result[result.length - 1].heading) {
    result.pop();
  }
  return result;
}

export class Sentence {
  block: number;
  start: number;
  end: number;

  constructor(block: number, start: number, end: number) {
    this.block = block;
    this.start = start;
    this.end = end;
  }
}

function abbreviation(line: string, at: number): boolean {
  if (line[at] !== '.') {
    return false;
  }
  const prefix = line.substring(Math.max(0, at - 12), at + 1);
  return /(?:^|\s)(?:Mr|Mrs|Ms|Dr|Prof|St|Jr|Sr|e\.g|i\.e|[A-Z](?:\.[A-Z])*)\.$/.test(prefix);
}

// Keep offsets in the original UTF-16 text, including spaces and closing quotes.
export function sentences(blocks: Block[]): Sentence[] {
  const result: Sentence[] = [];
  blocks.forEach((block: Block, index: number) => {
    if (block.heading) {
      return;
    }
    const line = block.text;
    let start = 0;
    while (start < line.length) {
      if (/\s/.test(line[start])) {
        start++;
        continue;
      }
      const limit = Math.min(start + 500, line.length);
      let end = limit;
      let gap = -1;
      for (let pos = start; pos < limit; pos++) {
        if (/\s/.test(line[pos])) {
          gap = pos;
        }
        if (!/[.?!]/.test(line[pos]) || abbreviation(line, pos)) {
          continue;
        }
        let next = pos + 1;
        while (next < limit && /["'”’)\]]/.test(line[next])) {
          next++;
        }
        if (next === line.length || /\s/.test(line[next])) {
          end = next;
          break;
        }
      }
      if (end === limit && limit < line.length && !/\s/.test(line[limit])) {
        end = gap > start ? gap : limit;
        if (line.charCodeAt(end) >= 0xdc00 && line.charCodeAt(end) <= 0xdfff) {
          end--;
        }
      }
      result.push(new Sentence(index, start, end));
      start = end;
    }
  });
  return result;
}
