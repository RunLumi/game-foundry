#!/usr/bin/env python3
"""Akari Evening boards 101 to 150: 7x7 lanes where some houses carry no number.

Deterministic. Every board is solved from empty by the named reasons of akari_logic.py, never by
"follow" (trying a lamp and seeing it fail), and an independent search finds exactly one solution.
Boards 1 to 100 stay as akari-evening.py wrote them; this file writes level_late.gd beside them.

New ideas: blank (a house without a number) on 102, blank_four on 114, blank_most on 126 (more
houses without a number than with one), blank_five on 138 (at most five numbers). Breathers are
108, 117, 126, 135 and 144, as in the rest of the plan (every ninth board).

Usage: python3 tools/levelgen/akari_late.py [--write]
"""
from __future__ import annotations

import importlib.util
import multiprocessing
import random
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import akari_logic as logic  # noqa: E402

_spec = importlib.util.spec_from_file_location("akari_base", HERE / "akari-evening.py")
base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(base)

OUT = base.ROOT / "games" / "akari-evening" / "scripts" / "level_late.gd"
SEED, FIRST, LAST, N, POOL = 20261231, 101, 150, 7, 10
INTRO = {102: "blank", 114: "blank_four", 126: "blank_most", 138: "blank_five"}
BATCH, WORKERS = 96, 6
BLANK = -1


def late_tags(walls: dict[int, int]) -> set[str]:
    blanks = sum(v == BLANK for v in walls.values())
    numbers = len(walls) - blanks
    rules = {"blank": blanks >= 1, "blank_four": blanks >= 4,
             "blank_most": blanks > numbers, "blank_five": blanks >= 1 and numbers <= 5}
    return {tag for tag, on in rules.items() if on}


def solutions(walls: dict[int, int], limit: int = 2) -> list[list[int]]:
    """Independent of the reasons: always lights the darkest square next, every way there is."""
    cells = [p for p in range(N * N) if p not in walls]
    sees = {p: [p] + base.rays(p, N, walls) for p in cells}
    sides = {w: [q for q in base.neighbors(w, N) if q not in walls] for w in walls if walls[w] >= 0}
    found: list[list[int]] = []

    def go(lamps: frozenset, banned: frozenset) -> None:
        if len(found) >= limit:
            return
        for w, near in sides.items():
            have = sum(q in lamps for q in near)
            if have > walls[w] or have + sum(q not in lamps and q not in banned for q in near) < walls[w]:
                return
        dark = [p for p in cells if not any(q in lamps for q in sees[p])]
        if not dark:
            if all(sum(q in lamps for q in near) == walls[w] for w, near in sides.items()):
                found.append(sorted(lamps))
            return
        options = min(([q for q in sees[p] if q not in banned] for p in dark), key=len)
        shut = banned
        for q in options:
            go(lamps | {q}, shut | set(sees[q]) - {q})
            shut = shut | {q}

    go(frozenset(), frozenset())
    return found


def candidate(rng: random.Random, want: set[str], allowed: set[str]) -> tuple | None:
    """A random lane; numbers come off while the reasons still solve it."""
    density = rng.uniform(0.16, 0.30)
    houses = {p for p in range(N * N) if rng.random() < density}
    if len(houses) < 6:
        return None
    cells = [p for p in range(N * N) if p not in houses]
    lamps: set[int] = set()
    lit: set[int] = set()
    for p in rng.sample(cells, len(cells)):
        if p not in lit:
            lamps.add(p)
            lit |= {p, *base.rays(p, N, houses)}
    walls = {w: sum(q in lamps for q in base.neighbors(w, N)) for w in houses}

    def works(trial: dict[int, int]) -> list[str] | None:
        ok, used = logic.Logic(N, trial, base).trace()
        return used if ok and "follow" not in used else None

    used = works(walls)
    if used is None:
        return None
    for w in rng.sample(sorted(houses), len(houses)):
        trial = {**walls, w: BLANK}
        if late_tags(trial) - allowed:
            continue
        more = works(trial)
        if more is not None:
            walls, used = trial, more
    if not want <= late_tags(walls):
        return None
    hard = 3 * used.count("short") + 4 * used.count("cut") + used.count("only")
    return walls, sorted(lamps), hard


def score(walls: dict[int, int], lamps: list[int]) -> int:
    ideas = base.tags_of(N, walls, lamps) | late_tags(walls)
    return base.difficulty_score(N, walls, lamps, ideas)


def attempt(job: tuple) -> tuple | None:
    """One seeded try, so the result does not depend on how many workers run."""
    number, k, want, allowed = job
    return candidate(random.Random(f"{SEED}-{number}-{k}"), set(want), set(allowed))


def tries(workers, number: int, want: set[str], allowed: set[str]):
    k = 0
    while True:
        jobs = [(number, i, sorted(want), sorted(allowed)) for i in range(k, k + BATCH)]
        yield from workers.map(attempt, jobs, chunksize=4)
        k += BATCH


def build(workers) -> list[dict]:
    seen: set = set()
    boards: list[dict] = []
    scores = [0] * (FIRST - 1)
    for number in range(FIRST, LAST + 1):
        allowed = {tag for start, tag in INTRO.items() if start <= number}
        want = {tag for start, tag in INTRO.items() if start <= number <= start + 2}
        rest = number % 9 == 0
        easy = rest or number in INTRO
        pool = []
        for made in tries(workers, number, want, allowed):
            if len(pool) == POOL:
                break
            if made is None or base.canonical(N, made[0]) in seen:
                continue
            points = score(made[0], made[1])
            before = scores[-4:]
            if rest and points * 4 >= sum(before) - 4:
                continue
            if number % 9 == 1 and number > FIRST and points <= scores[-1]:
                continue
            pool.append((made[2], points, made))
        hard, points, (walls, lamps, _) = (min if easy else max)(pool, key=lambda x: (x[0], x[1]))
        if solutions(walls) != [lamps]:
            raise SystemExit(f"board {number}: the independent search disagrees")
        seen.add(base.canonical(N, walls))
        scores.append(points)
        boards.append({"number": number, "walls": sorted(walls.items()), "lamps": lamps})
        blanks = sum(v == BLANK for v in walls.values())
        print(f"{number} houses {len(walls)} without number {blanks} lamps {len(lamps)} "
              f"score {points} effort {hard}{' rest' if rest else ''}", flush=True)
    return boards


def main() -> None:
    with multiprocessing.Pool(WORKERS) as workers:
        boards = build(workers)
    if "--write" in sys.argv:
        rows = ",\n".join('{"name":"Lane %d","size":%d,"walls":[%s],"lamps":[%s]}' % (
            b["number"], N, ",".join(f"[{p},{v}]" for p, v in b["walls"]), ",".join(map(str, b["lamps"])))
            for b in boards)
        OUT.write_text("extends RefCounted\n"
                       "## Boards 101 to 150, 7x7. A house with -1 carries no number. Written by\n"
                       "## tools/levelgen/akari_late.py --write (deterministic); do not edit by hand.\n"
                       f"const FIXTURES:Array=[\n{rows}\n]\n", encoding="utf-8")
        print(f"wrote {OUT}")


if __name__ == "__main__":
    main()
