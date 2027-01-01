"""Every Field Once: list every string the scripts show, and compare with i18n/ui/en.json.

Usage: python3 tools/i18n_extract.py           report strings missing from en.json or unused
       python3 tools/i18n_extract.py --write   add the missing ones to en.json (key = English)
Strings the vendored kits show (sound, vibration, text size, contrast, statistics) are listed
in KIT because their scripts are not scanned.
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
EN = GAME / "i18n" / "ui" / "en.json"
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


def used() -> list[str]:
    out: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        text = path.read_text(encoding="utf-8")
        for pattern in (r"I18n\.t\(\s*" + STR, r"\bheading\(v, " + STR, r'\bpage\("[A-Za-z]+", ' + STR,
                        r'\bswitch_row\(v, "[A-Za-z]+", ' + STR, r'\bicon\(host, "\w+", ' + STR):
            for m in re.finditer(pattern, text):
                out.setdefault(m.group(1))
        # Both words of a choice: I18n.t("A") if yes else I18n.t("B") is caught above; I18n.t("A" if yes else "B") here.
        for m in re.finditer(r"I18n\.t\(\s*" + STR + r" if [^\n]*? else " + STR + r"\)", text):
            out.setdefault(m.group(2))
        if path.name in ("clerk.gd", "guide_page.gd"):  # their sentences are constants
            for m in re.finditer(r"^const \w+ := " + STR + r"$", text, re.M):
                out.setdefault(m.group(1))
        if path.name == "clerk.gd":  # one sentence for each reason of rules.gd
            for m in re.finditer(r"^\t\d+: " + STR + r",$", text, re.M):
                out.setdefault(m.group(1))
        if path.name == "parish.gd":  # the names of the parishes
            for line in re.findall(r"^const PARISHES := \[(.*)\]", text, re.M):
                for m in re.finditer(STR, line):
                    out.setdefault(m.group(1))
        if path.name in ("guide_page.gd", "nudges.gd"):  # steps, key, reasons, notes and nudge lines are lists
            for pattern in (r'^\t\["\w+", ' + STR + r"\],$", r"^\t" + STR + r",$"):
                for m in re.finditer(pattern, text, re.M):
                    out.setdefault(m.group(1))
        for line in re.findall(r"^const \w+_TEXT := \{(.*)\}", text, re.M):
            for m in re.finditer(r": " + STR, line):
                out.setdefault(m.group(1))
    for s in KIT:
        out.setdefault(s)
    return [s for s in out if s != "\\n"]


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
        EN.write_text(json.dumps(table, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print("wrote", EN)
        return 0
    return 1 if missing or unused else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
