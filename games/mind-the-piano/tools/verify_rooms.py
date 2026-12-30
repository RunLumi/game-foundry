#!/usr/bin/env python3
"""Independent proof of data/rooms.json, written from the rules in DESIGN.md ("Rules as built"),
not ported from tools/rooms.c.

For each room it checks the start (pieces on the floor, no overlaps with each other or with pillars,
the piano not at the door, the goal clear of pillars and flush against the wall named by side), then
breadth-first searches FORWARD from the start: a move is one piece slid any distance along free
squares, round corners included. It confirms the least number of moves to the piano at the goal is
`min` and that the number of reachable positions is `states`. Pieces of the same kind are
interchangeable, so a position is the sorted anchors of each kind; positions are integer bitmasks.

Finally it checks that no two rooms are the same after a turn or a mirror (door and pillars included).

usage: verify_rooms.py [from] [to]
       rooms from (inclusive) up to to (exclusive); default 0 60. Ranges can run side by side.
exit 0 when every checked room passes, 1 on any problem
"""
import json
import pathlib
import sys
import time

GAME = pathlib.Path(__file__).resolve().parents[1]
ROOMS = GAME / "data" / "rooms.json"

# Piece shapes as squares offset from the anchor (the top left corner of the bounding box).
# Kind 0 is the piano. Kinds 6 to 9 are corner sofas of three squares, each missing one corner of a 2x2.
SHAPE = {
    0: [(0, 0), (1, 0), (0, 1), (1, 1)],
    1: [(0, 0)],
    2: [(0, 0), (1, 0)],
    3: [(0, 0), (0, 1)],
    4: [(0, 0), (1, 0), (2, 0)],
    5: [(0, 0), (0, 1), (0, 2)],
    6: [(0, 0), (0, 1), (1, 1)],  # missing top right
    7: [(0, 0), (1, 0), (0, 1)],  # missing bottom right
    8: [(0, 0), (1, 0), (1, 1)],  # missing bottom left
    9: [(1, 0), (0, 1), (1, 1)],  # missing top left
}
KINDS = 10
SIDE_NAME = {0: "bottom", 1: "right", 2: "left", 3: "top"}


def squares(kind: int, anchor: int, w: int, h: int) -> list[tuple[int, int]] | None:
    """Points (x, y) a piece covers, or None when any of them leaves the room."""
    x0, y0 = anchor % w, anchor // w
    out = []
    for dx, dy in SHAPE[kind]:
        x, y = x0 + dx, y0 + dy
        if x >= w or y >= h:
            return None
        out.append((x, y))
    return out


def mask_of(kind: int, anchor: int, w: int, h: int) -> int | None:
    pts = squares(kind, anchor, w, h)
    if pts is None:
        return None
    m = 0
    for x, y in pts:
        m |= 1 << (y * w + x)
    return m


def bits(m: int, n: int) -> list[int]:
    return [c for c in range(n) if m >> c & 1]


