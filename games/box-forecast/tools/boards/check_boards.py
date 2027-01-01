#!/usr/bin/env python3
"""Independent checker for content/boards.json (does not import make_boards.py).

Difficulty is recomputed by plain recursion over explicit plate lists and
combinations (no memo, no bitmasks). Exit status 1 on any problem.

Run: python3 tools/boards/check_boards.py
"""

from __future__ import annotations

import json
import statistics
import sys
from fractions import Fraction
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BOARDS = ROOT / "content" / "boards.json"

EXPECTED_TOTAL = 150
# (n, low bound, low inclusive, high bound, high inclusive)
PART_RULES = [
    (9, Fraction(1, 4), True, Fraction(3, 4), True),
    (9, Fraction(3, 100), True, Fraction(1, 4), False),
    (10, Fraction(1, 50), True, Fraction(1, 4), False),
    (12, Fraction(1, 100), True, Fraction(3, 25), False),
    (12, Fraction(0), False, Fraction(1, 100), False),
]
PART_SIZE = 30
MAX_SAME_ROLL = 3


def combinations_with_sum(plates: tuple[int, ...], target: int) -> list[tuple[int, ...]]:
    """All sets of distinct plates (from a sorted tuple) summing exactly to target."""
    found: list[tuple[int, ...]] = []

    def recurse(start: int, remaining: int, chosen: list[int]) -> None:
        if remaining == 0:
            found.append(tuple(chosen))
            return
        for j in range(start, len(plates)):
            if plates[j] > remaining:
                break
            chosen.append(plates[j])
            recurse(j + 1, remaining - plates[j], chosen)
            chosen.pop()

    recurse(0, target, [])
    return found


def explore(plates: tuple[int, ...], rolls: list[int], i: int) -> tuple[Fraction, bool]:
    """Return (probability of clearing from here, whether a losing choice exists in this subtree)."""
    if i == len(rolls):
        return (Fraction(1) if not plates else Fraction(0)), False
    options = combinations_with_sum(plates, rolls[i])
    if not options:
        return Fraction(0), False
    total = Fraction(0)
    losing_seen = False
    for group in options:
        rest = tuple(p for p in plates if p not in group)
        prob, sub_losing = explore(rest, rolls, i + 1)
        if prob == 0:
            losing_seen = True
        losing_seen = losing_seen or sub_losing
        total += prob
    return total / len(options), losing_seen


def main() -> int:
    problems: list[str] = []
    try:
        data = json.loads(BOARDS.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError) as exc:
        print(f"FAIL: cannot read {BOARDS}: {exc}")
        return 1

    if set(data.keys()) != {"version", "boards"} or data["version"] != 1:
        problems.append("top-level keys must be exactly version=1 and boards")
    boards = data.get("boards", [])
    if len(boards) != EXPECTED_TOTAL:
        problems.append(f"expected {EXPECTED_TOTAL} boards, found {len(boards)}")

    lines = BOARDS.read_text(encoding="utf-8").splitlines()
    board_lines = [ln for ln in lines if ln.startswith('{"n":')]
    if len(board_lines) != len(boards):
        problems.append("file is not one board per line")

    seen_keys: set[tuple[int, tuple[int, ...]]] = set()
    parts: list[list[Fraction]] = [[] for _ in PART_RULES]
    for index, board in enumerate(boards):
        if set(board.keys()) != {"n", "rolls"}:
            problems.append(f"board {index}: keys must be exactly n and rolls")
            continue
        n, rolls = board["n"], board["rolls"]
        part_index = index // PART_SIZE
        if part_index >= len(PART_RULES):
            problems.append(f"board {index}: beyond the five parts")
            continue
        rule_n = PART_RULES[part_index][0]
        if n != rule_n:
            problems.append(f"board {index}: n={n}, part {part_index + 1} needs n={rule_n}")
        if not isinstance(rolls, list) or not rolls or not all(
            type(r) is int and 2 <= r <= 12 for r in rolls
        ):
            problems.append(f"board {index}: rolls must be integers in 2..12")
            continue
        if sum(rolls) != n * (n + 1) // 2:
            problems.append(f"board {index}: rolls sum to {sum(rolls)}, need {n * (n + 1) // 2}")
        for value in set(rolls):
            if rolls.count(value) > MAX_SAME_ROLL:
                problems.append(f"board {index}: roll {value} appears more than {MAX_SAME_ROLL} times")
        key = (n, tuple(sorted(rolls)))
        if key in seen_keys:
            problems.append(f"board {index}: duplicate of an earlier board with n={n}")
        seen_keys.add(key)
        if index > 0 and boards[index - 1]["rolls"][0] == rolls[0]:
            problems.append(f"board {index}: first roll equals board {index - 1}")

        prob, losing = explore(tuple(range(1, n + 1)), rolls, 0)
        if prob == 0:
            problems.append(f"board {index}: no full solution")
        if not losing:
            problems.append(f"board {index}: no losing legal choice (not a puzzle)")
        _, low, low_in, high, high_in = PART_RULES[part_index]
        above = prob >= low if low_in else prob > low
        below = prob <= high if high_in else prob < high
        if not (above and below):
            problems.append(f"board {index}: R={float(prob):.6f} outside part {part_index + 1} range")
        parts[part_index].append(prob)

    for part_index, values in enumerate(parts):
        if len(values) != PART_SIZE:
            problems.append(f"part {part_index + 1}: {len(values)} boards, need {PART_SIZE}")
        if any(values[k] < values[k + 1] for k in range(len(values) - 1)):
            problems.append(f"part {part_index + 1}: not ordered from high R to low R")

    for part_index, values in enumerate(parts):
        if not values:
            continue
        floats = [float(v) for v in values]
        print(
            f"part {part_index + 1} n={PART_RULES[part_index][0]} boards={len(values)} "
            f"R min={min(floats):.5f} median={statistics.median(floats):.5f} max={max(floats):.5f}"
        )

    if problems:
        for problem in problems:
            print(f"PROBLEM: {problem}")
        print(f"FAIL: {len(boards)} boards, {len(problems)} problem(s)")
        return 1
    print(f"OK: {len(boards)} boards, 5 parts, 0 problems")
    return 0


if __name__ == "__main__":
    sys.exit(main())
