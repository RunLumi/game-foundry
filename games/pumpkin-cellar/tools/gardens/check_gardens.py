"""Checks the gardens with a second solver, written apart from make_gardens.cpp: plain search over squares, one
step of the badger per move of the queue. Usage: python3 check_gardens.py [gardens.json]"""
from __future__ import annotations

import json
import subprocess
import sys
from collections import deque
from pathlib import Path

SHARES = 6
STEPS = ((1, 0), (0, 1), (-1, 0), (0, -1))


def fewest_pushes(rows: list[str]) -> int:
    """0-1 search: a step costs nothing, a push costs one."""
    floor, goals, boxes, man = set(), set(), set(), None
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != "#":
                floor.add((x, y))
            if c == "o":
                goals.add((x, y))
            if c == "p":
                boxes.add((x, y))
            if c == "b":
                man = (x, y)
    if man is None or len(goals) != len(boxes):
        return -2
    start = (man, frozenset(boxes))
    far, queue, done = {start: 0}, deque([start]), set()
    while queue:
        now = queue.popleft()
        if now in done:
            continue
        done.add(now)
        (x, y), here = now
        if here == goals:
            return far[now]
        for dx, dy in STEPS:
            to = (x + dx, y + dy)
            if to not in floor:
                continue
            cost, then = 0, here
            if to in here:
                on = (to[0] + dx, to[1] + dy)
                if on not in floor or on in here:
                    continue
                cost, then = 1, (here - {to}) | {on}
            new = (to, then)
            if far[now] + cost < far.get(new, 1 << 30):
                far[new] = far[now] + cost
                (queue.append if cost else queue.appendleft)(new)
    return -1


def same_shape(rows: list[str]) -> str:
    """The hedges of a garden, turned and mirrored into one form."""
    forms, grid = [], [[c == "#" for c in row] for row in rows]
    for _ in range(4):
        grid = [list(r) for r in zip(*grid[::-1])]
        for g in (grid, [r[::-1] for r in grid]):
            forms.append("/".join("".join("#" if c else "." for c in r) for r in g))
    return min(forms)


def main() -> int:
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "data" / "gardens.json"
    gardens = json.loads(path.read_text())
    if len(sys.argv) > 2:  # one share of the work, see below
        print(json.dumps([fewest_pushes(g["rows"]) for g in gardens[int(sys.argv[2])::SHARES]]))
        return 0
    runs = [subprocess.Popen([sys.executable, __file__, str(path), str(k)], stdout=subprocess.PIPE) for k in range(SHARES)]
    found = [0] * len(gardens)
    for k, run in enumerate(runs):
        found[k::SHARES] = json.loads(run.communicate()[0])
    bad = [(i, g["pushes"], n) for i, (g, n) in enumerate(zip(gardens, found)) if g["pushes"] != n]
    shapes = len({same_shape(g["rows"]) for g in gardens})
    parts = [sum(g["part"] == p for g in gardens) for p in range(6)]
    print(f"{len(gardens)} gardens, parts {parts}, {shapes} different shapes, wrong: {bad[:5]}")
    return 0 if not bad and shapes == len(gardens) and parts == [30] * 6 else 1


if __name__ == "__main__":
    sys.exit(main())
