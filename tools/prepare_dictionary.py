"""Build the bundled English-Chinese text index. See docs/09-offline-dictionaries.md."""
import argparse
from collections import defaultdict
import hashlib
import json
from pathlib import Path
import re
import sqlite3
import struct
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'entry/src/main/resources/rawfile/english-zh.bin'
PREFIX = OUTPUT.with_name('english-prefix.txt')
SOURCES = {
    'en-zh.sqlite3': ('https://download.wikdict.com/dictionaries/sqlite/2_2026-11/en-zh.sqlite3',
                      '8bb402203d3abe775b1f2709a56a84932c406683136a336cb03772b3a9532498'),
    '%E8%8B%B1%E8%AA%9E.jsonl': ('https://kaikki.org/zhwiktionary/%E8%8B%B1%E8%AA%9E/'
                                 'kaikki.org-dictionary-%E8%8B%B1%E8%AA%9E.jsonl',
                                 '9598fe14edb6330d0d503764279f0776d4a76f9caed2ca267396cab90dcfbd76'),
    '%E8%8B%B1%E8%AF%AD.jsonl': ('https://kaikki.org/zhwiktionary/%E8%8B%B1%E8%AF%AD/'
                                 'kaikki.org-dictionary-%E8%8B%B1%E8%AF%AD.jsonl',
                                 'e6fed7e4500d7f8d914f1977acd19cbf81a9908442ee04a950b05a134879f3c6'),
}
BUCKETS = 1024
HAN = re.compile(r'[\u3400-\u9fff]')
POS = {'noun': 'n.', 'verb': 'v.', 'adj': 'adj.', 'adv': 'adv.', 'pron': 'pron.', 'intj': 'int.',
       'conj': 'conj.', 'prep': 'prep.', 'num': 'num.', 'det': 'det.', 'article': 'art.',
       'name': '专名', 'abbrev': '缩写', 'phrase': '短语', 'prep_phrase': '介词短语', 'contraction': '缩约词'}
INFLECTION = {'plural', 'singular', 'past', 'present', 'participle', 'gerund', 'third-person',
              'comparative', 'superlative'}
# Only spelling links. Every target must have a Chinese definition in the two source dictionaries.
COMMON = {
    'be': 'am is are was were been being', 'have': 'has had having', 'go': 'went gone goes going',
    'do': 'did done does doing', 'get': 'got gotten getting', 'see': 'saw seen', 'come': 'came',
    'take': 'took taken', 'write': 'wrote written writing', 'run': 'ran running', 'say': 'said says',
    'find': 'found', 'make': 'made making', 'know': 'knew known', 'give': 'gave given', 'tell': 'told',
    'think': 'thought', 'become': 'became', 'show': 'shown', 'speak': 'spoke spoken', 'eat': 'ate eaten',
    'bring': 'brought', 'build': 'built', 'buy': 'bought', 'keep': 'kept', 'lead': 'led', 'leave': 'left',
    'teach': 'taught', 'understand': 'understood', 'read': 'reads reading', 'begin': 'began begun',
    'study': 'studied studies studying', 'live': 'lives', 'life': 'lives', 'child': 'children',
    'mouse': 'mice', 'foot': 'feet', 'man': 'men', 'woman': 'women', 'tooth': 'teeth',
    'good': 'better best', 'well': 'better best', 'bad': 'worse worst',
}


def source(directory, name):
    url, digest = SOURCES[name]
    path = directory / name
    if not path.exists():
        subprocess.run(['curl', '-fsSL', '--retry', '2', '--max-time', '240', url, '-o', str(path)], check=True)
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f'{name} snapshot changed. Verify upstream dates and attribution before repinning.')
    return path


def spelling(text):
    return ' '.join(text.replace('’', "'").replace('‐', '-').split())


def reachable(word):
    return bool(re.fullmatch(r"[A-Za-z]+(?:'[A-Za-z]+)*(?:[ -][A-Za-z]+(?:'[A-Za-z]+)*){0,2}", word))


def bucket(word):
    result = 0
    for c in word.lower():
        result = (result * 31 + ord(c)) % BUCKETS
    return result


