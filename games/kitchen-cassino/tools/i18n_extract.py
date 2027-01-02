"""Collect every player-visible string into i18n/ui/en.json ({"English": "English"}).

Found in scripts/*.gd:
  - the literal of every I18n.t("...") call;
  - every string literal between "# i18n:begin" and "# i18n:end" (tables of names, reasons
    and notes), except dictionary keys;
  - the labels the shared statistics kit shows (scripts/telemetry/telemetry.gd).

Usage: python tools/i18n_extract.py           write en.json
       python tools/i18n_extract.py --check   fail if en.json is not what the scripts say
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
OUT = GAME / "i18n" / "ui" / "en.json"
LITERAL = r'"((?:[^"\\\n]|\\.)*)"'
CALL = re.compile(r"I18n\.t\(\s*" + LITERAL)
BLOCK = re.compile(r"^# i18n:begin$(.*?)^# i18n:end$", re.M | re.S)
IN_BLOCK = re.compile(LITERAL + r"(\s*:)?")
KIT = re.compile(r"^const (?:SWITCH_LABEL|SWITCH_DESCRIPTION|PRIVACY_LABEL) := " + LITERAL, re.M)


def unescape(text: str) -> str:
    return text.replace('\\"', '"').replace("\\n", "\n").replace("\\\\", "\\")


def collect() -> list[str]:
    found: dict[str, None] = {}
    for path in sorted((GAME / "scripts").glob("*.gd")):
        source = path.read_text(encoding="utf-8")
        hits = [(m.start(), m.group(1)) for m in CALL.finditer(source)]
        for block in BLOCK.finditer(source):
            for m in IN_BLOCK.finditer(block.group(1)):
                if not m.group(2):  # not a dictionary key
                    hits.append((block.start(1) + m.start(), m.group(1)))
        for _, text in sorted(hits):
            found.setdefault(unescape(text))
    kit = (GAME / "scripts" / "telemetry" / "telemetry.gd").read_text(encoding="utf-8")
    for m in KIT.finditer(kit):
        found.setdefault(unescape(m.group(1)))
    return [s for s in found if s.strip()]


def main() -> int:
    table = {s: s for s in collect()}
    text = json.dumps(table, ensure_ascii=False, indent=1) + "\n"
    if "--check" in sys.argv:
        if not OUT.exists() or OUT.read_text(encoding="utf-8") != text:
            print("en.json is out of date: run python tools/i18n_extract.py")
            return 1
        print(f"en.json is current: {len(table)} strings")
        return 0
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(text.encode("utf-8"))
    print(f"{OUT.relative_to(GAME).as_posix()}: {len(table)} strings")
    return 0


if __name__ == "__main__":
    sys.exit(main())
