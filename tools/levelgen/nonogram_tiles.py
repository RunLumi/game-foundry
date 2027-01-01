"""Painted tiles for the days: one ornament each, the same in all eight directions, 53 weeks of them.

Monday to Friday 10x10, Saturday and Sunday 15x15. Built from rings, diamonds, petals and crosses in one
eighth of the tile, so they look laid out by hand and are solved by line logic without any change.
"""
from __future__ import annotations

import random
from math import atan2, cos, hypot

from nonogram_lines import unresolved

WEEKS = 53
SCHEMES = [  # ground, two paints that are painted first, one that only shows at the end
    ("snow", "N", "B", "Y"), ("cream", "B", "N", "O"), ("sand", "E", "M", "W"), ("mint", "D", "R", "Y"), ("cream", "R", "N", "Y"),
    ("sky", "N", "R", "W"), ("blush", "M", "P", "W"), ("plum", "P", "N", "K"), ("snow", "E", "B", "A"), ("sand", "D", "U", "O"),
    ("night", "L", "W", "Y"), ("sea", "E", "N", "W"), ("dusk", "P", "M", "Z"), ("mint", "E", "U", "K"), ("night", "O", "Y", "R"),
]


def measure(kind: str, x: float, y: float) -> float:
    a, b = max(x, y), min(x, y)
    return {"ring": hypot(x, y), "diamond": x + y, "square": a, "cross": b, "petal": hypot(x, y) * (1.25 - 0.45 * cos(4 * atan2(y, x))),
            "star": hypot(x, y) * (1.25 + 0.45 * cos(4 * atan2(y, x))), "arc": hypot(a - 6, b)}[kind]


def tile(rng: random.Random, n: int) -> tuple[list[str], str]:
    half = n / 2
    layers = []
    for _ in range(rng.randint(3, 4)):
        kind = rng.choice(["ring", "diamond", "square", "cross", "petal", "star", "arc"])
        low = rng.uniform(0, half * 1.05)
        layers.append((kind, low, low + rng.uniform(0.8, half * 0.42), rng.random() < 0.75))
    second = rng.choice(["ring", "diamond", "square", "petal"]), rng.uniform(1.5, half * 0.95)
    ground, one, two, late = rng.choice(SCHEMES)
    rows = []
    for r in range(n):
        row = ""
        for c in range(n):
            x, y = abs(c + 0.5 - half) * (10 / n if n > 10 else 1) * (n / 10), abs(r + 0.5 - half)
            on, touched = False, False
            for kind, low, high, paint in layers:
                if low <= measure(kind, x, y) < high:
                    on, touched = paint, True
            inner = measure(second[0], x, y) < second[1]
            row += (one if inner else two) if on else late.lower() if touched else "."
        rows.append(row)
    return rows, ground


def good(rows: list[str]) -> bool:
    n = len(rows)
    bits = [sum(1 << c for c, ch in enumerate(r) if ch.isupper()) for r in rows]
    share = sum(b.bit_count() for b in bits) / (n * n)
    numbers = sum(bin(b ^ (b << 1)).count("1") // 2 for b in bits)
    plain = sum(b in (0, (1 << n) - 1) for b in bits)
    return 0.35 <= share <= 0.68 and numbers >= n * (1.9 if n == 10 else 2.3) and plain <= 1 and not unresolved(bits, n)


def year(seed: int = 2027) -> list[dict]:
    rng, seen, out = random.Random(seed), set(), []
    for week in range(WEEKS):
        for day in range(7):
            n = 10 if day < 5 else 15
            while True:
                rows, ground = tile(rng, n)
                key = tuple("".join("#" if ch.isupper() else " " for ch in r) for r in rows)
                if key not in seen and good(rows):
                    break
            seen.add(key)
            out.append({"name": f"tile{week * 7 + day}", "ground": ground, "rows": rows})
    return out


if __name__ == "__main__":
    from nonogram_build import sheet
    import sys
    tiles = year()
    print(len(tiles))
    sheet([t for t in tiles if len(t["rows"]) == 10][:96], sys.argv[1], 8, 16)
    sheet([t for t in tiles if len(t["rows"]) == 15][:48], sys.argv[2], 6, 12)
