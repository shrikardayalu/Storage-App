#!/usr/bin/env python3
"""Every L("...") key in the app, checked against each translation.

    python3 Tools/l10n/strings.py keys          # every key, with where it's used
    python3 Tools/l10n/strings.py check         # fails on a missing, extra or broken translation
    python3 Tools/l10n/strings.py missing ko    # the keys ko.lproj still lacks, ready to fill in

Keys are the English text with {0}, {1}... where the interpolated values go, in
order. See StorageCore/Sources/StorageCore/Localization/Localized.swift.
"""
import glob, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
IOS = os.path.normpath(os.path.join(HERE, '..', '..'))
LPROJ = os.path.join(IOS, 'StorageApp', 'Localization')
SOURCES = ['StorageApp', os.path.join('StorageCore', 'Sources')]
FORMS = {'zero', 'one', 'two', 'few', 'many'}
ESCAPES = {'n': '\n', 't': '\t', '"': '"', '\\': '\\', "'": "'", '0': '\0'}


def literal(s, i):
    """s[i] is the opening quote. Returns (key, nested L() keys, index after the closing quote)."""
    key, nested, j, slot = '', [], i + 1, 0
    while True:
        c = s[j]
        if c == '\\':
            n = s[j + 1]
            if n == '(':
                depth, k = 1, j + 2
                start = k
                while depth:
                    if s[k] == '"':
                        _, inner, k = literal(s, k)
                        continue
                    depth += {'(': 1, ')': -1}.get(s[k], 0)
                    k += 1
                nested += scan(s[start:k - 1])
                key += '{%d}' % slot
                slot += 1
                j = k
            elif n == 'u':
                end = s.index('}', j)
                key += chr(int(s[j + 3:end], 16))
                j = end + 1
            else:
                key += ESCAPES[n]
                j += 2
        elif c == '"':
            return key, nested, j + 1
        else:
            key += c
            j += 1


def scan(s):
    """Keys of every L("...") in s, nested ones included."""
    found, i = [], 0
    while i < len(s):
        if s.startswith('//', i):
            i = s.find('\n', i)
            if i < 0:
                break
            continue
        if s.startswith('"', i):
            _, nested, i = literal(s, i)
            found += nested
            continue
        if s.startswith('L("', i) and (i == 0 or not (s[i - 1].isalnum() or s[i - 1] == '_')):
            key, nested, i = literal(s, i + 2)
            found.append(key)
            found += nested
            continue
        i += 1
    return found


def keys():
    out = {}
    for root in SOURCES:
        for path in sorted(glob.glob(os.path.join(IOS, root, '**', '*.swift'), recursive=True)):
            if path.endswith('Localized.swift'):
                continue
            text = open(path, encoding='utf8').read()
            for key in scan(text):
                out.setdefault(key, []).append(os.path.relpath(path, IOS).replace('\\', '/'))
    return out


def quote(text):
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"').replace('\n', '\\n') + '"'


def read_strings(path):
    text = open(path, encoding='utf8').read()
    text = re.sub(r'/\*.*?\*/', '', text, flags=re.S)
    pairs, seen = {}, []
    for m in re.finditer(r'"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', text):
        k, v = (re.sub(r'\\(.)', lambda e: ESCAPES.get(e.group(1), e.group(1)), x) for x in m.groups())
        if k in pairs:
            seen.append(k)
        pairs[k] = v
    leftover = re.sub(r'"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"\s*;', '', text)
    leftover = re.sub(r'//[^\n]*', '', leftover).strip()
    return pairs, seen, leftover


def languages():
    return sorted(os.path.basename(p)[:-6] for p in glob.glob(os.path.join(LPROJ, '*.lproj')) if not p.endswith('en.lproj'))


def check():
    all_keys, problems = keys(), []
    for lang in languages():
        path = os.path.join(LPROJ, lang + '.lproj', 'Localizable.strings')
        pairs, dupes, leftover = read_strings(path)
        if leftover:
            problems.append(f'{lang}: unreadable text in Localizable.strings: {leftover[:80]!r}')
        problems += [f'{lang}: "{k}" is there twice' for k in dupes]
        for key in all_keys:
            if key not in pairs:
                problems.append(f'{lang}: missing "{key}"')
        for k, v in pairs.items():
            base, _, form = k.partition('#')
            if base not in all_keys:
                problems.append(f'{lang}: "{k}" isn\'t used in the app any more')
                continue
            if form and form not in FORMS:
                problems.append(f'{lang}: "{k}" has an unknown plural form')
            need = set(re.findall(r'\{\d+\}', base))
            have = set(re.findall(r'\{\d+\}', v))
            if have - need:
                problems.append(f'{lang}: "{k}" uses {sorted(have - need)}, which the key doesn\'t have')
            # A plural form may spell its number out ("two items"); a plain value has to show them all.
            dropped = need - have
            if dropped and not form:
                problems.append(f'{lang}: "{k}" leaves out {sorted(dropped)}')
    print('\n'.join(problems) or f'All {len(all_keys)} keys translated in {", ".join(languages())}.')
    return 1 if problems else 0


if __name__ == '__main__':
    cmd = sys.argv[1] if len(sys.argv) > 1 else 'check'
    if cmd == 'keys':
        for k, where in keys().items():
            print(quote(k), '//', ', '.join(sorted(set(os.path.basename(w) for w in where))))
    elif cmd == 'missing':
        pairs, _, _ = read_strings(os.path.join(LPROJ, sys.argv[2] + '.lproj', 'Localizable.strings'))
        for k in keys():
            if k not in pairs:
                print(f'{quote(k)} = {quote(k)};')
    else:
        sys.exit(check())
