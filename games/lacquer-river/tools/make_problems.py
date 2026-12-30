#!/usr/bin/env python3
"""Make the 60 crossings in scripts/problems.gd (six chapters of ten, Xiangqi board).

tools/crossings.c finds candidates: random placements biased to natural starts and defenders,
every rule and chapter condition checked in C, no spare piece. Chapter 0 also has a template
for the first crossing (two rooks, a bare black general on row 0). This script compiles the C,
runs several seeds in parallel (at most six processes), then picks ten per chapter under the
variety criteria below, mirrors entries to balance left and right, and writes the LIST block.
Same seeds give the same list; nothing comes from a book, a site or an app.
tools/verify_problems.py proves the result with separate code, criteria included.

Criteria (per chapter unless stated): no side-0 piece on row 0, at most one in the palace area,
distinct starting squares; black general on row 0 in 6, on file 4 in 3, on row 1 or 2 in 1;
defenders (black advisor or elephant on a natural point) in 1, 2, 4, 5 every entry, two or more in
4 entries; chapter 0 and 3: 6 solutions move 4 points or more; chapters 4 and 5: two mating piece
kinds and 4 quiet first checks; solving pieces balanced left and right, at most 4 from the middle.

Usage (from the game folder; needs a C compiler):
    python3 tools/make_problems.py            # print the choice without writing
    python3 tools/make_problems.py --write    # replace the LIST block in scripts/problems.gd
"""
from __future__ import annotations

import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
SOURCE = GAME / "tools" / "crossings.c"
TARGET = GAME / "scripts" / "problems.gd"
BEGIN = "# BEGIN GENERATED PROBLEMS (tools/make_problems.py)"
END = "# END GENERATED PROBLEMS"
NAMES = ["First crossings", "Over the screen", "The horse's leg", "Face to face", "Two moves", "Three moves"]
MOVES = [1, 1, 1, 1, 2, 3]
SEEDS = [1, 2, 3]
SECONDS = 5
WORKERS = 6
MIN_APART = 4
BLACK_GENERAL = 1 | 16
TYPE_NAMES = {1: "general", 2: "advisor", 3: "elephant", 4: "horse", 5: "rook", 6: "cannon", 7: "soldier"}
ROW0_QUOTA, COL4_QUOTA, ROW12_QUOTA = 6, 3, 1
DEF1_QUOTA = {0: 5, 1: 10, 2: 10, 3: 3, 4: 10, 5: 10}
DEF2_QUOTA = 4
LONG_QUOTA = 6
QUIET_QUOTA = 4
MIDDLE_CAP = 4
TWO_CHECKS_QUOTA = 5  # chapters 4 and 5: half the entries have two or more other checks


