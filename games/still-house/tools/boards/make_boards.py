#!/usr/bin/env python3
"""Makes data/boards.json for Still House: 180 Heyawake boards, thirty of each of six sizes.

Run from the game's folder:  python tools/boards/make_boards.py  (fixed seed).

A board is a floor plan cut into rectangular rooms. Some squares get a screen. The rules:
  1. two screens never stand side by side (corners may touch);
  2. the floor without screens stays in one piece;
  3. a room with a number holds exactly that many screens;
  4. no straight line of open floor passes through three rooms (the wind).

A board is kept only when an exhaustive search finds exactly one answer, and when its answer does not look
like the answer of another board of its size, turned or mirrored. The first ten of each size fall to the two
hint rules that need nothing but what is on the board (`deduce` without `ahead`, as scripts/board.gd `reason`
in its first pass). The other twenty follow in order of what the hint's rules leave open with a step ahead.

Written apart from scripts/board.gd, whose own search checks every board again in tests/test_board.gd.
"""
import json
import random
import sys
from itertools import combinations
from pathlib import Path

SIZES = [(5, 5), (6, 6), (6, 7), (7, 7), (7, 8), (7, 9)]
EACH = 30
EASY = 10  # of each size: solved by the hint rules alone
SEED = 20270101
NODE_CAP = 400_000
MIN_SCREENS = {25: 5, 36: 7, 42: 8, 49: 10, 56: 11, 63: 13}
OUT = Path(__file__).resolve().parents[2] / "data" / "boards.json"


class Plan:
    """Rooms on a grid. `room[i]` is the room of square i = y * w + x; `clue[r]` is -1 for no number."""

    def __init__(self, w, h, rects):
        self.w, self.h, self.n = w, h, w * h
        self.rects = rects
        self.room = [-1] * self.n
        self.cells = []
        for r, (x, y, rw, rh) in enumerate(rects):
            cells = [yy * w + xx for yy in range(y, y + rh) for xx in range(x, x + rw)]
            for i in cells:
                self.room[i] = r
            self.cells.append(cells)
        self.last = [max(c) for c in self.cells]
        self.near = []
        for i in range(self.n):
            x, y = i % w, i // w
            self.near.append([j for j, ok in ((i - 1, x > 0), (i + 1, x < w - 1), (i - w, y > 0), (i + w, y < h - 1)) if ok])


def make_rects(w, h, rng):
    taken = [False] * (w * h)
    rects = []
    for y in range(h):
        for x in range(w):
            if taken[y * w + x]:
                continue
            room_w = 0
            while x + room_w < w and not taken[y * w + x + room_w] and room_w < 3:
                room_w += 1
            rw = rng.choice([k for k in (1, 2, 2, 3, 3, 3) if k <= room_w])
            rh = rng.choice([k for k in (1, 2, 2, 3, 3, 3) if k <= h - y])
            if rw * rh == 1 and rng.random() < 0.8:
                if room_w > 1:
                    rw = 2
                elif h - y > 1:
                    rh = 2
            for yy in range(y, y + rh):
                for xx in range(x, x + rw):
                    taken[yy * w + xx] = True
            rects.append((x, y, rw, rh))
    return rects


def connected(plan, val):
    """Is everything that is not a screen in one piece? Unknown squares count as floor."""
    start = -1
    total = 0
    for i in range(plan.n):
        if val[i] != 1:
            total += 1
            if start < 0:
                start = i
    if start < 0:
        return False
    seen = [False] * plan.n
    seen[start] = True
    todo = [start]
    got = 1
    while todo:
        i = todo.pop()
        for j in plan.near[i]:
            if val[j] != 1 and not seen[j]:
                seen[j] = True
                got += 1
                todo.append(j)
    return got == total


def windy(plan, val, i, step, stop_x):
    """Does the run of floor that ends at i, going back by `step`, pass through three rooms?"""
    rooms = 1
    here = plan.room[i]
    j = i
    while True:
        if step == 1 and j % plan.w == 0:
            return False
        j -= step
        if j < 0 or val[j] != 0:
            return False
        if plan.room[j] != here:
            rooms += 1
            here = plan.room[j]
            if rooms >= 3:
                return True


