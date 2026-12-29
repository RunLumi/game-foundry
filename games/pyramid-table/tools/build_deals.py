#!/usr/bin/env python3
"""Writes scripts/winnable_deals.gd (deals 1-3000) and scripts/daily_deals.gd (10001 and up)
from the JSON files of tools/check_deals.gd.

  python3 tools/build_deals.py part*.json
"""
from __future__ import annotations

import json
import re
import sys
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
WON, LOST = 1, 2
CHECKED_TO = 3000
DAILY_FROM, DAILY_COUNT, DAILY_POSITIONS = 10001, 366, 1500


def table(name: str, deals: list[int], impossible: int = 0) -> str:
    path = SCRIPTS / name
    rows = "".join("\t" + ", ".join(map(str, deals[i:i + 12])) + ",\n" for i in range(0, len(deals), 12))
    text = path.read_text(encoding="utf-8")
    text = re.sub(r"const DEALS := \[\n.*?\]", lambda _: f"const DEALS := [\n{rows}]", text, flags=re.S)
    if impossible:
        text = re.sub(r"## \d+ of deals", f"## {len(deals)} of deals", text)
        text = re.sub(r"positions\. \d+ are", f"positions. {impossible} are", text)
    path.write_text(text, encoding="utf-8")
    return f"{name}: {len(deals)} deals"


def main(paths: list[str]) -> int:
    rows = sorted(row for p in paths for row in json.loads(Path(p).read_text(encoding="utf-8")))
    numbered = [r for r in rows if r[0] <= CHECKED_TO]
    if [r[0] for r in numbered] != list(range(1, CHECKED_TO + 1)):
        print(f"error: deals 1-{CHECKED_TO} must each be checked once", file=sys.stderr)
        return 1
    daily = [n for n, answer, positions in rows if n >= DAILY_FROM and answer == WON and positions <= DAILY_POSITIONS]
    if len(daily) < DAILY_COUNT:
        print(f"error: only {len(daily)} daily deals", file=sys.stderr)
        return 1
    print(table("winnable_deals.gd", [r[0] for r in numbered if r[1] == WON], sum(r[1] == LOST for r in numbered)))
    print(table("daily_deals.gd", daily[:DAILY_COUNT]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
