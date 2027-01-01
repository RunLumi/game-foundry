#!/usr/bin/env python3
"""Generate content/boards.json: 150 Shut the Box boards with known rolls.

A board is the ordered list of rolls (totals 2..12) played against plates 1..n.
Each roll is answered by distinct standing plates whose numbers sum to it, and
the board is solved when every plate is down. Every board is built from a
partition of the plates into groups, so a solution exists by construction:
the groups' sums, in order, are the rolls.

Difficulty R is the exact probability of clearing the board when the player
picks uniformly at random among the legal groups at every roll. Boards are
searched by a seeded random walk over partitions, then picked for even spread
over each part's R range. Standard library only; deterministic for SEED.

Run: python3 tools/boards/make_boards.py
"""

from __future__ import annotations

import bisect
import json
import math
import random
import statistics
import time
from fractions import Fraction
from pathlib import Path

SEED = 20270101
PLATES = 12  # masks cover plates 1..12; bit k is plate k+1
ROLL_MIN, ROLL_MAX = 2, 12
MAX_SAME_ROLL = 3
BOARDS_PER_PART = 30
WALK_TEMPERATURE = 0.25
SEGMENT_LENGTH = 60
SEGMENTS = {9: 60, 10: 40, 12: 120}

# (n, R low, low inclusive, R high, high inclusive). Parts 1-5 in order.
PARTS = [
    (9, Fraction(1, 4), True, Fraction(3, 4), True),
    (9, Fraction(3, 100), True, Fraction(1, 4), False),
    (10, Fraction(1, 50), True, Fraction(1, 4), False),
    (12, Fraction(1, 100), True, Fraction(3, 25), False),
    (12, Fraction(0), False, Fraction(1, 100), False),
]

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "content" / "boards.json"
# The 24 forecasts of the prototype of 2026-12-03; those that fit a part are used again.
EXISTING = [
    (12, 12, 9, 5, 7),
    (10, 7, 7, 8, 4, 9),
    (12, 3, 6, 7, 8, 9),
    (12, 11, 8, 11, 3),
    (9, 10, 7, 11, 8),
    (10, 12, 8, 11, 4),
    (12, 8, 12, 8, 5),
    (3, 12, 8, 5, 8, 9),
    (10, 10, 7, 10, 8),
    (6, 9, 12, 7, 9, 2),
    (8, 12, 3, 9, 7, 6),
    (6, 7, 12, 10, 4, 6),
    (12, 10, 12, 3, 8),
    (6, 8, 6, 6, 9, 3, 7),
    (8, 9, 4, 7, 8, 9),
    (9, 7, 9, 9, 6, 5),
    (11, 7, 12, 9, 6),
    (11, 11, 8, 6, 9),
    (5, 8, 11, 9, 8, 4),
    (5, 12, 12, 7, 9),
    (10, 9, 10, 9, 7),
    (9, 8, 5, 6, 9, 8),
    (9, 9, 2, 10, 8, 7),
    (11, 6, 2, 7, 10, 9),
]

SUMOF = [0] * (1 << PLATES)
for _mask in range(1, 1 << PLATES):
    SUMOF[_mask] = SUMOF[_mask & (_mask - 1)] + (_mask & -_mask).bit_length()
SUBSETS = {r: [] for r in range(ROLL_MIN, ROLL_MAX + 1)}
for _mask in range(1, 1 << PLATES):
    if ROLL_MIN <= SUMOF[_mask] <= ROLL_MAX:
        SUBSETS[SUMOF[_mask]].append(_mask)


def full_mask(n: int) -> int:
    return (1 << n) - 1


def win_probability(rolls, start: int, exact: bool = False):
    """Probability of clearing from `start` when each roll picks a legal group uniformly."""
    zero = Fraction(0) if exact else 0.0
    one = Fraction(1) if exact else 1.0
    memo: dict[tuple[int, int], object] = {}

    def value(mask: int, i: int):
        if i == len(rolls):
            return one if mask == 0 else zero
        key = (mask, i)
        if key not in memo:
            options = [g for g in SUBSETS[rolls[i]] if g & mask == g]
            if options:
                total = zero
                for g in options:
                    total += value(mask ^ g, i + 1)
                memo[key] = total / len(options)
            else:
                memo[key] = zero
        return memo[key]

    return value(start, 0)


def in_part(r, part) -> bool:
    _, lo, lo_in, hi, hi_in = part
    above = r >= lo if lo_in else r > lo
    below = r <= hi if hi_in else r < hi
    return above and below


def bin_targets(part) -> list[float]:
    _, lo, _, hi, _ = part
    step = (hi - lo) / BOARDS_PER_PART
    return [float(lo + step * (i + Fraction(1, 2))) for i in range(BOARDS_PER_PART)]


