#!/usr/bin/env python3
"""Builds games/daily-fill-in/content/<set>.json: the papers of Daily Fill-In 1.1 and later.

    python3 tools/levelgen/fill_in_papers.py            # make all sets
    python3 tools/levelgen/fill_in_papers.py --verify   # check what is there, with a second, plain solver

Sets: num (numbers) and one for each word list in fill_in_words/. Every set has books of four sizes, easiest first,
and a year of daily papers from a Monday on: small, small, medium, medium, medium, large, large.
fill_in_papers.cpp makes and grades the papers; this file chooses, orders and checks them.
"""
from __future__ import annotations

import concurrent.futures
import json
import subprocess
import sys
import tempfile
from collections import Counter
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
WORDS = HERE / "fill_in_words"
OUT = ROOT / "games/daily-fill-in/content"
BOOKS = {5: 24, 7: 40, 9: 60, 11: 50}
WEEK = [7, 7, 9, 9, 9, 11, 11]
WEEKS = 52
MORE = 1.6  # made for each paper kept, so that the easiest and the hardest can be chosen for the books
SETS = ["num", "en", "es", "fr", "de", "it", "pt"]


def slots(grid: str, n: int) -> list[list[int]]:
    out = []
    lines = [[r * n + c for c in range(n)] for r in range(n)] + [[r * n + c for r in range(n)] for c in range(n)]
    for line in lines:
        run: list[int] = []
        for p in line + [-1]:
            if p >= 0 and grid[p] != "#":
                run.append(p)
                continue
            if len(run) >= 3:
                out.append(run)
            run = []
    return out


def answers(grid: str, n: int, starter: int, cap: int = 2) -> int:
    """How many ways there are to put the list into the grid. Plain search, knows nothing of the game's reasons."""
    places = slots(grid, n)
    bank = ["".join(grid[p] for p in s) for s in places]
    cells: dict[int, str] = dict(zip(places[starter], bank[starter]))
    free, left = set(range(len(places))) - {starter}, set(range(len(bank))) - {starter}

    def go() -> int:
        if not free:
            return 1
        best, options = -1, []
        for i in free:
            fit = [w for w in left if len(bank[w]) == len(places[i])
                   and all(cells.get(p, ch) == ch for p, ch in zip(places[i], bank[w]))]
            if best < 0 or len(fit) < len(options):
                best, options = i, fit
        free.discard(best)
        found = 0
        for w in options:
            new = [p for p in places[best] if p not in cells]
            cells.update(zip(places[best], bank[w]))
            left.discard(w)
            found += go()
            left.add(w)
            for p in new:
                del cells[p]
            if found >= cap:
                break
        free.add(best)
        return found

    return go()


def make(name: str, tool: str) -> str:
    source = "numbers" if name == "num" else str(WORDS / f"{name}.txt")
    need = {n: BOOKS[n] + WEEK.count(n) * WEEKS for n in BOOKS}
    sizes = [f"{n}:{int(k * MORE)}" for n, k in need.items()]
    run = subprocess.run([tool, source, str(2027 + SETS.index(name)), *sizes], capture_output=True, text=True, encoding="utf-8", check=True)
    made: dict[int, list] = {n: [] for n in BOOKS}
    for line in run.stdout.split("\n"):
        if line:
            n, cost, a, b, c, starter, grid = line.split()
            made[int(n)].append((float(cost) + 3 * int(c) + int(b), int(starter), grid))
    books, spare = {}, {}
    for n, papers in made.items():
        papers.sort()
        # A book goes evenly from the easiest to the hardest; the days take from the rest.
        at = {round(i * (len(papers) - 1) / (BOOKS[n] - 1)) for i in range(BOOKS[n])}
        books[str(n)] = [[papers[i][2], papers[i][1]] for i in sorted(at)]
        rest = [p for i, p in enumerate(papers) if i not in at]
        spare[n] = rest[:: max(1, len(rest) // max(1, need[n] - BOOKS[n]))]
    # Days: step through the spare papers so that one week is not like the next.
    days = []
    turn = Counter()
    for _ in range(WEEKS):
        for n in WEEK:
            k = (turn[n] * 37) % len(spare[n])
            while spare[n][k] is None:
                k = (k + 1) % len(spare[n])
            days.append([spare[n][k][2], spare[n][k][1]])
            spare[n][k] = None
            turn[n] += 1
    OUT.mkdir(parents=True, exist_ok=True)
    (OUT / f"{name}.json").write_text(json.dumps({"books": books, "days": days}, separators=(",", ":")) + "\n", encoding="utf-8")
    return f"{name}: " + run.stderr.strip().replace("\n", "; ")


def verify(name: str) -> tuple[str, int, list[str]]:
    data = json.loads((OUT / f"{name}.json").read_text(encoding="utf-8"))
    bad, seen, count = [], set(), 0
    known = None if name == "num" else set((WORDS / f"{name}.txt").read_text(encoding="utf-8").split())
    groups = [(f"{n}/{i}", int(n), p) for n, b in data["books"].items() for i, p in enumerate(b)]
    groups += [(f"day {i}", WEEK[i % 7], p) for i, p in enumerate(data["days"])]
    if {int(n): len(b) for n, b in data["books"].items()} != BOOKS or len(data["days"]) != 7 * WEEKS:
        bad.append("wrong number of papers")
    for where, n, (grid, starter) in groups:
        count += 1
        places = slots(grid, n)
        bank = ["".join(grid[p] for p in s) for s in places]
        if len(grid) != n * n or grid in seen or len(set(bank)) != len(bank) or not 0 <= starter < len(bank):
            bad.append(f"{where}: malformed or twice")
        elif known is not None and not set(bank) <= known:
            bad.append(f"{where}: not in the word list: {set(bank) - known}")
        elif name == "num" and any(w[0] == "0" for w in bank):
            bad.append(f"{where}: a number begins with 0")
        elif answers(grid, n, starter) != 1:
            bad.append(f"{where}: not exactly one answer")
        seen.add(grid)
    return name, count, bad


def check_apart(name: str) -> subprocess.CompletedProcess:
    return subprocess.run([sys.executable, __file__, "--verify", "--here", name], capture_output=True, text=True, encoding="utf-8")


def main(argv: list[str]) -> int:
    names = [a for a in argv if not a.startswith("-")] or SETS
    if "--here" in argv:
        name, count, bad = verify(names[0])
        print(f"{name}: {count} papers checked, {len(bad)} wrong", *bad[:5], sep="\n  ")
        return 1 if bad else 0
    with concurrent.futures.ThreadPoolExecutor(4) as pool:  # each job is a process of its own
        if "--verify" not in argv:
            with tempfile.TemporaryDirectory() as tmp:
                tool = str(Path(tmp) / "fill_in_papers")
                subprocess.run(["c++", "-O2", "-std=c++17", str(HERE / "fill_in_papers.cpp"), "-o", tool], check=True)
                for line in pool.map(make, names, [tool] * len(names)):
                    print(line)
        runs = list(pool.map(check_apart, names))
    for run in runs:
        print((run.stdout + run.stderr).rstrip())
    return 1 if any(run.returncode for run in runs) else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
