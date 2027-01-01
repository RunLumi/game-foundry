#!/usr/bin/env python3
"""Makes data/houses.json for Goodnight Row: 6 streets of 30 houses.

A house is a front of windows. Pressing a window switches it and the windows directly above, below, left and
right of it. Every start is made by pressing windows of a dark house, so every house can be put to sleep. The
fewest presses ("p") are found exactly: one answer by elimination over GF(2), then every other answer (the
answers differ by the null space) is compared by its number of presses.

Run from the game folder:  python tools/make_houses.py            (writes data/houses.json)
                           python tools/make_houses.py --check    (fails if the file would change)
The output depends only on SEED and this file.
"""
import json
import random
import sys
from itertools import combinations
from pathlib import Path

SEED = 61
EACH = 30
# name, columns, rows, fewest presses of the first and of the last house
STREETS = [
    ("Cottage Lane", 3, 3, 1, 5),
    ("Mill Street", 4, 4, 2, 7),
    ("Chapel Row", 4, 5, 3, 9),
    ("Market Street", 5, 5, 4, 11),
    ("Harbour Road", 5, 6, 5, 13),
    ("Station Road", 6, 7, 6, 16),
]
MOST_FREE = 12  # the null space may have at most 2**12 members


def profiles(w, h):
    """How far each column's roof is below the top row: the outline of the house."""
    out = [[0] * w]
    if w >= 4:
        out.append([1] + [0] * (w - 2) + [1])  # a gable
    if w == 3:  # a small front has few outlines: every one with a column of its own height counts
        out += [[1, 0, 1], [1, 0, 0], [0, 0, 1], [1, 1, 0], [0, 1, 1], [0, 1, 0], [2, 1, 0], [0, 1, 2], [1, 0, 2], [2, 0, 1]]
    if w == 4:
        out += [[1, 0, 0, 0], [0, 0, 0, 1], [0, 1, 1, 0], [2, 1, 0, 0], [0, 0, 1, 2]]
    half = w // 2
    out.append([0] * half + [1] * (w - half))  # a tower on the left
    out.append([1] * (w - half) + [0] * half)  # a tower on the right
    if w >= 5:
        out.append([0, 0] + [1] * (w - 4) + [0, 0])  # two towers
        out.append([2, 1] + [0] * (w - 4) + [1, 2] if h >= 6 else [1, 0] + [0] * (w - 4) + [0, 1])
    if h >= 5:
        out.append([0] * half + [2] * (w - half))
        out.append(list(range(w)) if w <= h - 2 else [min(i, h - 3) for i in range(w)])  # steps
    seen = []
    for p in out:
        if p not in seen:
            seen.append(p)
    return seen