def solve(plan, clue, limit, rng=None, cap=NODE_CAP):
    """Every answer as a list of 0/1 per square; stops at `limit`. Returns (answers, nodes); nodes is -1 past the cap."""
    val = [-1] * plan.n
    count = [0] * len(plan.cells)
    found = []
    nodes = [0]
    w = plan.w

    def go(k):
        if len(found) >= limit or nodes[0] < 0:
            return
        nodes[0] += 1
        if nodes[0] > cap:
            nodes[0] = -1
            return
        if k == plan.n:
            found.append(val[:])
            return
        r = plan.room[k]
        order = [1, 0]
        if rng is not None and rng.random() < 0.72:
            order = [0, 1]
        for v in order:
            if v == 1:
                if (k % w > 0 and val[k - 1] == 1) or (k >= w and val[k - w] == 1):
                    continue
                if clue[r] >= 0 and count[r] + 1 > clue[r]:
                    continue
                val[k] = 1
                count[r] += 1
                if (plan.last[r] != k or clue[r] < 0 or count[r] == clue[r]) and connected(plan, val):
                    go(k + 1)
                count[r] -= 1
                val[k] = -1
            else:
                if clue[r] >= 0:
                    rest = sum(1 for i in plan.cells[r] if i > k)
                    if count[r] + rest < clue[r]:
                        continue
                    if plan.last[r] == k and count[r] != clue[r]:
                        continue
                val[k] = 0
                if not windy(plan, val, k, 1, True) and not windy(plan, val, k, w, False):
                    go(k + 1)
                val[k] = -1
            if len(found) >= limit or nodes[0] < 0:
                return

    go(0)
    return found, nodes[0]


def run_rooms(plan, cells):
    rooms = 0
    here = -1
    for i in cells:
        if plan.room[i] != here:
            rooms += 1
            here = plan.room[i]
    return rooms


def deduce(plan, clue, ahead=True):
    """The hint rules of the game, applied until nothing changes. Returns the set of screens they find.

    Without `ahead`, only what anybody can see counts as open floor: squares beside a screen and the rest of
    a room that holds its number. With it, also squares that no way to fill their room uses, and squares
    where a screen would cut the floor in two (scripts/board.gd `reason`)."""
    screens = set()
    w, h = plan.w, plan.h
    deep = set()

    def plain():
        floor = set(deep)
        for i in screens:
            floor.update(plan.near[i])
        for r, cells in enumerate(plan.cells):
            if clue[r] >= 0 and sum(1 for i in cells if i in screens) == clue[r]:
                floor.update(i for i in cells if i not in screens)
        return floor

    def ways_of(r, floor):
        cells = plan.cells[r]
        if clue[r] < 0:
            return [], []
        need = clue[r] - sum(1 for i in cells if i in screens)
        free = [i for i in cells if i not in screens and i not in floor]
        if not free or need <= 0:
            return free, []
        return free, [c for c in combinations(free, need) if all(b not in plan.near[a] for a, b in combinations(c, 2))]

    def forced(floor):
        for r in range(len(plan.cells)):
            free, ways = ways_of(r, floor)
            for i in free:
                if ways and all(i in c for c in ways):
                    return i
        for i in range(plan.n):
            if i in screens or i in floor:
                continue
            x, y = i % w, i // w
            row = [i]
            xx = x - 1
            while xx >= 0 and (y * w + xx) in floor:
                row.insert(0, y * w + xx)
                xx -= 1
            xx = x + 1
            while xx < w and (y * w + xx) in floor:
                row.append(y * w + xx)
                xx += 1
            col = [i]
            yy = y - 1
            while yy >= 0 and (yy * w + x) in floor:
                col.insert(0, yy * w + x)
                yy -= 1
            yy = y + 1
            while yy < h and (yy * w + x) in floor:
                col.append(yy * w + x)
                yy += 1
            if run_rooms(plan, row) >= 3 or run_rooms(plan, col) >= 3:
                return i
        return -1

    while True:
        deep = set()
        floor = plain()
        i = forced(floor)
        if i < 0 and ahead:
            changed = True
            while changed and i < 0:
                changed = False
                for r in range(len(plan.cells)):
                    free, ways = ways_of(r, floor)
                    for j in free:
                        if ways and not any(j in c for c in ways):
                            floor.add(j)
                            changed = True
                for j in range(plan.n):
                    if j in screens or j in floor:
                        continue
                    val = [1 if k in screens or k == j else 0 for k in range(plan.n)]
                    if not connected(plan, val):
                        floor.add(j)
                        changed = True
                if changed:
                    i = forced(floor)
        if i < 0:
            return screens
        screens.add(i)


