"""Bridge Isles: makes the books "Easy" to "Expert" and the boards of the days (scripts/level_books.gd).

Every board is grown island by island, then solved with the five named reasons that the game's hints use
(games/bridge-isles/scripts/logic.gd is the same solver). The reasons are sound, so a board they finish has
exactly one solution and never needs a guess. A separate search that knows none of the reasons
(`count_solutions`) checks that again for every board that is kept.

  python3 tools/levelgen/bridge_isles_books.py            # writes scripts/level_books.gd (about a minute)
  python3 tools/levelgen/bridge_isles_books.py --check    # only checks the boards in that file
"""
from __future__ import annotations

import random
import re
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "games/bridge-isles/scripts/level_books.gd"
RULES = ("all", "some", "close", "exit", "leave")
# name: columns, rows, fewest and most islands, how often a board needs more than counting, how many boards
KINDS = {
    "EASY": (7, 7, 9, 13, 0, 100),
    "MEDIUM": (7, 9, 13, 18, 1, 100),
    "HARD": (8, 10, 18, 24, 1, 100),
    "EXPERT": (9, 11, 25, 32, 2, 100),
    "DAY_EASY": (7, 7, 9, 13, 0, 106),
    "DAY_MEDIUM": (7, 9, 13, 18, 1, 106),
    "DAY_HARD": (8, 10, 18, 24, 1, 106),
    "DAY_EXPERT": (9, 11, 25, 32, 2, 53),
}
BOOKS = ("EASY", "MEDIUM", "HARD", "EXPERT")


class Board:
    """Islands in reading order; for each island first the pair to its right, then the pair below."""

    def __init__(self, cols: int, rows: int, isles: dict[tuple[int, int], int]):
        self.cols, self.rows = cols, rows
        self.at = sorted(isles)
        self.clues = [isles[p] for p in self.at]
        index = {p: i for i, p in enumerate(self.at)}
        self.edges: list[tuple[int, int]] = []
        for i, (r, c) in enumerate(self.at):
            for dr, dc in ((0, 1), (1, 0)):
                rr, cc = r + dr, c + dc
                while rr < rows and cc < cols and (rr, cc) not in index:
                    rr, cc = rr + dr, cc + dc
                if (rr, cc) in index:
                    self.edges.append((i, index[(rr, cc)]))
        self.touch: list[list[int]] = [[] for _ in self.at]
        for e, (a, b) in enumerate(self.edges):
            self.touch[a].append(e)
            self.touch[b].append(e)
        self.cross = [[f for f in range(len(self.edges)) if self._crosses(e, f)] for e in range(len(self.edges))]

    def _crosses(self, e: int, f: int) -> bool:
        (r1, c1), (r2, c2) = (self.at[i] for i in self.edges[e])
        (r3, c3), (r4, c4) = (self.at[i] for i in self.edges[f])
        if r1 == r2 and c3 == c4:
            return c1 < c3 < c2 and r3 < r1 < r4
        if c1 == c2 and r3 == r4:
            return c3 < c1 < c4 and r1 < r3 < r2
        return False


def view(b: Board, built: list[int], caps: list[int]) -> tuple[list[int], list[int]]:
    """What every island still needs, and how many more bridges every pair can take."""
    need = list(b.clues)
    for e, n in enumerate(built):
        for i in b.edges[e]:
            need[i] -= n
    room = []
    for e, (x, y) in enumerate(b.edges):
        blocked = any(built[f] for f in b.cross[e])
        room.append(0 if blocked else max(0, min(min(2, caps[e]) - built[e], need[x], need[y])))
    return need, room


def group(b: Board, built: list[int], start: int) -> set[int]:
    seen, stack = {start}, [start]
    while stack:
        i = stack.pop()
        for e in b.touch[i]:
            if built[e]:
                j = b.edges[e][0] + b.edges[e][1] - i
                if j not in seen:
                    seen.add(j)
                    stack.append(j)
    return seen


def shuts(b: Board, built: list[int], more: dict[int, int], start: int) -> bool:
    """Would these bridges finish a group of islands while others are left outside?"""
    after = [n + more.get(e, 0) for e, n in enumerate(built)]
    inside = group(b, after, start)
    if len(inside) == len(b.at):
        return False
    return all(sum(after[e] for e in b.touch[i]) == b.clues[i] for i in inside)


