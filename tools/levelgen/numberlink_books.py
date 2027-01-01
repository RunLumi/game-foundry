#!/usr/bin/env python3
"""Chooses the boards of Numberlink Paths 1.1.0 and writes games/numberlink-paths/scripts/level_books.gd.

numberlink_books.cpp makes boards with one solution that the reasons of the hints finish alone.
This script takes the most winding ones, drops every board that is another one turned or mirrored
(also against the boards of 1.0), and sorts each book from easier to harder.

DO NOT RUN AGAIN for a shipped game: saves name boards by number, and another compiler or
standard library draws others.
Usage: python3 tools/levelgen/numberlink_books.py
"""
from __future__ import annotations

import json
import re
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAME = ROOT / "games/numberlink-paths"
OLD = "863362ad6:games/numberlink-paths/scripts/level_factory.gd"  # the boards of 1.0, as last committed
# size, level (0 one way on, 1 look one square ahead, 2 look further), least and most steps of that level
PLAN = {
    "EASY": [(5, 5, 0, 0, 0, 0, 15), (5, 6, 0, 0, 0, 0, 25), (6, 6, 0, 0, 0, 0, 30), (6, 7, 0, 0, 0, 0, 30)],
    "MEDIUM": [(6, 7, 1, 1, 1, 4, 50), (7, 7, 1, 1, 1, 4, 50), (7, 8, 1, 1, 1, 4, 50)],
    "HARD": [(7, 8, 1, 1, 7, 99, 50), (7, 9, 1, 1, 8, 99, 50), (8, 8, 1, 1, 8, 99, 50)],
    "EXPERT": [(8, 8, 2, 2, 2, 99, 40), (8, 9, 2, 2, 2, 99, 50), (8, 10, 2, 2, 2, 99, 60)],
    "DAY_EASY": [(6, 7, 0, 0, 0, 0, 106)],
    "DAY_MEDIUM": [(7, 8, 1, 1, 1, 4, 106)],
    "DAY_HARD": [(8, 9, 1, 1, 8, 99, 106)],
    "DAY_EXPERT": [(8, 10, 2, 2, 2, 99, 53)],
}


def cells(line: str, w: int) -> list[int]:
    start, dirs = line.split(":")
    out = [int(start)]
    for d in dirs:
        out.append(out[-1] + (-w, 1, w, -1)[int(d)])
    return out


def shape(w: int, h: int, stops: list[tuple[int, int]]) -> tuple:
    views = []
    for turn in range(8):
        def at(p: int) -> int:
            x, y = p % w, p // w
            x = w - 1 - x if turn & 2 else x
            y = h - 1 - y if turn & 4 else y
            return x * h + y if turn & 1 else y * w + x
        views.append((h if turn & 1 else w, tuple(sorted(tuple(sorted((at(a), at(b)))) for a, b in stops))))
    return min(views)


def bends(text: str) -> int:
    return sum(a != b for part in text.split(";") for a, b in zip(part.split(":")[1], part.split(":")[1][1:]))


def run(job: tuple) -> list[dict]:
    exe, seed, (w, h, lo, hi, few, many, want) = job
    raw = subprocess.run([exe, *map(str, (w, h, want * 40, lo, hi, few, many, seed, 45))], capture_output=True, text=True, encoding="utf-8", check=True).stdout
    out = []
    for row in raw.splitlines():
        _w, _h, level, steps, text = row.split()
        ends = [(c[0], c[-1]) for c in (cells(p, w) for p in text.split(";"))]
        out.append({"w": w, "h": h, "level": int(level), "steps": int(steps), "text": text, "bends": bends(text) / (w * h), "shape": shape(w, h, ends)})
    return sorted(out, key=lambda b: -b["bends"])


def old_boards() -> list[str]:
    """The 110 boards of 1.0 in the new notation; a line is walked from its first stop."""
    out = []
    for raw in re.findall(r"^\s*(\{\"name\".*\}),?\s*$", subprocess.run(["git", "show", OLD], cwd=ROOT, capture_output=True, text=True, encoding="utf-8", check=True).stdout, re.M):
        board = json.loads(raw)
        grid = board["solution"]
        n = round(len(grid) ** 0.5)
        ends: dict[int, list[int]] = {}
        for cell, number in board["endpoints"]:
            ends.setdefault(number, []).append(cell)
        parts = []
        for number in sorted(ends):
            a, b = ends[number]
            path, dirs = [a], ""
            while path[-1] != b:
                c = path[-1]
                near = [(d, c + s) for d, s in enumerate((-n, 1, n, -1)) if 0 <= c + s < n * n and not (d in (1, 3) and (c + s) // n != c // n)]
                ways = [(d, q) for d, q in near if grid[q] == number and q not in path]
                assert len(ways) == 1, (board["name"], number)
                dirs += str(ways[0][0])
                path.append(ways[0][1])
            assert len(path) == grid.count(number)
            parts.append(f"{a}:{dirs}")
        out.append(f"{n}x{n} " + ";".join(parts))
    assert len(out) == 110
    return out


def main() -> None:
    exe = str(Path(tempfile.mkdtemp()) / "nl")
    subprocess.run(["clang++", "-O2", "-std=c++17", "-o", exe, str(Path(__file__).with_suffix(".cpp"))], check=True)
    old = old_boards()
    seen = set()
    for row in old:
        size, text = row.split(" ")
        w, h = map(int, size.split("x"))
        seen.add(shape(w, h, [(c[0], c[-1]) for c in (cells(p, w) for p in text.split(";"))]))
    jobs = [(name, (exe, 7000 + i * 131 + len(name), part)) for name, parts in PLAN.items() for i, part in enumerate(parts)]
    with ThreadPoolExecutor(6) as pool:
        made = list(pool.map(lambda j: run(j[1]), jobs))
    books: dict[str, list[str]] = {name: [] for name in PLAN}
    for (name, (_exe, _seed, part)), found in zip(jobs, made):
        chosen = []
        for board in found:
            if board["shape"] not in seen and len(chosen) < part[6]:
                seen.add(board["shape"])
                chosen.append(board)
        assert len(chosen) == part[6], (name, part, len(chosen))
        chosen.sort(key=lambda b: (b["steps"], b["bends"]))
        print(name, part[:2], "from", len(found), "bends %.2f to %.2f" % (min(b["bends"] for b in chosen), max(b["bends"] for b in chosen)),
              "steps", chosen[0]["steps"], chosen[-1]["steps"], "lines", sorted({b["text"].count(";") + 1 for b in chosen}))
        books[name] += [f"{b['w']}x{b['h']} {b['text']}" for b in chosen]
    text = ["extends RefCounted", "## Made by tools/levelgen/numberlink_books.py, do not edit or make again: saves name boards by",
            "## number. \"8x10 4:112;10:322\" is 8 squares wide and 10 high; line 1 starts at square 4 and goes",
            "## right, right, down (0 up, 1 right, 2 down, 3 left). Line numbers follow the order.", ""]
    for name, rows in {**books, "FIRST": old}.items():
        text.append(f"const {name}: Array[String] = [")
        text += [f'\t"{row}",' for row in rows]
        text += ["]", ""]
    (GAME / "scripts/level_books.gd").write_text("\n".join(text).rstrip() + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
