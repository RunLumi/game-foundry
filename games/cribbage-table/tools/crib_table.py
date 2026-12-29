#!/usr/bin/env python3
"""What two cards are worth in the crib, by rank: the table in scripts/thinking.gd.

Two players throw to the crib by the best average of hand and crib, starting from a flat table.
Each round measures which pairs the dealer and the other player throw, and works out from that
what every pair is worth in the dealer's own crib and in the other player's. Suits are left out
(a crib flush is rare). Seeded, so the same table comes out every time.

Usage: python3 games/cribbage-table/tools/crib_table.py        prints the two GDScript tables
"""
from __future__ import annotations

import random
from collections import Counter
from functools import lru_cache
from itertools import combinations

ROUNDS = 4
DEALS = 6000


@lru_cache(maxsize=None)
def score(ranks: tuple) -> int:
    """Fifteens, pairs and runs of five sorted ranks (1 to 13)."""
    pts = 0
    for n in range(2, 6):
        for c in combinations(ranks, n):
            if sum(min(10, r) for r in c) == 15:
                pts += 2
    pts += sum(2 for a, b in combinations(ranks, 2) if a == b)
    for n in (5, 4, 3):
        runs = sum(1 for c in combinations(ranks, n) if all(c[i + 1] == c[i] + 1 for i in range(n - 1)))
        if runs:
            return pts + runs * n
    return pts


def throws(hand: list[int], table: dict, sign: int) -> tuple:
    """The best two ranks to throw from six cards (0 to 51)."""
    ranks = [c % 13 + 1 for c in hand]
    left = Counter({r: 4 for r in range(1, 14)})
    left.subtract(ranks)
    best, pick = -99.0, ()
    for i, j in combinations(range(6), 2):
        keep = [ranks[k] for k in range(6) if k not in (i, j)]
        avg = sum(n * score(tuple(sorted(keep + [r]))) for r, n in left.items()) / 46
        pair = tuple(sorted((ranks[i], ranks[j])))
        total = avg + sign * table[pair]
        if total > best:
            best, pick = total, pair
    return pick


def worth(other: Counter) -> dict:
    """The average crib of every pair when the other two cards follow `other`."""
    out = {}
    for a in range(1, 14):
        for b in range(a, 14):
            total = weight = 0.0
            for (c, d), n in other.items():
                left = Counter({r: 4 for r in range(1, 14)})
                left.subtract((a, b))
                ways = left[c] * (left[d] - (c == d))  # fewer cards of a rank already here
                if ways <= 0:
                    continue
                w = n * ways / (16 if c != d else 12)
                left.subtract((c, d))
                s = sum(left[r] * score(tuple(sorted((a, b, c, d, r)))) for r in range(1, 14)) / 48
                total += w * s
                weight += w
            jacks = (a == 11) + (b == 11)
            out[(a, b)] = total / weight + jacks * 0.23  # his nobs: about 11 of 48 starters match
    return out


def main() -> None:
    rng = random.Random(121)
    flat = {(a, b): 4.5 for a in range(1, 14) for b in range(a, 14)}
    mine, theirs = flat, flat
    for _ in range(ROUNDS):
        dealer, pone = Counter(), Counter()
        for _ in range(DEALS):
            deck = rng.sample(range(52), 12)
            dealer[throws(deck[:6], mine, 1)] += 1
            pone[throws(deck[6:], theirs, -1)] += 1
        mine, theirs = worth(pone), worth(dealer)
    for name, t in (("CRIB_OWN", mine), ("CRIB_OTHER", theirs)):
        print(f"const {name} := [")
        for a in range(1, 14):
            print("\t[" + ", ".join(f"{t[tuple(sorted((a, b)))]:.1f}" for b in range(1, 14)) + "],")
        print("]")


if __name__ == "__main__":
    main()