def mirror(p: int) -> int:
    return (p // 9) * 9 + (8 - p % 9)


def canon(pieces: dict) -> tuple:
    return tuple(sorted(pieces.items()))


def mirrored(pieces: dict) -> tuple:
    return tuple(sorted((mirror(p), v) for p, v in pieces.items()))


def distance(a: dict, b: dict) -> int:
    straight = set(a.items()) ^ set(b.items())
    flipped = set(a.items()) ^ set(mirrored(b))
    return min(len(straight), len(flipped))


NATURAL_ADVISORS = {3, 5, 13, 21, 23}
NATURAL_ELEPHANTS = {2, 6, 18, 22, 26, 38, 42}


def parse(line: str) -> dict:
    v = [int(x) for x in line.split()]
    chapter, uniq, n, frm, to, count, others = v[:7]
    pieces = {v[7 + 2 * i]: v[8 + 2 * i] for i in range(count)}
    g = next(p for p, val in pieces.items() if val == BLACK_GENERAL)
    return {
        "chapter": chapter, "uniq": uniq, "n": n, "from": frm, "to": to, "pieces": pieces,
        "others": others,
        "general": g,
        "defenders": sum(1 for p, val in pieces.items() if (val == 2 | 16 and p in NATURAL_ADVISORS)
                         or (val == 3 | 16 and p in NATURAL_ELEPHANTS)),
        "kind": pieces[frm] & 15,
        "quiet": to not in pieces,
        "length": max(abs(frm % 9 - to % 9), abs(frm // 9 - to // 9)),
        "clutter": len(pieces),
        "ckey": canon(pieces),
        "fkey": min(frm, mirror(frm)),
    }


def run_all(binary: str) -> dict[int, dict]:
    def job(arg: tuple) -> str:
        chapter, seed = arg
        return subprocess.run([binary, str(chapter), str(seed), "1000000000", str(SECONDS)],
                              capture_output=True, text=True, check=True).stdout

    jobs = [(ch, seed) for ch in range(6) for seed in SEEDS]
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        outputs = list(pool.map(job, jobs))
    template = subprocess.run([binary, "template0"], capture_output=True, text=True, check=True).stdout
    pools: dict[int, dict] = {ch: {} for ch in range(6)}
    for text in outputs + [template]:
        for line in text.splitlines():
            cand = parse(line)
            key = min(canon(cand["pieces"]), mirrored(cand["pieces"]))
            pools[cand["chapter"]].setdefault(key, cand)
    return {ch: list(pool.values()) for ch, pool in pools.items()}


def valid_start(c: dict) -> bool:
    """Criterion 1 (starts) and 2 (natural defenders where required)."""
    side0 = [p for p, v in c["pieces"].items() if v >> 4 == 0]
    if any(p // 9 == 0 for p in side0):
        return False
    if sum(1 for p in side0 if 3 <= p % 9 <= 5 and p // 9 <= 2) > 1:
        return False
    if c["chapter"] in (1, 2, 4, 5) and c["defenders"] < 1:
        return False
    if c["others"] < 1:  # criterion 7: another legal check that does not work
        return False
    return True


def score(c: dict, counts: dict, types: set) -> int:
    ch = c["chapter"]
    g = c["general"]
    s = 0
    s += g // 9 == 0 and counts["row0"] < ROW0_QUOTA
    s += g % 9 == 4 and counts["col4"] < COL4_QUOTA
    s += g // 9 in (1, 2) and counts["row12"] < ROW12_QUOTA
    s += c["defenders"] >= 1 and counts["def1"] < DEF1_QUOTA[ch]
    s += c["defenders"] >= 2 and ch in (1, 2, 4, 5) and counts["def2"] < DEF2_QUOTA
    s += c["length"] >= 4 and ch in (0, 3) and counts["long"] < LONG_QUOTA
    s += c["quiet"] and ch in (4, 5) and counts["quiet"] < QUIET_QUOTA
    s += ch in (4, 5) and c["kind"] not in types and len(types) < 2
    s += ch in (4, 5) and c["others"] >= 2 and counts["two"] < TWO_CHECKS_QUOTA
    return s


def tally(counts: dict, types: set, c: dict) -> None:
    g = c["general"]
    counts["row0"] += g // 9 == 0
    counts["col4"] += g % 9 == 4
    counts["row12"] += g // 9 in (1, 2)
    counts["def1"] += c["defenders"] >= 1
    counts["def2"] += c["defenders"] >= 2
    counts["long"] += c["length"] >= 4
    counts["quiet"] += c["quiet"]
    types.add(c["kind"])
    counts["two"] += c["others"] >= 2


def is_template(c: dict) -> bool:
    """Chapter 0 first crossing: our rook from an outer file, row 5 or lower, slides up to row 0 and
    mates; our other rook holds row 1; black has only its general, on row 0 in files 3-5."""
    frm, to, pieces = c["from"], c["to"], c["pieces"]
    if to // 9 != 0 or frm % 9 != to % 9 or frm % 9 not in (0, 8) or frm // 9 < 5:
        return False
    if c["general"] // 9 != 0 or c["general"] % 9 not in (3, 4, 5):
        return False
    if sorted(pieces.values()) != sorted([1, 5, 5, BLACK_GENERAL]):
        return False
    return any(p // 9 == 1 for p, v in pieces.items() if v == 5 and p != frm)


def side_of(c: dict) -> str:
    f = c["from"] % 9
    return "M" if 3 <= f <= 5 else ("L" if f < 3 else "R")


def choose(pools: dict[int, list[dict]]) -> list[dict]:
    chosen_all: list[dict] = []
    per_chapter: dict[int, list[dict]] = {}
    for ch in range(6):
        pool = sorted((c for c in pools[ch] if valid_start(c)), key=lambda c: (c["clutter"], c["ckey"]))[:6000]
        picked: list[dict] = []
        counts = {"row0": 0, "col4": 0, "row12": 0, "def1": 0, "def2": 0, "long": 0, "quiet": 0, "two": 0}
        types: set = set()
        froms: set = set()  # solving squares, up to mirror
        to_count: dict = {}
        g_count: dict = {}
        middles = 0
        if ch == 0:
            first = [c for c in pool if is_template(c)]
            if not first:
                raise SystemExit("no chapter 0 template crossing qualifies")
            first.sort(key=lambda c: (c["clutter"], canon(c["pieces"])))
            choice = first[0]
            picked.append(choice)
            chosen_all.append(choice)
            tally(counts, types, choice)
            froms.add(choice["fkey"])
            to_count[choice["to"]] = 1
            g_count[choice["general"]] = 1
            pool = [c for c in pool if c is not choice]
        while len(picked) < 10:
            pool.sort(key=lambda c: (-score(c, counts, types), c["clutter"], c["ckey"]))
            pick = None
            for c in pool:
                if c["fkey"] in froms or to_count.get(c["to"], 0) >= 3 or g_count.get(c["general"], 0) >= 4:
                    continue
                if 3 <= c["from"] % 9 <= 5 and middles >= MIDDLE_CAP:
                    continue
                if any(distance(c["pieces"], o["pieces"]) < MIN_APART for o in chosen_all):
                    continue
                pick = c
                break
            if pick is None:
                raise SystemExit(f"chapter {ch}: only {len(picked)} crossings fit the criteria")
            pool.remove(pick)
            picked.append(pick)
            chosen_all.append(pick)
            tally(counts, types, pick)
            froms.add(pick["fkey"])
            to_count[pick["to"]] = to_count.get(pick["to"], 0) + 1
            g_count[pick["general"]] = g_count.get(pick["general"], 0) + 1
            middles += 3 <= pick["from"] % 9 <= 5
        per_chapter[ch] = picked
    return chosen_all, per_chapter


def flip(c: dict) -> dict:
    out = dict(c)
    out["pieces"] = {mirror(p): v for p, v in c["pieces"].items()}
    out["from"], out["to"], out["general"] = mirror(c["from"]), mirror(c["to"]), mirror(c["general"])
    return out


def balance(per_chapter: dict[int, list[dict]]) -> dict[int, list[dict]]:
    """Mirror entries so the left and right solvers come out in equal parts (the first crossing stays)."""
    left = right = 0
    for ch in range(6):
        for i, c in enumerate(per_chapter[ch]):
            if (ch == 0 and i == 0) or side_of(c) == "M":
                continue
            want = "L" if left <= right else "R"
            if side_of(c) != want:
                c = flip(c)
                per_chapter[ch][i] = c
            if side_of(c) == "L":
                left += 1
            else:
                right += 1
    return per_chapter


def order(per_chapter: dict[int, list[dict]]) -> list[dict]:
    out = []
    for ch in range(6):
        picked = per_chapter[ch]
        first = picked[0] if ch == 0 else None
        rest = picked[1:] if ch == 0 else picked
        rest.sort(key=lambda c: (c["clutter"], canon(c["pieces"])))
        out += ([first] if first else []) + rest
    return out


def block(chosen: list[dict]) -> str:
    lines = [BEGIN, "const LIST := ["]
    for idx, c in enumerate(chosen):
        ch = c["chapter"]
        flat = []
        for p in sorted(c["pieces"]):
            flat += [p, c["pieces"][p]]
        frm, to = c["from"], c["to"]
        move = f"{TYPE_NAMES[c['pieces'][frm] & 15]} {frm % 9},{frm // 9} to {to % 9},{to // 9}"
        lines.append(f'\t{{"chapter": {ch}, "at": {flat}, "n": {MOVES[ch]}}},  # {idx:02d} {NAMES[ch]}: {move}')
    lines += ["]", END]
    return "\n".join(lines)


def main() -> int:
    write = "--write" in sys.argv
    with tempfile.TemporaryDirectory() as tmp:
        binary = str(Path(tmp) / "crossings")
        subprocess.run(["cc", "-O2", "-o", binary, str(SOURCE)], check=True)
        pools = run_all(binary)
    chosen_all, per_chapter = choose(pools)
    per_chapter = balance(per_chapter)
    chosen = order(per_chapter)
    if len(chosen) != 60:
        raise SystemExit(f"expected 60 crossings, got {len(chosen)}")
    text = block(chosen)
    if write:
        src = TARGET.read_text(encoding="utf-8")
        pattern = re.compile(re.escape(BEGIN) + r".*?" + re.escape(END), re.S)
        if not pattern.search(src):
            raise SystemExit("markers not found in scripts/problems.gd")
        TARGET.write_text(pattern.sub(lambda _m: text, src), encoding="utf-8")
        print(f"wrote 60 crossings to {TARGET}")
    else:
        print(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
