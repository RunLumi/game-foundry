#!/usr/bin/env python3
"""Chooses the boards of the books from the pools of dev/make_boards.gd and writes scripts/level_books.gd.

  python3 dev/pick_boards.py <folder with p5*.txt p6*.txt p7*.txt>   choose, check, write
  python3 dev/pick_boards.py --verify                                check the written file again

Every board is solved here a second time by plain search that knows nothing of logic.gd: exactly one
answer, and it is the stored one. Within a book the score of the reasons rises; every tenth board
is the easiest of its ten.
"""
import re
import sys
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
OUT = GAME / "scripts" / "level_books.gd"
BOOK = {5: 100, 6: 150, 7: 100}
DAYS = {5: 40, 6: 60, 7: 40}


def unpack(line):
    marks, clues, answer = line.split("|")
    n = int(len(answer) ** 0.5)
    cages = {}
    for cell, letter in enumerate(marks):
        cages.setdefault(letter, []).append(cell)
    clues = clues.split(",")
    assert len(cages) == len(clues) and n * n == len(answer) == len(marks), line
    return n, [(cages[chr(97 + i)], c[-1], int(c[:-1])) for i, c in enumerate(clues)], [int(d) for d in answer]


def meets(op, target, v):
    if op == "=":
        return v[0] == target
    if op == "+":
        return sum(v) == target
    if op == "x":
        p = 1
        for x in v:
            p *= x
        return p == target
    hi, lo = max(v), min(v)
    return len(v) == 2 and (hi - lo == target if op == "-" else hi == lo * target)


def answers(n, cages, limit=2):
    """Cage by cage, the cage with the fewest ways first."""
    ways = []
    for cells, op, target in cages:
        out = []

        def go(v):
            if len(v) == len(cells):
                if meets(op, target, v):
                    out.append(tuple(v))
                return
            c = cells[len(v)]
            for d in range(1, n + 1):
                if all(x != d or (e // n != c // n and e % n != c % n) for e, x in zip(cells, v)):
                    go(v + [d])
        go([])
        ways.append((cells, out))
    found = []

    def search(left, rows, cols, grid):
        if len(found) >= limit:
            return
        if not left:
            found.append([grid[c] for c in range(n * n)])
            return
        best = None
        for i, (cells, out) in enumerate(left):
            ok = [w for w in out if all(not (rows[c // n] | cols[c % n]) >> d & 1 for c, d in zip(cells, w))]
            if best is None or len(ok) < len(best[1]):
                best = (i, ok)
                if len(ok) < 2:
                    break
        i, ok = best
        cells = left[i][0]
        for w in ok:
            r, k, g = rows[:], cols[:], dict(grid)
            for c, d in zip(cells, w):
                r[c // n] |= 1 << d
                k[c % n] |= 1 << d
                g[c] = d
            search(left[:i] + left[i + 1:], r, k, g)
    search(ways, [0] * n, [0] * n, {})
    return found


def turned(line):
    """The same board under the eight turns and mirrors, as one comparable value."""
    n, cages, _ = unpack(line)
    forms = []
    for flip in (False, True):
        for turn in range(4):
            def move(c):
                r, k = divmod(c, n)
                if flip:
                    k = n - 1 - k
                for _ in range(turn):
                    r, k = k, n - 1 - r
                return r * n + k
            forms.append(tuple(sorted((tuple(sorted(map(move, cells))), op, t) for cells, op, t in cages)))
    return min(forms)


def check(lines):
    seen = set()
    for line in lines:
        n, cages, answer = unpack(line)
        assert answers(n, cages) == [answer], "not exactly the stored answer: " + line
        assert turned(line) not in seen, "the same board twice: " + line
        seen.add(turned(line))
    print(len(lines), "boards: one answer each, no two the same")


def spread(pool, count):
    """`count` boards evenly over the scores, from the easiest to the hardest."""
    return [pool[round(i * (len(pool) - 1) / (count - 1))] for i in range(count)]


def main():
    if sys.argv[1] == "--verify":
        text = OUT.read_text(encoding="utf-8")
        check(re.findall(r'^\t"(.+)",$', text, re.M))
        return
    parts = {}
    for n in BOOK:
        rows = set()
        for path in sorted(Path(sys.argv[1]).glob(f"p{n}*.txt")):
            for row in path.read_text().splitlines():
                score, *_, line = row.split("\t")
                rows.add((int(score), line))
        pool = sorted(rows)
        chosen = spread(pool, BOOK[n] + DAYS[n])
        step = (BOOK[n] + DAYS[n]) / DAYS[n]
        days = {round(i * step + step / 2) for i in range(DAYS[n])}
        day = [b for i, b in enumerate(chosen) if i in days]
        book = [b for i, b in enumerate(chosen) if i not in days]
        assert len(day) == DAYS[n] and len(book) == BOOK[n]
        ordered = []
        for ten in range(0, len(book), 10):
            ordered += book[ten + 1:ten + 10] + [book[ten]]
        print(n, "pool", len(pool), "scores", ordered[0][0], "to", max(b[0] for b in book))
        # the days go through the scores in jumps, so neighbors in the calendar differ
        parts[n] = (ordered, [day[i * 7 % len(day)] for i in range(len(day))])
    check([b[1] for n in BOOK for part in parts[n] for b in part])
    text = ("extends RefCounted\n## The 5x5, 6x6 and 7x7 boards: cages by letter | clues in the order of the letters | answer.\n"
            "## Written by dev/pick_boards.py; do not edit by hand.\n")
    for index, name in ((0, "BOOK"), (1, "DAYS")):
        for n in BOOK:
            text += f"\nconst {name}_{n} := [\n" + "".join(f'\t"{b[1]}",\n' for b in parts[n][index]) + "]\n"
    OUT.write_text(text, encoding="utf-8")


main()