def signatures(w, h, rects, clue):
    """The plan as it looks turned and mirrored, so that no board comes twice."""
    out = set()
    for swap in ((False, True) if w == h else (False,)):
        for flip_x in (False, True):
            for flip_y in (False, True):
                items = []
                for (x, y, rw, rh), n in zip(rects, clue):
                    a, b, c, d = x, y, x + rw, y + rh
                    if flip_x:
                        a, c = w - c, w - a
                    if flip_y:
                        b, d = h - d, h - b
                    if swap:
                        a, b, c, d = b, a, d, c
                    items.append((a, b, c, d, n))
                out.add(tuple(sorted(items)))
    return out


def pictures(w, h, answer):
    """The answer as a picture, turned and mirrored, so that no two boards of a size end up looking alike."""
    out = set()
    grid = [[answer[y * w + x] for x in range(w)] for y in range(h)]
    for swap in ((False, True) if w == h else (False,)):
        for flip_x in (False, True):
            for flip_y in (False, True):
                g = [row[::-1] if flip_x else row[:] for row in grid]
                if flip_y:
                    g = g[::-1]
                if swap:
                    g = [list(col) for col in zip(*g)]
                out.add(tuple(tuple(row) for row in g))
    return out


def candidate(w, h, rng):
    rects = make_rects(w, h, rng)
    if sum(1 for r in rects if r[2] * r[3] == 1) > 2 or len(rects) < (w * h) // 7:
        return None
    plan = Plan(w, h, rects)
    blank = [-1] * len(rects)
    found, _ = solve(plan, blank, 1, rng, cap=20000)
    if not found:
        return None
    answer = found[0]
    if sum(answer) < MIN_SCREENS[w * h]:
        return None
    clue = [sum(answer[i] for i in cells) for cells in plan.cells]
    found, nodes = solve(plan, clue, 2)
    if nodes < 0 or len(found) != 1:
        return None
    order = list(range(len(rects)))
    rng.shuffle(order)
    drop = rng.choice([0, 0, 1, 2, 3, 4])
    for r in order:
        if drop == 0:
            break
        kept = clue[r]
        clue[r] = -1
        found, n2 = solve(plan, clue, 2)
        if n2 < 0 or len(found) != 1:
            clue[r] = kept
        else:
            drop -= 1
            nodes = n2
    want = {i for i in range(plan.n) if answer[i] == 1}
    seen = deduce(plan, clue, ahead=False)
    got = deduce(plan, clue)
    if not seen <= want or not got <= want:
        raise SystemExit("the hint rules found a screen that is not in the answer")
    return {"w": w, "h": h, "rects": rects, "clue": clue, "answer": answer, "plain": len(want - seen), "open": len(want - got), "nodes": nodes,
            "picture": pictures(w, h, answer)}


def main():
    rng = random.Random(SEED)
    boards = []
    for w, h in SIZES:
        seen = set()
        shown = set()
        easy, hard = [], []
        tries = 0
        while len(easy) < EASY or len(hard) < EACH - EASY:
            tries += 1
            if tries > 400000:
                raise SystemExit("too few boards of %dx%d" % (w, h))
            c = candidate(w, h, rng)
            if c is None:
                continue
            sigs = signatures(w, h, c["rects"], c["clue"])
            if sigs & seen:
                continue
            if c["picture"] & shown:
                continue
            if c["plain"] == 0 and len(easy) < EASY:
                easy.append(c)
            elif c["plain"] > 0 and len(hard) < EACH - EASY:
                hard.append(c)
            else:
                continue
            seen |= sigs
            shown |= c["picture"]
        easy.sort(key=lambda c: (c["nodes"], sum(c["answer"])))
        hard.sort(key=lambda c: (c["open"], c["plain"], c["nodes"]))
        print("%dx%d: %d tries; easy nodes %d..%d; hard open %d..%d" % (
            w, h, tries, easy[0]["nodes"], easy[-1]["nodes"], hard[0]["open"], hard[-1]["open"]), file=sys.stderr)
        for c in easy + hard:
            boards.append({
                "w": w, "h": h,
                "rooms": [[x, y, rw, rh, n] for (x, y, rw, rh), n in zip(c["rects"], c["clue"])],
                "answer": ["".join("#" if c["answer"][y * w + x] else "." for x in range(w)) for y in range(h)],
            })
    OUT.write_text("[\n" + ",\n".join(json.dumps(b, separators=(",", ":")) for b in boards) + "\n]\n", encoding="utf-8", newline="\n")
    print("wrote %d boards to %s" % (len(boards), OUT), file=sys.stderr)


if __name__ == "__main__":
    main()
