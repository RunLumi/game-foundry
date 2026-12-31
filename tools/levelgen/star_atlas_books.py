#!/usr/bin/env python3
"""Star Atlas 1.1.0: the four books (easy, medium, hard, expert) and a board for every day.

Rules (one-star Star Battle, also called Queens): an n x n board split into n connected regions;
one queen in every row, column and region; no two queens touch, not even at a corner.

Every board here can be finished with five named reasons and never needs a guess. The same five
are in games/star-atlas/scripts/logic.gd; tests/test_logic.gd solves every board again there and
compares the grade.

  1 single  a row, column or region has one square left: the queen goes there
  2 inside  all squares left in a region lie in one line (or the other way round): the rest of
            that line (or region) is out
  3 cut     a queen on this square would leave some row, column or region without any square
  4 pair    two regions share two lines (or the other way round): the rest is out
  5 triple  the same with three

Grade of a board = the hardest reason it needs when the easiest one that works is always taken.

Usage from the repository root:
  python3 tools/levelgen/star_atlas_books.py --check   # grades of the first 100 boards
  python3 tools/levelgen/star_atlas_books.py --write   # writes scripts/level_books.gd
Deterministic: every board has a seed of its own, so the number of processes changes nothing. The run
of 2026-12-31 also replaced ten of the first hundred boards; with those in place a new run finds none
to replace and may choose a few other boards, so do not run --write on a released game.
"""
from __future__ import annotations

import random
import re
import sys
from collections import Counter
from itertools import combinations
from multiprocessing import Pool
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "games/star-atlas/scripts"
RULES = ("single", "inside", "cut", "pair", "triple")


class Board:
    """Bit masks for one region map: bit i is square i."""

    def __init__(self, regions: list[int], n: int) -> None:
        self.n, self.regions = n, regions
        self.rows = [sum(1 << (r * n + c) for c in range(n)) for r in range(n)]
        self.cols = [sum(1 << (r * n + c) for r in range(n)) for c in range(n)]
        self.regs = [0] * n
        for i, g in enumerate(regions):
            self.regs[g] |= 1 << i
        self.units = self.rows + self.cols + self.regs
        self.hit = []
        for i in range(n * n):
            r, c = divmod(i, n)
            near = 0
            for rr in range(max(0, r - 1), min(n, r + 2)):
                for cc in range(max(0, c - 1), min(n, c + 2)):
                    near |= 1 << (rr * n + cc)
            self.hit.append(self.rows[r] | self.cols[c] | self.regs[regions[i]] | near)


def bits(mask: int):
    while mask:
        low = mask & -mask
        yield low.bit_length() - 1
        mask ^= low


def groups_step(b: Board, left: int, need: list[int], k: int) -> int:
    """Squares ruled out by k regions that share k lines, or k lines that share k regions."""
    n = b.n
    for lines in (range(0, n), range(n, 2 * n)):
        for some, other in ((range(2 * n, 3 * n), lines), (lines, range(2 * n, 3 * n))):
            open_some = [u for u in some if u in need]
            open_other = [u for u in other if u in need]
            if len(open_some) <= k:
                continue
            touch = {u: frozenset(v for v in open_other if b.units[u] & b.units[v] & left) for u in open_some}
            for group in combinations([u for u in open_some if len(touch[u]) <= k], k):
                shared = frozenset().union(*(touch[u] for u in group))
                if len(shared) != k:
                    continue
                inside = 0
                for u in group:
                    inside |= b.units[u]
                around = 0
                for v in shared:
                    around |= b.units[v]
                gone = around & left & ~inside
                if gone:
                    return gone
    return 0


def step(b: Board, left: int, need: list[int]) -> tuple[int, int, int] | None:
    """(grade, square of a queen or -1, squares ruled out)"""
    for u in need:
        here = b.units[u] & left
        if here and here & (here - 1) == 0:
            return 1, here.bit_length() - 1, 0
    gone = groups_step(b, left, need, 1)
    if gone:
        return 2, -1, gone
    for x in bits(left):
        rest = left & ~b.hit[x]
        for u in need:
            if not b.units[u] >> x & 1 and not b.units[u] & rest:
                return 3, -1, 1 << x
    for k in (2, 3):
        gone = groups_step(b, left, need, k)
        if gone:
            return k + 2, -1, gone
    return None


