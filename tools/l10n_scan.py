#!/usr/bin/env python3
"""Lists Cyrillic string literals in GDScript/tscn sources outside tr().

Usage: tools/l10n_scan.py [--json out.json] [--check]
--check exits 1 if any Cyrillic literal that is not wrapped in tr(...) and is not in
translations/en_source_ok.txt remains (used to prove EN mode has no Russian left)."""
import json, os, re, sys

CYR = re.compile('[А-Яа-яЁё]')
ROOTS = ['scenes']


def literals(src):
    """Yield (start, end, value, line) for each double-quoted literal, skipping comments."""
    i, n, line = 0, len(src), 1
    while i < n:
        c = src[i]
        if c == '\n':
            line += 1
        elif c == '#':
            while i < n and src[i] != '\n':
                i += 1
            continue
        elif c == '"':
            if src.startswith('"""', i):
                j = src.find('"""', i + 3)
                j = n if j < 0 else j + 3
                line += src.count('\n', i, j)
                yield i, j, src[i + 3:j - 3], line
                i = j
                continue
            j = i + 1
            while j < n and src[j] != '"':
                j += 2 if src[j] == '\\' else 1
            yield i, j + 1, src[i + 1:j], line
            i = j + 1
            continue
        i += 1


def scan():
    out = []
    for root in ROOTS:
        for d, _, files in os.walk(root):
            for f in sorted(files):
                if not f.endswith(('.gd', '.tscn')):
                    continue
                p = os.path.join(d, f)
                src = open(p, encoding='utf8').read()
                for s, e, v, line in literals(src):
                    if CYR.search(v):
                        wrapped = src[max(0, s - 5):s].endswith(('tr(', 'tr_n('))
                        out.append({'file': p, 'start': s, 'end': e, 'value': v, 'line': line, 'wrapped': wrapped})
    return out


if __name__ == '__main__':
    items = scan()
    if '--json' in sys.argv:
        json.dump(items, open(sys.argv[sys.argv.index('--json') + 1], 'w', encoding='utf8'), ensure_ascii=False)
    todo = [x for x in items if not x['wrapped']]
    print(f'{len(items)} Cyrillic literals, {len(todo)} not wrapped in tr()')
    if '--check' in sys.argv and todo:
        for x in todo[:50]:
            print(f"{x['file']}:{x['line']}: {x['value'][:70]}")
        sys.exit(1)