def bits(mask: int) -> list[int]:
    return [1 << p for p in range(PLATES) if mask >> p & 1]


def rolls_of(groups) -> tuple[int, ...]:
    return tuple(SUMOF[g] for g in groups)


def valid_groups(groups) -> bool:
    counts: dict[int, int] = {}
    for g in groups:
        s = SUMOF[g]
        if not ROLL_MIN <= s <= ROLL_MAX:
            return False
        counts[s] = counts.get(s, 0) + 1
        if counts[s] > MAX_SAME_ROLL:
            return False
    return True


def random_groups(n: int, rng: random.Random):
    while True:
        groups = [1 << p for p in range(n)]
        rng.shuffle(groups)
        for _ in range(3 * n):
            if len(groups) < 2:
                break
            i, j = rng.sample(range(len(groups)), 2)
            if SUMOF[groups[i]] + SUMOF[groups[j]] <= ROLL_MAX:
                merged = groups[i] | groups[j]
                groups = [g for k, g in enumerate(groups) if k not in (i, j)] + [merged]
                rng.shuffle(groups)
        if valid_groups(groups):
            return groups


def neighbour(groups, rng: random.Random):
    """One random partition edit; returns None when the edit breaks a rule."""
    g = list(groups)
    m = len(g)
    choice = rng.random()
    if choice < 0.2 and m >= 2:
        i, j = rng.sample(range(m), 2)
        g[i], g[j] = g[j], g[i]
    elif choice < 0.45 and m >= 2:
        a, b = rng.sample(range(m), 2)
        bit = rng.choice(bits(g[a]))
        g[a] ^= bit
        g[b] |= bit
        if g[a] == 0:
            del g[a]
    elif choice < 0.7 and m >= 2:
        a, b = rng.sample(range(m), 2)
        p = rng.choice(bits(g[a]))
        q = rng.choice(bits(g[b]))
        g[a] = (g[a] ^ p) | q
        g[b] = (g[b] ^ q) | p
    elif choice < 0.85 and m >= 2:
        i, j = sorted(rng.sample(range(m), 2))
        g[i] = g[i] | g[j]
        del g[j]
    else:
        splittable = [k for k in range(m) if bin(g[k]).count("1") >= 2]
        if not splittable:
            return None
        k = rng.choice(splittable)
        plates = bits(g[k])
        part = 0
        for bit in rng.sample(plates, rng.randint(1, len(plates) - 1)):
            part |= bit
        rest = g[k] ^ part
        g[k] = part
        g.insert(rng.randrange(m + 1), rest)
    new = tuple(g)
    return new if valid_groups(new) else None


def explore(n: int, rng: random.Random, targets: list[float], pool: dict) -> None:
    """Random walk over partitions, steered toward random R targets; records visited boards."""
    full = full_mask(n)
    groups = random_groups(n, rng)
    r_now = win_probability(rolls_of(groups), full)
    for _ in range(SEGMENTS[n]):
        log_target = math.log(rng.choice(targets))
        for _ in range(SEGMENT_LENGTH):
            cand = neighbour(groups, rng)
            if cand is None:
                continue
            r_new = win_probability(rolls_of(cand), full)
            d_new = abs(math.log(max(r_new, 1e-300)) - log_target)
            d_now = abs(math.log(max(r_now, 1e-300)) - log_target)
            if d_new <= d_now or rng.random() < math.exp(-(d_new - d_now) / WALK_TEMPERATURE):
                groups, r_now = cand, r_new
                pool[rolls_of(groups)] = r_now


def board_ok(n: int, rolls, part) -> Fraction | None:
    """Exact check for a candidate: rules, at least one solution, a losing choice, and part range."""
    if sum(rolls) != n * (n + 1) // 2:
        return None
    if any(not ROLL_MIN <= r <= ROLL_MAX for r in rolls):
        return None
    if any(rolls.count(v) > MAX_SAME_ROLL for v in set(rolls)):
        return None
    exact = win_probability(rolls, full_mask(n), exact=True)
    if not (0 < exact < 1):
        return None
    return exact if in_part(exact, part) else None


def nearest_order(sorted_r: list[float], target: float):
    """Yield indices of sorted_r in order of increasing distance to target."""
    pos = bisect.bisect_left(sorted_r, target)
    left, right = pos - 1, pos
    while left >= 0 or right < len(sorted_r):
        take_left = right >= len(sorted_r) or (
            left >= 0 and target - sorted_r[left] <= sorted_r[right] - target
        )
        if take_left:
            yield left
            left -= 1
        else:
            yield right
            right += 1