def grade(regions: list[int], n: int) -> tuple[int, Counter, list[int]] | None:
    """Hardest reason, how often each was used, and the queens; None when the reasons run out."""
    b = Board(regions, n)
    left, need, queens, used = (1 << n * n) - 1, list(range(3 * n)), [], Counter()
    while need:
        s = step(b, left, need)
        if s is None:
            return None
        used[s[0]] += 1
        if s[1] >= 0:
            queens.append(s[1])
            left &= ~b.hit[s[1]]
            need = [u for u in need if not b.units[u] >> s[1] & 1]
        else:
            left &= ~s[2]
        if any(not b.units[u] & left for u in need):
            return None
    return max(used), used, sorted(queens)


def solutions(regions: list[int], n: int, cap: int = 2) -> list[list[int]]:
    """Plain search without any of the reasons above: the independent proof of one solution."""
    out: list[list[int]] = []

    def go(row: int, cols: int, regs: int, prev: int, chosen: list[int]) -> None:
        if len(out) >= cap:
            return
        if row == n:
            out.append(chosen)
            return
        for c in range(n):
            g = regions[row * n + c]
            if not (cols >> c & 1 or regs >> g & 1 or abs(prev - c) <= 1):
                go(row + 1, cols | 1 << c, regs | 1 << g, c, chosen + [row * n + c])

    go(0, 0, 0, -9, [])
    return out


def near4(i: int, n: int) -> list[int]:
    r, c = divmod(i, n)
    return [j for ok, j in ((r > 0, i - n), (r < n - 1, i + n), (c > 0, i - 1), (c < n - 1, i + 1)) if ok]


def in_one_piece(regions: list[int], n: int, rid: int, without: int = -1) -> bool:
    cells = {i for i, g in enumerate(regions) if g == rid and i != without}
    if not cells:
        return False
    stack = [cells.pop()]
    while stack:
        for j in near4(stack.pop(), n):
            if j in cells:
                cells.remove(j)
                stack.append(j)
    return not cells


def shipped() -> list[dict]:
    text = (GAME / "level_factory.gd").read_text(encoding="utf-8")
    found = re.findall(r'"size":(\d+),"regions":\[([0-9,]+)\],"stars":\[([0-9,]+)\]', text)
    return [{"n": int(n), "regions": [int(v) for v in g.split(",")], "queens": [int(v) for v in s.split(",")]} for n, g, s in found]


def check() -> int:
    tally: Counter = Counter()
    for k, lv in enumerate(shipped(), 1):
        g = grade(lv["regions"], lv["n"])
        tally[(lv["n"], RULES[g[0] - 1] if g else "STUCK")] += 1
        assert g is None or g[2] == sorted(lv["queens"]), k
    for key in sorted(tally):
        print(key, tally[key])
    return 0


# ── making boards ───────────────────────────────────────────────────────────
def plant(rng: random.Random, n: int) -> list[int]:
    while True:
        cols: list[int] = []
        for _ in range(n):
            free = [c for c in range(n) if c not in cols and (not cols or abs(cols[-1] - c) > 1)]
            if not free:
                break
            cols.append(rng.choice(free))
        if len(cols) == n:
            return cols


def grow(rng: random.Random, n: int, cols: list[int]) -> list[int]:
    """Regions grow from the queens at different speeds, so that small and large ones mix."""
    regions = [-1] * (n * n)
    for r, c in enumerate(cols):
        regions[r * n + c] = r
    pace = [rng.choice((1, 2, 4, 8)) for _ in range(n)]
    edge = [(i, j) for i, g in enumerate(regions) if g >= 0 for j in near4(i, n)]
    while edge:
        k = rng.randrange(len(edge))
        i, j = edge[k]
        if regions[j] >= 0:
            edge[k] = edge[-1]
            edge.pop()
        elif rng.random() * 8 < pace[regions[i]]:
            regions[j] = regions[i]
            edge += [(j, x) for x in near4(j, n) if regions[x] < 0]
    return regions


