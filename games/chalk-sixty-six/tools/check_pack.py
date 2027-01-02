"""Chalk Sixty-Six: recompute a sealed pack from its shuffle number, without the game.

The game shows, before the first card of a hand, a fingerprint of the shuffled pack, and after
the hand ("Open the pack") the shuffle number and the twenty cards in order. This script works
both out again from the shuffle number alone, so anybody can compare.

  Shuffle:      cards 0..19 (suit * 5 + rank; suits hearts, diamonds, spades, clubs; ranks jack,
                queen, king, ten, ace). z = the shuffle number as an unsigned 64-bit value.
                For i = 19 down to 1: n = i + 1; repeat { z += 0x9E3779B97F4A7C15;
                r = top 32 bits of SplitMix64(z) } until r < floor(2^32 / n) * n;
                swap places i and r mod n.   (Fisher-Yates, every index equally likely.)
  Fingerprint:  the first 8 hex characters of SHA-256 over the ASCII text
                "<shuffle number in decimal>:<c1>,<c2>,...,<c20>".

Usage: python tools/check_pack.py <shuffle number> [...]    print order, cards and fingerprint
       python tools/check_pack.py --self-test               compare with the values pinned in
                                                            tests/test_deal.gd (KNOWN, PRINTS)
"""
from __future__ import annotations

import hashlib
import re
import sys
from pathlib import Path

MASK = (1 << 64) - 1
RANKS = ["jack", "queen", "king", "ten", "ace"]
SUITS = ["hearts", "diamonds", "spades", "clubs"]


def mix(z: int) -> int:
    z = ((z ^ (z >> 30)) * 0xBF58476D1CE4E5B9) & MASK
    z = ((z ^ (z >> 27)) * 0x94D049BB133111EB) & MASK
    return z ^ (z >> 31)


def shuffle(seed: int) -> list[int]:
    pack = list(range(20))
    z = seed & MASK
    for i in range(19, 0, -1):
        n = i + 1
        limit = (4294967296 // n) * n
        r = limit
        while r >= limit:
            z = (z + 0x9E3779B97F4A7C15) & MASK
            r = mix(z) >> 32
        j = r % n
        pack[i], pack[j] = pack[j], pack[i]
    return pack


def fingerprint(seed: int, pack: list[int]) -> str:
    text = "%d:%s" % (seed, ",".join(str(c) for c in pack))
    return hashlib.sha256(text.encode("ascii")).hexdigest()[:8]


def name(card: int) -> str:
    return "%s of %s" % (RANKS[card % 5], SUITS[card // 5])


def self_test() -> int:
    src = (Path(__file__).resolve().parents[1] / "tests" / "test_deal.gd").read_text(encoding="utf-8")
    known = re.search(r"const KNOWN := \[(.*?)\n\]", src, re.S).group(1)
    prints = dict(re.findall(r'\[(-?\d+(?: - 1)?), "([0-9a-f]{8})"\]', re.search(r"const PRINTS := \[(.*?)\n\]", src, re.S).group(1)))
    bad = 0
    rows = re.findall(r"\[(-?\d+(?: - 1)?), \[([\d, ]+)\]\]", known)
    for seed_text, order in rows:
        seed = eval(seed_text)  # "-9223372036854775807 - 1" is how GDScript writes the smallest int
        want = [int(x) for x in order.split(",")]
        got = shuffle(seed)
        mark = fingerprint(seed, got)
        ok = got == want and prints.get(seed_text) == mark
        bad += 0 if ok else 1
        print("%s seed %d fingerprint %s (pinned %s) order %s" % ("ok  " if ok else "FAIL", seed, mark, prints.get(seed_text), "same" if got == want else "DIFFERS"))
    print("%d seeds compared, %d differ" % (len(rows), bad))
    return 1 if bad or not rows or len(prints) != len(rows) else 0


def main(argv: list[str]) -> int:
    if not argv:
        print(__doc__)
        return 2
    if argv[0] == "--self-test":
        return self_test()
    for text in argv:
        seed = int(text)
        pack = shuffle(seed)
        print("shuffle number %d" % seed)
        print("fingerprint    %s" % fingerprint(seed, pack))
        for place, card in enumerate(pack, 1):
            print("  place %2d  %s" % (place, name(card)))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