def next_step(b: Board, built: list[int], caps: list[int]):
    """(reason, {pair: bridges to add}, {pair: new limit}) or None. Easiest reason first."""
    need, room = view(b, built, caps)
    for i in range(len(b.at)):
        if need[i] > 0 and sum(room[e] for e in b.touch[i]) == need[i]:
            return "all", {e: room[e] for e in b.touch[i] if room[e]}, {}
    for i in range(len(b.at)):
        if need[i] > 0:
            total = sum(room[e] for e in b.touch[i])
            add = {e: need[i] - (total - room[e]) for e in b.touch[i] if need[i] > total - room[e]}
            if add:
                return "some", add, {}
    for e, (x, y) in enumerate(b.edges):
        if room[e] and need[x] == need[y] <= room[e] and shuts(b, built, {e: need[x]}, x):
            return "close", {}, {e: built[e] + need[x] - 1}
    for i in range(len(b.at)):
        inside = group(b, built, i)
        if min(inside) == i and len(inside) < len(b.at):
            out = [e for j in sorted(inside) for e in b.touch[j]
                   if room[e] and not (b.edges[e][0] in inside and b.edges[e][1] in inside)]
            if len(out) == 1:
                return "exit", {out[0]: 1}, {}
    for i in range(len(b.at)):
        if need[i] > 0:
            total = sum(room[e] for e in b.touch[i])
            for e in b.touch[i]:
                if room[e] and total - room[e] == need[i]:
                    if shuts(b, built, {f: room[f] for f in b.touch[i] if f != e and room[f]}, i):
                        return "leave", {e: 1}, {}
    return None


def solve(b: Board):
    built, caps, used = [0] * len(b.edges), [2] * len(b.edges), {r: 0 for r in RULES}
    while True:
        need, _ = view(b, built, caps)
        if not any(need):
            return (built, used) if len(group(b, built, 0)) == len(b.at) else (None, used)
        step = next_step(b, built, caps)
        if step is None:
            return None, used
        used[step[0]] += 1
        for e, n in step[1].items():
            built[e] += n
        for e, n in step[2].items():
            caps[e] = n


def count_solutions(b: Board, limit: int = 2) -> int:
    """Knows only the rules of the puzzle: totals, crossings and, at the end, one connected group."""
    lo, hi = [0] * len(b.edges), [2] * len(b.edges)

    def squeeze(lo, hi) -> bool:
        changed = True
        while changed:
            changed = False
            for e in range(len(lo)):
                if lo[e]:
                    for f in b.cross[e]:
                        if lo[f]:
                            return False
                        if hi[f]:
                            hi[f] = 0
                            changed = True
            for i, clue in enumerate(b.clues):
                low, high = sum(lo[e] for e in b.touch[i]), sum(hi[e] for e in b.touch[i])
                if low > clue or high < clue:
                    return False
                for e in b.touch[i]:
                    most, least = clue - (low - lo[e]), clue - (high - hi[e])
                    if hi[e] > most:
                        high -= hi[e] - most
                        hi[e] = most
                        changed = True
                    if lo[e] < least:
                        low += least - lo[e]
                        lo[e] = least
                        changed = True
                    if lo[e] > hi[e]:
                        return False
        return len(group(b, hi, 0)) == len(b.at)

    def search(lo, hi, found: int) -> int:
        if not squeeze(lo, hi):
            return found
        open_ = [e for e in range(len(lo)) if lo[e] < hi[e]]
        if not open_:
            return found + (len(group(b, lo, 0)) == len(b.at))
        e = open_[0]
        for n in range(lo[e], hi[e] + 1):
            low, high = list(lo), list(hi)
            low[e] = high[e] = n
            found = search(low, high, found)
            if found >= limit:
                break
        return found

    return search(lo, hi, 0)


def grow(rng: random.Random, cols: int, rows: int, least: int, goal: int) -> Board | None:
    """Islands never stand side by side, so a finger always has two squares for one island."""
    start = (rng.randrange(rows), rng.randrange(cols))
    sums, planks = {start: 0}, {}
    doubles = rng.uniform(0.25, 0.6)
    for _ in range(goal * 25):
        if len(sums) >= goal and rng.random() < 0.25:
            break
        r, c = rng.choice(list(sums))
        dr, dc = rng.choice(((0, 1), (1, 0), (0, -1), (-1, 0)))
        path, rr, cc = [], r + dr, c + dc
        reach = rng.choice((2, 2, 2, 3, 3, 4, 5))
        while 0 <= rr < rows and 0 <= cc < cols and (rr, cc) not in planks:
            if (rr, cc) in sums or len(path) + 1 == reach:
                break
            path.append((rr, cc))
            rr, cc = rr + dr, cc + dc
        else:
            continue
        new = (rr, cc) not in sums
        if not path or (new and (len(sums) >= goal or any((rr + a, cc + d) in sums for a, d in ((0, 1), (1, 0), (0, -1), (-1, 0))))):
            continue
        n = 2 if rng.random() < doubles else 1
        for p in path:
            planks[p] = True
        sums[(rr, cc)] = sums.get((rr, cc), 0) + n
        sums[(r, c)] += n
    if len(sums) < least:
        return None
    return Board(cols, rows, sums)


def text(b: Board, built: list[int]) -> str:
    cells = ["."] * (b.cols * b.rows)
    for (r, c), clue in zip(b.at, b.clues):
        cells[r * b.cols + c] = str(clue)
    return "%d%s|%s" % (b.cols, "".join(cells), "".join(map(str, built)))


