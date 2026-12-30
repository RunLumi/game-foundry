#!/usr/bin/env python3
"""Make the 60 small knots in scripts/problems.gd (six chapters of ten, 5x5 board).

tools/knots.c finds candidates: random positions, solved, then shrunk until no piece is spare.
This script picks ten for each chapter: few pieces, first moves and king squares that vary,
no near twins (mirrored ones included), easier ones first. Same seed, same list; nothing comes
from a book, a site or an app. tools/verify_problems.py proves the result with separate code.

Usage (from the game folder; needs a C compiler):
    python3 tools/make_problems.py            # print the choice
    python3 tools/make_problems.py --write    # replace the block in scripts/problems.gd
"""
from __future__ import annotations

import re
import subprocess
import sys
import tempfile
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
TARGET = GAME / "scripts" / "problems.gd"
BEGIN, END = "# BEGIN GENERATED PROBLEMS (tools/make_problems.py)", "# END GENERATED PROBLEMS"
NAMES = ["First fittings", "From the pocket", "Turned over", "Two moves", "Give one up", "Three moves"]
MOVES = [1, 1, 1, 2, 2, 3]
TRIES = [300_000, 300_000, 2_000_000, 300_000, 900_000, 400_000]
SEED = 1
KING = 8 | 16
TURN = 1 << 14
PER = 10
MAX_SAME_FIRST = [3, 3, 4, 3, 3, 3]  # of the ten knots in each chapter
MAX_SAME_KING = [3, 3, 4, 3, 3, 3]
MIN_APART = 4  # squares and pocket counts that differ from every other knot
KNOT0 = ([0, 0, KING, 0, 0] + [0] * 7 + [1] + [0] * 12, [0, 0, 0, 0, 1, 0, 0], [0] * 7, 7 | (81 + 5) << 7, 0)


def mirrored(board: list[int]) -> list[int]:
    return [board[r * 5 + 4 - c] for r in range(5) for c in range(5)]


def apart(a: tuple, b: tuple) -> int:
    pockets = sum(x != y for x, y in zip(a[1] + a[2], b[1] + b[2]))
    return pockets + min(sum(x != y for x, y in zip(k, b[0])) for k in (a[0], mirrored(a[0])))


def first_kind(k: tuple) -> tuple:
    origin = k[3] >> 7 & 127
    return ("drop", origin - 81) if origin > 80 else (k[0][origin], bool(k[3] & TURN))


def clutter(k: tuple) -> float:
    """Low is good: few pieces, few pieces that start turned over."""
    on = [v for v in k[0] if v]
    return len(on) + sum(k[1]) + sum(k[2]) + 1.5 * sum((v & 15) > 8 for v in on)


def candidates(binary: str, chapter: int) -> list[tuple]:
    out = subprocess.run([binary, str(chapter), str(SEED), str(TRIES[chapter])], capture_output=True, text=True, check=True).stdout
    found = {}
    for line in out.splitlines():
        v = [int(x) for x in line.split()]
        k = (v[:25], v[25:32], v[32:39], v[39], v[40])
        found[min(tuple(k[0]), tuple(mirrored(k[0]))) + tuple(k[1]) + tuple(k[2])] = k
    return sorted(found.values(), key=lambda k: (clutter(k), k))


def fits(k: tuple, chosen: list[tuple], every: list[tuple], chapter: int) -> bool:
    if any(apart(k, other) < MIN_APART for other in every):
        return False
    if Counter(map(first_kind, chosen))[first_kind(k)] >= MAX_SAME_FIRST[chapter]:
        return False
    if Counter(c[0].index(KING) for c in chosen)[k[0].index(KING)] >= MAX_SAME_KING[chapter]:
        return False
    # Chapter 2 is about the choice: at least three where not turning over is right.
    return chapter != 2 or not k[3] & TURN or sum(bool(c[3] & TURN) for c in chosen) < 6


def pick(pool: list[tuple], every: list[tuple], chapter: int) -> list[tuple]:
    """Ten knots, two from each fifth of the difficulty range, the least cluttered that fit."""
    chosen = [KNOT0] if chapter == 0 else []
    keep = [k for k in pool if clutter(k) <= 6 + 1.5 * chapter] or pool
    levels = sorted(k[4] for k in keep)
    edges = [levels[min(len(levels) - 1, int(len(levels) * (0.05 + 0.18 * i)))] for i in range(6)]
    if chapter == 0:
        edges = [levels[int(len(levels) * 0.1 * i)] for i in range(6)]
    for step in range(5):
        want = 2 * (step + 1)
        for k in keep:
            if len(chosen) >= want:
                break
            if edges[step] <= k[4] <= edges[step + 1] and fits(k, chosen, every + chosen, chapter):
                chosen.append(k)
    for k in pool:
        if len(chosen) < PER and fits(k, chosen, every + chosen, chapter):
            chosen.append(k)
    if len(chosen) < PER:
        raise SystemExit(f"chapter {chapter}: only {len(chosen)} of {PER}; raise TRIES")
    return chosen[:1] + sorted(chosen[1:], key=lambda k: k[4]) if chapter == 0 else sorted(chosen, key=lambda k: k[4])


def main() -> None:
    with tempfile.TemporaryDirectory() as tmp:
        binary = f"{tmp}/knots"
        subprocess.run(["cc", "-O3", "-o", binary, str(GAME / "tools" / "knots.c")], check=True)
        with ThreadPoolExecutor(6) as pool:
            pools = list(pool.map(lambda ch: candidates(binary, ch), range(6)))
    every: list[tuple] = []
    lines = [BEGIN, "const LIST := ["]
    for ch, found in enumerate(pools):
        chosen = pick(found, every, ch)
        every += chosen
        print(f"chapter {ch}: {len(found)} candidates; first moves {dict(Counter(map(first_kind, chosen)))}")
        for k in chosen:
            lines.append('\t{"chapter": %d, "board": %s, "hand": %s, "their": %s, "n": %d, "first": %d},  # %02d %s'
                         % (ch, k[0], [0] + k[1], [0] + k[2], MOVES[ch], k[3], len(lines) - 2, NAMES[ch]))
    block = "\n".join(lines + ["]", END])
    if "--write" in sys.argv:
        text = TARGET.read_text(encoding="utf-8")
        new, n = re.subn(re.escape(BEGIN) + ".*?" + re.escape(END), lambda _: block, text, flags=re.S)
        if n != 1:
            raise SystemExit("markers not found in problems.gd")
        TARGET.write_text(new, encoding="utf-8")
    else:
        print(block)


if __name__ == "__main__":
    main()