def main() -> None:
    started = time.time()
    rng = random.Random(SEED)

    targets_by_n: dict[int, list[float]] = {}
    for part in PARTS:
        targets_by_n.setdefault(part[0], []).extend(bin_targets(part))
    pools: dict[int, dict] = {}
    for n in (9, 10, 12):
        pools[n] = {}
        explore(n, rng, targets_by_n[n], pools[n])

    # Candidate lists per part, sorted by float R for nearest lookup.
    cand_sorted = []
    for part in PARTS:
        items = sorted(
            ((r, rolls) for rolls, r in pools[part[0]].items() if in_part(r, part)),
        )
        cand_sorted.append(([r for r, _ in items], [rolls for _, rolls in items]))

    used: set[tuple[int, tuple[int, ...]]] = set()
    slots: list[list[dict | None]] = [[None] * BOARDS_PER_PART for _ in PARTS]
    bins = [bin_targets(part) for part in PARTS]

    # Existing puzzles (n=9) go to the part whose R range they fit, nearest free bin first.
    for rolls in sorted(EXISTING, key=lambda t: -float(win_probability(t, full_mask(9)))):
        if len(rolls) == 0:
            continue
        for pi in (0, 1):
            exact = board_ok(9, rolls, PARTS[pi])
            if exact is None:
                continue
            key = (9, tuple(sorted(rolls)))
            free = [i for i in range(BOARDS_PER_PART) if slots[pi][i] is None]
            if key in used or not free:
                break
            slot = min(free, key=lambda i: abs(bins[pi][i] - float(exact)))
            slots[pi][slot] = {"n": 9, "rolls": list(rolls), "R": exact, "pi": pi, "existing": True}
            used.add(key)
            break

    # Fill remaining bins with the nearest unused valid walk candidate.
    def take(pi: int, target: float, extra_ok=lambda rolls: True):
        n = PARTS[pi][0]
        r_list, rolls_list = cand_sorted[pi]
        for idx in nearest_order(r_list, target):
            rolls = rolls_list[idx]
            key = (n, tuple(sorted(rolls)))
            if key in used or not extra_ok(rolls):
                continue
            exact = board_ok(n, rolls, PARTS[pi])
            if exact is None:
                continue
            used.add(key)
            return {"n": n, "rolls": list(rolls), "R": exact, "pi": pi}
        raise SystemExit(f"no candidate left for part {pi + 1} near R={target:.4f}")

    for pi in range(len(PARTS)):
        for i in range(BOARDS_PER_PART):
            if slots[pi][i] is None:
                slots[pi][i] = take(pi, bins[pi][i])
                slots[pi][i]["target"] = bins[pi][i]
            else:
                slots[pi][i]["target"] = bins[pi][i]

    def sorted_part(pi: int):
        slots[pi].sort(key=lambda item: -item["R"])

    for pi in range(len(PARTS)):
        sorted_part(pi)

    # Consecutive boards must not open with the same roll; swap in a neighbour board with the same bin.
    for _ in range(5000):
        flat = [(pi, item) for pi in range(len(PARTS)) for item in slots[pi]]
        clash = next(
            (k for k in range(len(flat) - 1) if flat[k][1]["rolls"][0] == flat[k + 1][1]["rolls"][0]),
            None,
        )
        if clash is None:
            break
        # Replace the later board of the clash; a reused existing puzzle is only
        # kept when the other board of the clash is not one of them.
        pos = clash + 1
        if flat[pos][1].get("existing") and not flat[clash][1].get("existing"):
            pos = clash
        pi, old = flat[pos]
        avoid = {flat[pos - 1][1]["rolls"][0]} if pos > 0 else set()
        if pos + 1 < len(flat):
            avoid.add(flat[pos + 1][1]["rolls"][0])
        used.discard((PARTS[pi][0], tuple(sorted(old["rolls"]))))
        new = take(pi, old["target"], lambda rolls: rolls[0] not in avoid)
        new["target"] = old["target"]
        slots[pi][slots[pi].index(old)] = new
        sorted_part(pi)
    else:
        raise SystemExit("could not separate first rolls of consecutive boards")

    flat = [item for pi in range(len(PARTS)) for item in slots[pi]]
    assert len(flat) == 150
    lines = ['{"version":1,"boards":[']
    for k, item in enumerate(flat):
        line = json.dumps({"n": item["n"], "rolls": item["rolls"]}, separators=(",", ":"))
        lines.append(line + ("," if k < len(flat) - 1 else ""))
    lines.append("]}")
    OUTPUT.write_text("\n".join(lines) + "\n", encoding="utf-8")

    for pi, part in enumerate(PARTS):
        values = sorted(float(item["R"]) for item in slots[pi])
        print(
            f"part {pi + 1} n={part[0]} boards={len(slots[pi])} "
            f"R min={values[0]:.5f} median={statistics.median(values):.5f} max={values[-1]:.5f}"
        )
    print(f"wrote {OUTPUT} in {time.time() - started:.1f}s")


if __name__ == "__main__":
    main()