def parse(line: str) -> tuple[Board, list[int]]:
    cells, built = line[1:].split("|")
    cols = int(line[0])
    isles = {(i // cols, i % cols): int(ch) for i, ch in enumerate(cells) if ch != "."}
    return Board(cols, len(cells) // cols, isles), [int(ch) for ch in built]


def shape(b: Board) -> tuple:
    """The same for every turned or mirrored copy."""
    forms = []
    for flip in (0, 1):
        for turn in range(4):
            spots = []
            for (r, c), clue in zip(b.at, b.clues):
                r, c = (r, -c) if flip else (r, c)
                for _ in range(turn):
                    r, c = c, -r
                spots.append((r, c, clue))
            top, left = min(s[0] for s in spots), min(s[1] for s in spots)
            forms.append(tuple(sorted((r - top, c - left, k) for r, c, k in spots)))
    return min(forms)


def effort(used: dict[str, int]) -> int:
    return used["all"] + 2 * used["some"] + 5 * used["close"] + 7 * used["exit"] + 9 * used["leave"]


def beyond(used: dict[str, int]) -> int:
    """Steps that need more than counting: the islands must stay one group."""
    return used["close"] + used["exit"] + used["leave"]


def batch(job: tuple[str, int]) -> list[tuple[int, str]]:
    kind, seed = job
    cols, rows, least, most, deep, _ = KINDS[kind]
    rng, out = random.Random("%s-%d" % (kind, seed)), []
    for _ in range(1500):
        b = grow(rng, cols, rows, least, rng.randint(least, most))
        if b is None or any(len({p[k] for p in b.at} & {0, last}) < 2 for k, last in ((0, rows - 1), (1, cols - 1))):
            continue  # the islands reach all four sides
        built, used = solve(b)
        if built is None or (beyond(used) < deep if deep else beyond(used) or not used["some"]):
            continue
        if count_solutions(b) == 1:
            out.append((effort(used), text(b, built)))
    return out


def ramp(pool: list[tuple[int, str]], n: int) -> list[str]:
    """`n` boards spread evenly over the pool, from little effort to much."""
    pool = sorted(pool)
    return [pool[int((i + 0.5) * len(pool) / n)][1] for i in range(n)]


def main() -> int:
    if "--check" in sys.argv:
        return check(OUT.read_text(encoding="utf-8"))
    seen, books = set(), {}
    jobs = [(kind, seed) for seed in range(24) for kind in BOOKS]
    found: dict[str, list[tuple[int, str]]] = {kind: [] for kind in BOOKS}
    with ProcessPoolExecutor(8) as pool:
        for (kind, _), boards in zip(jobs, pool.map(batch, jobs)):
            for score, line in boards:
                key = shape(parse(line)[0])
                if key not in seen:
                    seen.add(key)
                    found[kind].append((score, line))
    for kind in BOOKS:
        mine = sorted(found[kind])
        amount, days = KINDS[kind][5], KINDS["DAY_" + kind][5]
        print(kind, len(mine), "found", flush=True)
        mine = mine[-min(len(mine), 5 * (amount + days)):] if kind in ("HARD", "EXPERT") else mine
        if len(mine) < amount + days:
            return 1
        both = ramp(mine, amount + days)
        extra = {round((i + 0.5) * len(both) / days) for i in range(days)}
        extra = {min(i, len(both) - 1) for i in extra}
        books["DAY_" + kind] = [line for i, line in enumerate(both) if i in extra]
        books[kind] = [line for i, line in enumerate(both) if i not in extra]
    books = {kind: books[kind] for kind in KINDS}
    lines = ["extends RefCounted",
             "## Boards 181 to 580 and the boards of the days. Made by tools/levelgen/bridge_isles_books.py;",
             "## never edit by hand. One string is one board: the number of columns, every square from the top",
             "## left (a number is an island), then the bridges of the solution, pair by pair (scripts/boards.gd).", ""]
    for kind, book in books.items():
        lines.append("const %s: Array = [" % kind)
        lines += ['\t"%s",' % line for line in book]
        lines += ["]", ""]
    OUT.write_text("\n".join(lines), encoding="utf-8")
    return check(OUT.read_text(encoding="utf-8"))


def check_line(line: str) -> tuple[bool, dict[str, int], int]:
    b, built = parse(line)
    found, used = solve(b)
    return found == built and count_solutions(b) == 1, used, len(b.at)


def check(source: str) -> int:
    bad = 0
    shapes = set()
    with ProcessPoolExecutor(8) as pool:
        for kind, body in re.findall(r"const (\w+): Array = \[\n(.*?)\n\]", source, re.S):
            lines = re.findall(r'"([^"]+)"', body)
            shapes |= {shape(parse(line)[0]) for line in lines}
            results = list(pool.map(check_line, lines, chunksize=8))
            bad += sum(not ok for ok, _, _ in results) + (len(lines) != KINDS[kind][5])
            total = {r: sum(used[r] for _, used, _ in results) for r in RULES}
            isles = [n for _, _, n in results]
            print("%-11s %3d boards, %d to %d islands, steps %s, wrong %d" % (
                kind, len(lines), min(isles), max(isles), total, sum(not ok for ok, _, _ in results)))
    count = sum(k[5] for k in KINDS.values())
    print("different boards: %d of %d" % (len(shapes), count))
    return 1 if bad or len(shapes) != count else 0


if __name__ == "__main__":
    sys.exit(main())