def start_problems(i: int, r: dict) -> list[str]:
    problems = []
    w, h, n = r["w"], r["h"], r["w"] * r["h"]
    if r["ch"] != i // 10:
        problems.append("ch %d but room %d is in chapter %d" % (r["ch"], i, i // 10))
    if w not in (4, 5) or h not in (4, 5, 6):
        problems.append("size %dx%d is outside 4-5 wide and 4-6 high" % (w, h))
    if r["side"] not in SIDE_NAME:
        problems.append("side %r is not 0 to 3" % (r["side"],))
        return problems
    if r["pillars"] >> n:
        problems.append("pillar bits outside the room")
    pieces = r["pieces"]
    if not pieces or pieces[0][0] != 0:
        problems.append("piece 0 is not the piano")
    if sum(1 for k, _ in pieces if k == 0) != 1:
        problems.append("the piano kind 0 is not used exactly once")
    occ = r["pillars"]
    for idx, (k, a) in enumerate(pieces):
        if k not in SHAPE:
            problems.append("piece %d has unknown kind %r" % (idx, k))
            continue
        if not 0 <= a < n:
            problems.append("piece %d anchor %d is outside the room" % (idx, a))
            continue
        m = mask_of(k, a, w, h)
        if m is None:
            problems.append("piece %d (kind %d at %d) leaves the room" % (idx, k, a))
            continue
        if m & occ:
            problems.append("piece %d overlaps a pillar or another piece at the start" % idx)
        occ |= m
    goal = r["goal"]
    if not 0 <= goal < n:
        problems.append("goal %d is outside the room" % goal)
        return problems
    gm = mask_of(0, goal, w, h)
    if gm is None:
        problems.append("the piano at the goal leaves the room")
        return problems
    if gm & r["pillars"]:
        problems.append("a pillar covers the goal")
    if pieces and pieces[0][1] == goal:
        problems.append("the piano is at the goal at the start")
    xs = [c % w for c in bits(gm, n)]
    ys = [c // w for c in bits(gm, n)]
    flush = {
        0: max(ys) == h - 1,
        1: max(xs) == w - 1,
        2: min(xs) == 0,
        3: min(ys) == 0,
    }[r["side"]]
    if not flush:
        problems.append("the goal is not against the %s wall" % SIDE_NAME[r["side"]])
    return problems


def search(r: dict) -> tuple[int | None, int]:
    """Breadth-first over interchangeable positions from the start. Returns (least moves to the piano
    at the goal or None, number of reachable positions). Positions are expanded even after the piano
    reaches the goal, so that every position reachable by moves is counted."""
    w, h = r["w"], r["h"]
    pillars = r["pillars"]
    cache = {}

    def mk(k: int, a: int) -> int | None:
        key = (k, a)
        if key not in cache:
            cache[key] = mask_of(k, a, w, h)
        return cache[key]

    buckets = [[] for _ in range(KINDS)]
    for k, a in r["pieces"]:
        buckets[k].append(a)
    start = tuple(tuple(sorted(b)) for b in buckets)

    def moves(s: tuple) -> object:
        occ = pillars
        for k in range(KINDS):
            for a in s[k]:
                occ |= mk(k, a)
        for k in range(KINDS):
            anchors = s[k]
            for a in sorted(set(anchors)):
                free = occ & ~mk(k, a)  # everything except this piece and what it covers
                reached = []
                seen = {a}
                stack = [a]
                while stack:
                    p = stack.pop()
                    x, y = p % w, p // w
                    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                        if 0 <= nx < w and 0 <= ny < h:
                            t = ny * w + nx
                            if t not in seen:
                                m = mk(k, t)
                                if m is not None and not (m & free):
                                    seen.add(t)
                                    stack.append(t)
                                    reached.append(t)
                for t in reached:
                    lst = list(anchors)
                    lst.remove(a)
                    lst.append(t)
                    lst.sort()
                    ns = list(s)
                    ns[k] = tuple(lst)
                    yield tuple(ns)

    seen = {start: 0}
    layer = [start]
    depth = 0
    first = None
    while layer:
        nxt = []
        for s in layer:
            if first is None and s[0][0] == r["goal"]:
                first = depth
            for t in moves(s):
                if t not in seen:
                    seen[t] = depth + 1
                    nxt.append(t)
        layer = nxt
        depth += 1
    return first, len(seen)


def symmetric_forms(r: dict) -> list[tuple]:
    """The room under each of the eight turns and mirrors, as comparable tuples."""
    w, h = r["w"], r["h"]
    n = w * h

    def pt(c: int) -> tuple[int, int]:
        return (c % w, c // w)

    pillars = [pt(c) for c in bits(r["pillars"], n)]
    pieces = []
    for k, a in r["pieces"]:
        pieces.append((1 if k == 0 else 0, squares(k, a, w, h)))
    gx, gy = pt(r["goal"])
    side = r["side"]
    if side == 0:
        door = [(gx, h), (gx + 1, h)]
    elif side == 1:
        door = [(w, gy), (w, gy + 1)]
    elif side == 2:
        door = [(-1, gy), (-1, gy + 1)]
    else:
        door = [(gx, -1), (gx + 1, -1)]

    def tr(p: tuple[int, int], mirror: int, rot: int) -> tuple[int, int]:
        x, y = p
        if mirror:
            x = w - 1 - x
        cw, ch = w, h
        for _ in range(rot):
            x, y = ch - 1 - y, x  # a clockwise quarter turn
            cw, ch = ch, cw
        return x, y

    forms = []
    for mirror in (0, 1):
        for rot in range(4):
            W2, H2 = (h, w) if rot % 2 else (w, h)
            P = tuple(sorted(tr(p, mirror, rot) for p in pillars))
            D = tuple(sorted(tr(p, mirror, rot) for p in door))
            PC = tuple(sorted(
                (flag, tuple(sorted(tr(p, mirror, rot) for p in cells)))
                for flag, cells in pieces
            ))
            forms.append((W2, H2, P, D, PC))
    return forms


def main(argv: list[str]) -> int:
    lo, hi = 0, 60
    if len(argv) >= 1:
        lo = int(argv[0])
    if len(argv) >= 2:
        hi = int(argv[1])
    rooms = json.loads(ROOMS.read_text(encoding="utf-8"))
    total_problems = []
    if len(rooms) != 60:
        total_problems.append("there are %d rooms, expected 60" % len(rooms))
    if not 0 <= lo <= hi <= len(rooms):
        print("range %d to %d is not inside 0..%d" % (lo, hi, len(rooms)))
        return 1

    owner = {}
    for i, r in enumerate(rooms):
        form = min(symmetric_forms(r))
        if form in owner:
            total_problems.append("room %d is room %d after a turn or mirror" % (i, owner[form]))
        else:
            owner[form] = i

    t_all = time.time()
    for i in range(lo, hi):
        r = rooms[i]
        t0 = time.time()
        problems = start_problems(i, r)
        first = None
        states = None
        if not problems:
            first, states = search(r)
            if first is None:
                problems.append("the piano can never reach the goal")
            elif first != r["min"]:
                problems.append("least moves is %d, rooms.json says %d" % (first, r["min"]))
            if states != r["states"]:
                problems.append("reachable positions %d, rooms.json says %d" % (states, r["states"]))
        status = "ok" if not problems else "PROBLEM"
        print("room %2d ch %d %dx%d side %-6s min %3d states %6d %s (%.1fs)" % (
            i, r["ch"], r["w"], r["h"], SIDE_NAME.get(r["side"], "?"), r["min"], r["states"],
            status, time.time() - t0))
        for p in problems:
            print("  PROBLEM room %d: %s" % (i, p))
            total_problems.append("room %d: %s" % (i, p))

    for p in total_problems:
        if not p.startswith("room "):
            print("PROBLEM " + p)
    checked = hi - lo
    print("summary rooms %d-%d (%d checked) problems %d; uniqueness over %d rooms %s; time %.1fs" % (
        lo, hi - 1, checked, len([p for p in total_problems if p.startswith("room ")]), len(rooms),
        "ok" if not any("after a turn" in p for p in total_problems) else "FAILED",
        time.time() - t_all))
    return 1 if total_problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