def shape(rng, w, h):
    """A set of (x, y) windows: an outline, perhaps a door in the bottom row and a blind square of wall."""
    drop = rng.choice(profiles(w, h))
    cells = {(x, y) for x in range(w) for y in range(h) if y >= drop[x]}
    if rng.random() < 0.7:
        x = rng.choice([w // 2, (w - 1) // 2] if w > 3 else [0, 1, 1, 2])
        cells.discard((x, h - 1))
        if w >= 6 and rng.random() < 0.5:
            cells.discard((x + 1 if x + 1 < w - 1 else x - 1, h - 1))
    for _ in range(rng.choice([0, 0, 1] if w * h < 20 else [0, 1, 1, 2])):
        inner = [(x, y) for (x, y) in cells if y > drop[x] and y < h - 1]
        if inner:
            cells.discard(rng.choice(sorted(inner)))
    return cells


def connected(cells):
    cells = set(cells)
    todo = [next(iter(cells))]
    seen = set(todo)
    while todo:
        x, y = todo.pop()
        for n in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if n in cells and n not in seen:
                seen.add(n)
                todo.append(n)
    return len(seen) == len(cells)


class Front:
    def __init__(self, cells):
        self.order = sorted(cells, key=lambda c: (c[1], c[0]))  # row by row, as the game numbers them
        self.at = {c: i for i, c in enumerate(self.order)}
        self.n = len(self.order)
        self.toggle = []
        for (x, y) in self.order:
            bits = 0
            for c in ((x, y), (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if c in self.at:
                    bits |= 1 << self.at[c]
            self.toggle.append(bits)
        self._eliminate()

    def _eliminate(self):
        """Row-reduces [A | I]; A is symmetric, so rows are the toggle masks."""
        n = self.n
        rows = [(self.toggle[i], 1 << i) for i in range(n)]
        self.pivots = []
        r = 0
        for col in range(n):
            p = next((i for i in range(r, n) if rows[i][0] >> col & 1), None)
            if p is None:
                continue
            rows[r], rows[p] = rows[p], rows[r]
            for i in range(n):
                if i != r and rows[i][0] >> col & 1:
                    rows[i] = (rows[i][0] ^ rows[r][0], rows[i][1] ^ rows[r][1])
            self.pivots.append(col)
            r += 1
        self.rows = rows
        self.rank = r
        free = [c for c in range(n) if c not in self.pivots]
        self.null = []
        for f in free:
            v = 1 << f
            for i, col in enumerate(self.pivots):
                if rows[i][0] >> f & 1:
                    v |= 1 << col
            self.null.append(v)

    def lights(self, presses):
        s = 0
        for i in range(self.n):
            if presses >> i & 1:
                s ^= self.toggle[i]
        return s

    def shortest(self, state):
        """The presses (as bits) that darken `state` with the fewest windows; None when it cannot be done."""
        x = 0
        for i in range(self.n):
            rhs = bin(self.rows[i][1] & state).count("1") & 1
            if i < self.rank:
                if rhs:
                    x |= 1 << self.pivots[i]
            elif rhs:
                return None
        best = x
        for k in range(1, len(self.null) + 1):
            for combo in combinations(self.null, k):
                y = x
                for v in combo:
                    y ^= v
                if bin(y).count("1") < bin(best).count("1"):
                    best = y
        return best


def rows_of(cells, w, h, lit=None, front=None):
    out = []
    for y in range(h):
        line = ""
        for x in range(w):
            if (x, y) not in cells:
                line += "."
            elif lit is None:
                line += "#"
            else:
                line += "1" if lit >> front.at[(x, y)] & 1 else "0"
        out.append(line)
    return "/".join(out)


def make():
    rng = random.Random(SEED)
    houses = []
    for si, (name, w, h, lo, hi) in enumerate(STREETS):
        seen = set()
        fronts = {}  # how often each front stands in this street
        for k in range(EACH):
            want = lo + round((hi - lo) * k / (EACH - 1))
            for _try in range(20000):
                if si == 0 and k < 3:
                    cells = {(x, y) for x in range(w) for y in range(h)}  # the first three: a plain front
                else:
                    cells = shape(rng, w, h)
                # a front may come back only when this street has run out of new ones
                if fronts.get(rows_of(cells, w, h), 0) > _try // 4000 and not (si == 0 and k < 3):
                    continue
                if len(cells) < max(6, want + 2) or not connected(cells):
                    continue
                front = Front(cells)
                if len(front.null) > MOST_FREE:
                    continue
                if si == 0 and k == 0:
                    presses = 1 << front.at[(1, 1)]  # one press in the middle: the rule in one move
                else:
                    presses = sum(1 << i for i in rng.sample(range(front.n), want))
                state = front.lights(presses)
                best = front.shortest(state)
                lit = bin(state).count("1")
                if best is None or bin(best).count("1") != want or lit < 2:
                    continue
                key = (rows_of(cells, w, h), state)
                if key in seen:
                    continue
                seen.add(key)
                fronts[key[0]] = fronts.get(key[0], 0) + 1
                houses.append({"m": rows_of(cells, w, h), "l": rows_of(cells, w, h, state, front), "p": want})
                break
            else:
                raise SystemExit(f"no house for {name} {k + 1}")
    return {"version": 1, "each": EACH,
            "streets": [{"name": s[0], "w": s[1], "h": s[2]} for s in STREETS], "houses": houses}


def main():
    path = Path(__file__).resolve().parent.parent / "data" / "houses.json"
    text = json.dumps(make(), separators=(",", ":")).replace('{"m"', '\n{"m"') + "\n"
    if "--check" in sys.argv:
        if not path.exists() or path.read_text(encoding="utf-8") != text:
            raise SystemExit("data/houses.json is not what this tool makes")
        print("houses.json is up to date")
        return
    path.write_text(text, encoding="utf-8", newline="\n")
    print(f"wrote {path} ({text.count(chr(10)) - 1} houses)")


if __name__ == "__main__":
    main()
