"""Chalk Sixty-Six: collect every string the game shows and keep i18n/ui/en.json in step.

English is the master and a key is the English text itself. A string counts as shown when
  - it is the argument of I18n.t("..."), I18n.k("...") or tr("..."),
  - it is the first text given to one of the screen builders (_say, _sub, _head, _button,
    _switch, Chalk.write, Chalk.mark, Chalk.chalk_button, Chalk.brass_button), or
  - it stands between the comment lines  #i18n>  and  #<i18n  (tables: card names, coach
    lines, hint reasons, help text, note banks).
The vendored kits are not scanned; the few strings they show are listed in KIT.

Usage: python tools/i18n_extract.py            report what is missing from en.json or unused
       python tools/i18n_extract.py --write    rewrite en.json, and give every other language
                                               file the keys it lacks (in English, to translate)
After --write run, from the repository root,  python tools/sync_foundry_telemetry.py chalk-sixty-six
(it fills in the statistics kit's three strings in every language), then tools/i18n_build.py.
Adding a language: add its code to LOCALES here and to LANGS in scripts/i18n.gd, run this with
--write, translate i18n/ui/<code>.json, then run tools/i18n_build.py.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
UI = GAME / "i18n" / "ui"
EN = UI / "en.json"
LOCALES = ["ar", "bg", "ca", "cs", "da", "de", "el", "es", "es_MX", "fi", "fr", "fr_CA", "he", "hi", "hr", "hu",
           "id", "it", "ja", "ko", "ms", "nb", "nl", "pl", "pt", "pt_BR", "ro", "ru", "sk", "sv", "th", "tr", "uk",
           "zh_Hans", "zh_Hant"]
KIT = [
    "Share anonymous usage statistics",
    "Sends anonymous counts of app opens and play time to our own server. Turn it off to stop sending and delete them from this device.",
    "Privacy policy",
]
STR = r'"((?:[^"\\]|\\.)*)"'
CALLS = [
    r"(?:\btr|I18n\.t|I18n\.k)\(\s*" + STR,
    r"else I18n\.[tk]\(\s*" + STR,
    r"\b_(?:say|sub|head|button|switch)\(\s*" + STR,
    r"Chalk\.(?:write|mark)\(\s*[A-Za-z_][\w.]*\s*,\s*" + STR,
    r"Chalk\.(?:chalk_button|brass_button|wood_button)\(\s*" + STR,
]
IDS = re.compile(r"^[a-z0-9_]+$")           # table keys such as "claim_me", not text
WORDS = {"hearts", "diamonds", "spades", "clubs", "you", "easy-going", "steady", "sharp", "trump", "lifted", "stayed"}


def unescape(s: str) -> str:
    return s.replace('\\"', '"').replace("\\n", "\n")


def is_text(s: str) -> bool:
    bare = re.sub(r"%0?\d*[ds]", "", s)
    return any(ch.isalpha() for ch in bare) and (s in WORDS or not IDS.match(s))


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        for pattern in CALLS:
            for m in re.finditer(pattern, text):
                s = unescape(m.group(1))
                if is_text(s):
                    out.setdefault(s)
        for block in re.findall(r"#i18n>(.*?)#<i18n", text, re.S):
            for line in block.splitlines():
                if line.strip().startswith("#"):
                    continue
                for s in re.findall(STR, line):
                    s = unescape(s)
                    if is_text(s):
                        out.setdefault(s)
    for s in KIT:
        out.setdefault(s)
    return list(out)


def main(argv: list[str]) -> int:
    table = json.loads(EN.read_text(encoding="utf-8")) if EN.exists() else {}
    want = used()
    missing = [s for s in want if s not in table]
    unused = [s for s in table if s not in want]
    print(f"{len(want)} strings in the scripts, {len(missing)} missing from en.json, {len(unused)} unused")
    for s in missing:
        print("missing:", s)
    for s in unused:
        print("unused:", s)
    if "--write" not in argv:
        return 1 if missing or unused else 0
    UI.mkdir(parents=True, exist_ok=True)
    english = {s: s for s in want}
    EN.write_text(json.dumps(english, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    for code in LOCALES:
        path = UI / f"{code}.json"
        old = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
        # The kit's own strings come translated from tools/sync_foundry_telemetry.py: no English stand-in.
        new = {s: old.get(s, s) for s in want if s in old or s not in KIT}
        path.write_text(json.dumps(new, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    print(f"wrote en.json and {len(LOCALES)} language files ({len(want)} strings each)")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
