"""Choose the 300 Expert boards from pools made by dev/expert_gen.c and write data/expert.json.

Usage: python3 dev/pick_expert.py <pool.txt> [...]   choose and write
       python3 dev/pick_expert.py --verify           check the shipped file, without the game's code

The chosen boards climb in effort (the weighted number of reasons a solution takes). No two are
the same board turned, mirrored or renumbered.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "data" / "expert.json"
COUNT = 300


def turns() -> list[list[int]]:
    """The eight ways to turn or mirror the grid, as index lists."""
    out = []
    for flip in (False, True):
        cells = [(r, c) for r in range(9) for c in range(9)]
        if flip:
            cells = [(c, r) for r, c in cells]
        for _ in range(4):
            out.append([r * 9 + c for r, c in cells])
            cells = [(c, 8 - r) for r, c in cells]
    return out


TURNS = turns()


def canon(sol: str) -> str:
    """The same text for every turn, mirror image and renumbering of a solved grid."""
    best = ""
    for turn in TURNS:
        names: dict[str, str] = {}
        text = "".join(names.setdefault(sol[i], str(len(names) + 1)) for i in turn)
        best = min(best or text, text)
    return best


def shape(cages: str) -> str:
    best = ""
    for turn in TURNS:
        names: dict[str, str] = {}
        text = "".join(names.setdefault(cages[i], chr(48 + len(names))) for i in turn)
        best = min(best or text, text)
    return best


def check(board: dict) -> list[str]:
    sol, cages = board["s"], board["c"]
    faults = []
    units = [[r * 9 + c for c in range(9)] for r in range(9)]
    units += [[r * 9 + c for r in range(9)] for c in range(9)]
    units += [[(b // 3 * 3 + k // 3) * 9 + b % 3 * 3 + k % 3 for k in range(9)] for b in range(9)]
    if len(sol) != 81 or len(cages) != 81:
        return ["wrong length"]
    if any({sol[i] for i in u} != set("123456789") for u in units):
        faults.append("not a sudoku")
    for name in sorted(set(cages)):
        cells = [i for i in range(81) if cages[i] == name]
        if not 2 <= len(cells) <= 5:
            faults.append(f"cage {name} has {len(cells)} squares")
        if len({sol[i] for i in cells}) != len(cells):
            faults.append(f"cage {name} repeats a number")
        seen, todo = {cells[0]}, [cells[0]]
        while todo:
            i = todo.pop()
            near = [i - 9, i + 9] + ([i - 1] if i % 9 else []) + ([i + 1] if i % 9 < 8 else [])
            for j in near:
                if j in cells and j not in seen:
                    seen.add(j)
                    todo.append(j)
        if len(seen) != len(cells):
            faults.append(f"cage {name} is in two parts")
    return faults


def verify() -> int:
    boards = json.loads(OUT.read_text(encoding="utf-8"))
    faults = [f"board {n}: {f}" for n, b in enumerate(boards, 1) for f in check(b)]
    if len({canon(b["s"]) for b in boards}) != len(boards):
        faults.append("a solution comes twice")
    if len({shape(b["c"]) for b in boards}) != len(boards):
        faults.append("a set of cages comes twice")
    if [b["e"] for b in boards] != sorted(b["e"] for b in boards):
        faults.append("effort does not climb")
    print(f"{len(boards)} boards, {len(faults)} faults")
    print("\n".join(faults[:20]))
    return 1 if faults or len(boards) != COUNT else 0


def main(argv: list[str]) -> int:
    if argv[:1] == ["--verify"]:
        return verify()
    pool, seen = [], set()
    for name in argv:
        for line in Path(name).read_text(encoding="utf-8").splitlines():
            parts = line.split()
            board = {"s": parts[-2], "c": parts[-1], "e": int(parts[1])}
            key = canon(board["s"])
            if key not in seen and not check(board):
                seen.add(key)
                pool.append(board)
    pool.sort(key=lambda b: (b["e"], b["s"]))
    if len(pool) < COUNT:
        print(f"only {len(pool)} boards")
        return 1
    last = len(pool) - 1
    chosen = [pool[round(k * last / (COUNT - 1))] for k in range(COUNT)]
    rows = ",\n".join(json.dumps(b, separators=(",", ":")) for b in chosen)
    OUT.write_text(f"[\n{rows}\n]\n", encoding="utf-8")
    return verify()


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
