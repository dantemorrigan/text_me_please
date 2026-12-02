#!/usr/bin/env python3
"""Checks that every Cyrillic string literal in scenes/ has an English entry in translations/terminal.en.po.

Keyword lists used by the input parser (dispatch_language.gd) and a few identifiers are exempt.
Exit code 1 if anything is missing."""
import re, sys
sys.path.insert(0, 'tools')
from l10n_scan import scan

EXEMPT_FILES = {'dispatch_language.gd', 'game_locale.gd', 'dispatch_directory.gd'}
EXEMPT_VALUES = {'Русский'}
po = open('translations/terminal.en.po', encoding='utf8').read()
have = set(re.findall(r'^msgid "((?:[^"\\]|\\.)*)"$', po, re.M))
missing = []
for item in scan():
    name = item['file'].split('/')[-1]
    if name in EXEMPT_FILES or item['value'] in EXEMPT_VALUES:
        continue
    if item['value'] not in have:
        missing.append(item)
for item in missing:
    print(f"{item['file']}:{item['line']}: {item['value'][:80]}")
print(f'{len(missing)} literal(s) without an English translation')
# Godot falls back to English when the current locale has no entry, so a Russian msgid that is only
# in terminal.en.po shows in English to Russian players. Every Russian msgid needs a Russian entry too.
ru_have = set()
for path in ('translations/terminal.ru.po', 'translations/story.ru.po'):
    ru_have |= set(re.findall(r'^msgid "((?:[^"\\]|\\.)*)"$', open(path, encoding='utf8').read(), re.M))
no_ru = sorted(m for m in have if re.search('[А-Яа-яЁё]', m) and m not in ru_have)
for value in no_ru:
    print(f'terminal.ru.po: no entry for {value[:80]}')
print(f'{len(no_ru)} Russian msgid(s) without a Russian entry (they would fall back to English)')
sys.exit(1 if missing or no_ru else 0)