def make(job: tuple[int, int]) -> tuple | None:
    """One try: plant, grow, then move squares between regions until one solution is left."""
    seed, n = job
    rng = random.Random(seed * 16 + n)
    cols = plant(rng, n)
    regions = grow(rng, n, cols)
    queens = [r * n + c for r, c in enumerate(cols)]
    for _ in range(120):
        other = next((s for s in solutions(regions, n) if s != queens), None)
        if other is None:
            break
        moves = [(i, regions[j]) for i in other if i not in queens and in_one_piece(regions, n, regions[i], i)
                 for j in near4(i, n) if regions[j] != regions[i]]
        if not moves:
            return None
        i, g = rng.choice(moves)
        regions[i] = g
    else:
        return None
    if min(Counter(regions).values()) < 2:
        return None
    graded = grade(regions, n)
    if graded is None:
        return None
    hard, used, found = graded
    assert found == queens
    return n, hard, tuple(used[k] for k in range(1, 6)), tuple(regions), tuple(cols)


def turned(regions, n: int) -> tuple:
    """The same key for a board, its rotations and its mirror images, whatever the region numbers."""
    best = None
    for t in range(8):
        moved = [0] * (n * n)
        for i, g in enumerate(regions):
            r, c = divmod(i, n)
            for _ in range(t % 4):
                r, c = c, n - 1 - r
            moved[r * n + (n - 1 - c if t > 3 else c)] = g
        names: dict[int, int] = {}
        key = tuple(names.setdefault(g, len(names)) for g in moved)
        best = key if best is None or key < best else best
    return best


# book -> [(size, boards, wanted(grade, uses))]
EASY = lambda g, u: g == 2
MEDIUM = lambda g, u: g == 3
HARD = lambda g, u: g == 4
EXPERT = lambda g, u: g >= 4 and u[3] + u[4] >= 2
BOOKS = [
    ("easy", [(6, 40, EASY), (7, 60, EASY)]),
    ("medium", [(7, 50, MEDIUM), (8, 50, MEDIUM)]),
    ("hard", [(8, 100, HARD)]),
    ("expert", [(9, 100, EXPERT)]),
]
WEEKS = 53
DAYS = [("day_easy", [(7, 2 * WEEKS, EASY)]), ("day_medium", [(8, 2 * WEEKS, MEDIUM)]),
        ("day_hard", [(8, 2 * WEEKS, HARD)]), ("day_expert", [(9, WEEKS, EXPERT)])]


def effort(board: tuple) -> int:
    return sum(w * k for w, k in zip((1, 2, 4, 9, 16), board[2]))


def collect(pool: Pool, seen: set) -> dict[str, list]:
    """Fills every book from one stream of tries per size, in the order of the seeds."""
    want = [[name, n, count, test, []] for name, parts in BOOKS + DAYS for n, count, test in parts]
    for n in (6, 7, 8, 9):
        mine = [w for w in want if w[1] == n]
        patterns: Counter = Counter()
        start = 0
        while any(len(w[4]) < w[2] for w in mine):
            for board in pool.imap(make, [(s, n) for s in range(start, start + 8000)], chunksize=50):
                if board is None:
                    continue
                target = next((w for w in sorted(mine, key=lambda w: len(w[4]) / w[2]) if len(w[4]) < w[2] and w[3](board[1], board[2])), None)
                # The same places for the queens come back at most this often in one size.
                if target is None or patterns[board[4]] >= {6: 2, 7: 1}.get(n, 1):
                    continue
                key = turned(board[3], n)
                if key in seen:
                    continue
                seen.add(key)
                patterns[board[4]] += 1
                target[4].append(board)
            start += 8000
            print(n, start, [(w[0], len(w[4])) for w in mine], file=sys.stderr, flush=True)
    out: dict[str, list] = {}
    for name, n, count, test, boards in want:
        out.setdefault(name, []).extend(sorted(boards, key=lambda b: (effort(b), b[3])))
    return out


