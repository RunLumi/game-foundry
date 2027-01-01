"""Line logic for picture puzzles: what the numbers of one line force, and a whole board solved that way.

Only steps a person can take are used: look at one row or column, keep what every way of placing its
numbers agrees on, go on. A board this finishes has one answer and never needs a guess.
"""
from __future__ import annotations

from functools import lru_cache


def runs(bits: int, n: int) -> tuple[int, ...]:
    out, length = [], 0
    for i in range(n):
        if bits >> i & 1:
            length += 1
        elif length:
            out.append(length)
            length = 0
    return tuple(out + ([length] if length else []))


@lru_cache(maxsize=None)
def ways(clue: tuple[int, ...], n: int) -> tuple[int, ...]:
    """Every placement of `clue` on n squares, as bit masks."""
    if not clue:
        return (0,)
    first, rest = clue[0], clue[1:]
    tail = sum(rest) + len(rest)
    block = (1 << first) - 1
    out = []
    for at in range(n - first - tail + 1):
        for more in ways(rest, n - at - first - (1 if rest else 0)):
            out.append(block << at | more << (at + first + (1 if rest else 0)))
    return tuple(out)


def forced(clue: tuple[int, ...], n: int, on: int, off: int) -> tuple[int, int] | None:
    """(must be painted, must stay empty) given what is known; None when nothing fits."""
    full = (1 << n) - 1
    both, either, some = full, 0, False
    for w in ways(clue, n):
        if w & off or on & ~w:
            continue
        both &= w
        either |= w
        some = True
    return (both, full & ~either) if some else None


def solve(rows: list[tuple[int, ...]], cols: list[tuple[int, ...]]) -> tuple[list[int], list[int], int]:
    """Row masks (painted, empty) as far as line logic goes, and the number of sweeps it took."""
    h, w = len(rows), len(cols)
    on, off = [0] * h, [0] * h
    sweeps = 0
    while True:
        before = (tuple(on), tuple(off))
        for r in range(h):
            on[r], off[r] = forced(rows[r], w, on[r], off[r])
        for c in range(w):
            a = sum((on[r] >> c & 1) << r for r in range(h))
            b = sum((off[r] >> c & 1) << r for r in range(h))
            a, b = forced(cols[c], h, a, b)
            for r in range(h):
                on[r] |= (a >> r & 1) << c
                off[r] |= (b >> r & 1) << c
        if (tuple(on), tuple(off)) == before:
            return on, off, sweeps
        sweeps += 1


def clues(grid: list[int], w: int) -> tuple[list[tuple[int, ...]], list[tuple[int, ...]]]:
    h = len(grid)
    return [runs(r, w) for r in grid], [runs(sum((grid[r] >> c & 1) << r for r in range(h)), h) for c in range(w)]


def unresolved(grid: list[int], w: int) -> list[tuple[int, int]]:
    on, off, _ = solve(*clues(grid, w))
    full = (1 << w) - 1
    return [(r, c) for r in range(len(grid)) for c in range(w) if (full & ~(on[r] | off[r])) >> c & 1]