def compile_entries(wikdict, exports):
    words = defaultdict(dict)
    links = defaultdict(dict)
    pronunciations = {}
    db = sqlite3.connect(wikdict.as_uri() + '?immutable=1', uri=True)
    try:
        for word, sense, terms in db.execute('SELECT written_rep, sense, trans_list FROM translation'):
            word = spelling(word)
            if not reachable(word):
                continue
            gloss = '、'.join(dict.fromkeys(t.strip() for t in terms.split('|') if HAN.search(t)))
            if gloss:
                hints = words[word].setdefault('wikdict', {}).setdefault(gloss, [])
                if sense and sense not in hints:
                    hints.append(sense)
    finally:
        db.close()

    for path in exports:
        with path.open(encoding='utf-8') as lines:
            for line in lines:
                item = json.loads(line)
                word = spelling(item['word'])
                if item.get('lang_code') != 'en' or not reachable(word):
                    continue
                for sound in item.get('sounds', []):
                    tags = sound.get('tags', [])
                    ipa = sound.get('ipa', '')
                    rank = 0 if {'Received-Pronunciation', 'UK'} & set(tags) else 1 if not tags else 2
                    if ipa and (word not in pronunciations or rank < pronunciations[word][0]):
                        pronunciations[word] = (rank, ipa)
                dialect = all('dialectal' in s.get('tags', []) for s in item.get('senses', []))
                for form in item.get('forms', []):
                    if not dialect and INFLECTION.intersection(form.get('tags', [])):
                        links[spelling(form['form'])][word] = None
                for sense in item.get('senses', []):
                    if sense.get('form_of'):
                        gloss = ' '.join(sense.get('glosses', []))
                        if 'misspelling' not in sense.get('tags', []) and not re.search(r'拼[写寫][错錯][误誤]|方言|[讹訛][写寫]', gloss):
                            for parent in sense['form_of']:
                                links[word][spelling(parent['word'])] = None
                        continue
                    for text in sense.get('glosses', []):
                        gloss = text.lstrip(' *#').strip()
                        if not HAN.search(gloss) or (word == 'go' and gloss == '圍旗'):
                            continue
                        pos = POS.get(item['pos'], '')
                        group = words[word].setdefault('wiki', {}).setdefault(pos, [])
                        if gloss not in group:
                            group.append(gloss)

    for base, forms in COMMON.items():
        for form in forms.split():
            links[form][base] = None
    for form, bases in links.items():
        targets = [base for base in bases if base != form and
                   (words.get(base, {}).get('wiki') or words.get(base, {}).get('wikdict'))]
        if targets and reachable(form):
            words[form]['bases'] = targets

    for word, entry in words.items():
        entry['word'] = word
        if word in pronunciations:
            entry['ipa'] = pronunciations[word][1]
        if 'wiki' in entry:
            preferred = {'a': 'art.', 'an': 'art.', 'do': 'v.'}.get(word)
            groups = sorted(entry['wiki'].items(), key=lambda pair: pair[0] != preferred)
            entry['wiki'] = [[pos, *glosses] for pos, glosses in groups]
        if 'wikdict' in entry:
            groups = list(entry['wikdict'].items())
            if word == 'go':
                groups.sort(key=lambda pair: '走' not in pair[0])
            elif word == 'a':
                groups.sort(key=lambda pair: 'indefinite article' not in pair[1])
            entry['wikdict'] = [[gloss, *hints] for gloss, hints in groups]
    return words


def encode(words):
    # See Dictionary.ets. Each bucket is a complete UTF-8 JSON array, independently readable from the HAP.
    buckets = [[] for _ in range(BUCKETS)]
    for word, entry in sorted(words.items()):
        buckets[bucket(word)].append(entry)
    offsets = [4 * (BUCKETS + 1)]
    data = bytearray()
    for rows in buckets:
        data.extend(json.dumps(rows, ensure_ascii=False, separators=(',', ':')).encode('utf-8'))
        offsets.append(offsets[0] + len(data))
    return struct.pack(f'<{len(offsets)}I', *offsets) + data


def write_prefix_index(data):
    # Reuse the exact shipped spellings, including form links. Put common headwords
    # with two dictionary sources before inflections and longer phrases.
    offsets = struct.unpack_from(f'<{BUCKETS + 1}I', data)
    ranks = {}
    for start, end in zip(offsets, offsets[1:]):
        for entry in json.loads(data[start:end]):
            word = entry['word']
            if len(word) <= 64:
                sources = int('wiki' in entry) + int('wikdict' in entry)
                ranks[word] = (' ' in word, -sources, not word.islower(), len(word), word.lower(), word)
    words = sorted(ranks, key=ranks.get)
    PREFIX.write_bytes(('\n'.join(words) + '\n').encode('ascii'))
    print(len(words), 'suggestion spellings,', PREFIX.stat().st_size, 'bytes')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--input-dir', type=Path, help='Directory of pinned input snapshots')
    parser.add_argument('--suggestions-only', action='store_true', help='Derive suggestions from the existing offline index')
    args = parser.parse_args()
    if args.suggestions_only:
        write_prefix_index(OUTPUT.read_bytes())
        return
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=OUTPUT.parent) as scratch:
        directory = args.input_dir.resolve() if args.input_dir else Path(scratch)
        db, *jsonl = [source(directory, name) for name in SOURCES]
        words = compile_entries(db, jsonl)
        data = encode(words)
        pending = Path(scratch) / OUTPUT.name
        pending.write_bytes(data)
        pending.replace(OUTPUT)
        write_prefix_index(data)
        print(sum(bool(w.get('wiki') or w.get('wikdict')) for w in words.values()), 'headwords,',
              sum(len(w.get('bases', [])) for w in words.values()), 'form links,', len(data), 'bytes')
        print(hashlib.sha256(data).hexdigest())


if __name__ == '__main__':
    main()