def replacements(pool: Pool, seen: set) -> dict[int, tuple]:
    """A board of the same size and close search effort for each of the first hundred that cannot
    be finished with the five reasons (index from 0). It keeps the level plan: it brings the same
    new shape idea as the old board, or none, and repeats an idea that is one or two boards old."""
    sys.path.insert(0, str(Path(__file__).parent))
    old = __import__("star-atlas")
    levels = shipped()
    tags_of = [old.ideas({"size": lv["n"], "regions": lv["regions"]}) for lv in levels]
    before = [frozenset().union(*tags_of[:k]) for k in range(len(levels))]
    new = [tags_of[k] - before[k] for k in range(len(levels))]
    out: dict[int, tuple] = {}
    for n in (5, 6, 7, 8):
        stuck = [k for k, lv in enumerate(levels) if lv["n"] == n and grade(lv["regions"], n) is None]
        best: dict[int, tuple] = {}
        for board in pool.imap(make, [(s, n) for s in range(900000, 900000 + 24000)], chunksize=50):
            if board is None or turned(board[3], n) in seen or min(Counter(board[3]).values()) < old.min_region(n):
                continue
            lv = {"size": n, "regions": list(board[3])}
            tags = old.ideas(lv)
            for k in stuck:
                was = {"size": n, "regions": levels[k]["regions"]}
                again = (new[k - 1] | new[k - 2]) & tags_of[k]
                if tags - before[k] == new[k] and again <= tags:
                    far = abs(old.difficulty(lv) - old.difficulty(was))
                    if (k not in best or far < best[k][0]) and all(board is not b for _, b in best.values()):
                        best[k] = (far, board)
                        break
        for k in stuck:
            far, board = best[k]
            print(f"board {k + 1}: replaced, search effort differs by {far}", file=sys.stderr)
            seen.add(turned(board[3], n))
            out[k] = board
    return out


def packed(board: tuple) -> str:
    """Region of every square, then the column of the queen in every row."""
    return "".join(map(str, board[3])) + "".join(map(str, board[4]))


def write() -> int:
    with Pool() as pool:
        seen = {turned(lv["regions"], lv["n"]) for lv in shipped()}
        swaps = replacements(pool, seen)
        books = collect(pool, seen)
    path = GAME / "level_factory.gd"
    lines = path.read_text(encoding="utf-8").split("\n")
    rows = [i for i, line in enumerate(lines) if line.startswith('\t{"title"')]
    for k, board in swaps.items():
        title = re.search(r'"title":"([^"]+)"', lines[rows[k]]).group(1)
        n = board[0]
        lines[rows[k]] = '\t{"title":"%s","size":%d,"regions":[%s],"stars":[%s]}%s' % (
            title, n, ",".join(map(str, board[3])), ",".join(str(r * n + c) for r, c in enumerate(board[4])),
            "," if lines[rows[k]].endswith(",") else "")
    path.write_text("\n".join(lines), encoding="utf-8")
    text = ["extends RefCounted", "## Boards 101 to 500 and the boards of the days. Made by tools/levelgen/star_atlas_books.py;",
            "## never edit by hand. One string is one board of n x n: the region of every square, then the",
            "## column of the queen in every row.", ""]
    for name, boards in books.items():
        text.append(f"const {name.upper()}: Array = [")
        text += [f'\t"{packed(b)}",' for b in boards]
        text += ["]", ""]
    (GAME / "level_books.gd").write_text("\n".join(text).rstrip("\n") + "\n", encoding="utf-8")
    for name, boards in books.items():
        for b in boards:
            assert len(solutions(list(b[3]), b[0])) == 1
        print(name, len(boards), "sizes", dict(Counter(b[0] for b in boards)), "grades", dict(Counter(RULES[b[1] - 1] for b in boards)))
    return 0


if __name__ == "__main__":
    if "--check" in sys.argv:
        sys.exit(check())
    if "--write" in sys.argv:
        sys.exit(write())
    print(__doc__)
