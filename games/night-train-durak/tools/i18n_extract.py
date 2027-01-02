"""Night Train Durak: list every string the scripts show, and compare with i18n/ui/en.json.

A string is shown when it is the argument of tr("..."), I18n.t("...") or I18n.k("..."), or when
it stands between the comment lines  #i18n>  and  #<i18n  (the tables: coach lines, hint
reasons, help text, nudge banks). A key is the English text itself.

Usage: python tools/i18n_extract.py           report strings missing from en.json or unused
       python tools/i18n_extract.py --write   rewrite en.json (key = English), then copy it to
                                              every other language file that lacks a key
Strings the vendored kits show (sound, vibration, text size, contrast, statistics) are listed
in KIT because their scripts are not scanned.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
EN = UI / "en.json"
LOCALES = ["ar", "bg", "ca", "cs", "da", "de", "el", "es", "es_MX", "fi", "fr", "fr_CA", "he", "hi", "hr", "hu", "id",
           "it", "ja", "ko", "ms", "nb", "nl", "pl", "pt", "pt_BR", "ro", "ru", "sk", "sv", "th", "tr", "uk",
           "zh_Hans", "zh_Hant"]
KIT = [
    "Sound", "Vibration", "Larger text", "High contrast",
    "Makes all text a quarter larger.",
    "Uses the strongest text colours for easier reading.",
    "Plays soft sounds for taps, mistakes and solved boards.",
    "Gives a light vibration for taps, mistakes and solved boards.",
    "Share anonymous usage statistics",
    "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device.",
    "Privacy policy",
]
STR = r'"((?:[^"\\]|\\.)*)"'
SKIP = re.compile(r"^([a-z_]+|\d+)$")  # ids and bare numbers inside the tables, not text
WORDS = {"clubs", "diamonds", "hearts", "spades"}  # one-word texts that look like ids


def unescape(s: str) -> str:
    return s.replace('\\"', '"').replace("\\n", "\n")


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        for m in re.finditer(r"(?:\btr|I18n\.t|I18n\.k)\(\s*" + STR, text):
            out.setdefault(unescape(m.group(1)))
        for m in re.finditer(r"(?:\btr|I18n\.t|I18n\.k)\(\s*" + STR + r" if [^\n]*? else " + STR, text):
            out.setdefault(unescape(m.group(2)))
        for m in re.finditer(r"else \(?(?:tr|I18n\.t)\(" + STR, text):
            out.setdefault(unescape(m.group(1)))
        for block in re.findall(r"#i18n>(.*?)#<i18n", text, re.S):
            for line in block.splitlines():
                if line.strip().startswith("#"):
                    continue
                for s in re.findall(STR, line):
                    s = unescape(s)
                    if s and (s in WORDS or not SKIP.match(s)):
                        out.setdefault(s)
    for s in KIT:
        out.setdefault(s)
    return list(out)


def main(argv: list[str]) -> int:
    table = json.loads(EN.read_text(encoding="utf-8")) if EN.exists() else {}
    want = used()
    missing = [s for s in want if s not in table]
    unused = [s for s in table if s not in want]
    print(f"{len(want)} strings in scripts, {len(missing)} missing from en.json, {len(unused)} unused")
    for s in missing:
        print("missing:", s)
    for s in unused:
        print("unused:", s)
    if "--write" in argv:
        table = {s: table.get(s, s) for s in want}
        UI.mkdir(parents=True, exist_ok=True)
        EN.write_text(json.dumps(table, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        for code in LOCALES:
            path = UI / f"{code}.json"
            old = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
            # A language that has no translation of a string yet carries the English one.
            path.write_text(json.dumps({s: old.get(s, table[s]) for s in want}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print("wrote", EN, "and", len(LOCALES), "language files")
        return 0
    return 1 if missing or unused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
