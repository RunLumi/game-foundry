#!/usr/bin/env python3
"""Makes data/fields.json for Every Field Once (Country Road).

A board is a grid of squares cut into fields. The answer is one closed road through the middles of
squares that
  1. never forks or crosses itself,
  2. enters and leaves every field exactly once,
  3. passes through exactly as many squares of a field as the field's number says (no number: any),
  4. never leaves two squares empty that face each other across a hedge (a border between fields).

Every board kept here is solved completely by reason() below, which only ever draws a conclusion
that follows from the four rules. So every board has exactly one answer and needs no guessing, and the
game's hint (scripts/rules.gd, the same steps) can always give a true reason.

Usage: python tools/make_fields.py [--seed N] [--check]
  --check  reads data/fields.json and proves every board again, writing nothing.
"""
from __future__ import annotations

import argparse
import json
import random
import sys
from pathlib import Path

U, ON, OFF = 0, 1, 2  # an edge: unknown, road, no road
YES, NO = 1, 2  # a square: on the road, left empty (0 unknown)

# reasons, in the order the game explains them (scripts/rules.gd uses the same numbers)
R_FULL = 1  # the square already has its two stretches: no third
R_DEAD = 2  # fewer than two ways left: the square stays empty
R_CELL = 3  # the square is on the road and has exactly two ways left
R_EMPTY = 4  # the square stays empty: no road into it
R_GATES_DONE = 5  # the field has its way in and its way out
R_GATES = 6  # only two gates are left for this field
R_COUNT_DONE = 7  # the field's number is reached
R_COUNT_ALL = 8  # every square still possible is needed for the field's number
R_LAST = 9  # a field without a number needs at least one square, and one is left
R_HEDGE = 10  # an empty square faces this one across a hedge
R_LOOP = 11  # this stretch would close the road before it is finished
R_INNER_ALL = 12  # the road needs every stretch that is still possible inside this field
R_INNER_DONE = 13  # the field has all the stretches its squares can hold
R_TRY_ON = 14  # without this stretch the road could not be finished
R_TRY_OFF = 15  # with this stretch the road could not be finished


class Board:
    def __init__(self, w: int, h: int, field: list[int], number: list[int]):
        self.w, self.h = w, h
        self.field = field  # field of every square, row by row
        self.number = number  # per field, -1 for none
        self.nh = h * (w - 1)
        self.ne = self.nh + (h - 1) * w
        self.ends = []  # edge -> (square, square)
        for y in range(h):
            for x in range(w - 1):
                self.ends.append((y * w + x, y * w + x + 1))
        for y in range(h - 1):
            for x in range(w):
                self.ends.append((y * w + x, (y + 1) * w + x))
        self.of = [[] for _ in range(w * h)]  # square -> edges
        for e, (a, b) in enumerate(self.ends):
            self.of[a].append(e)
            self.of[b].append(e)
        k = len(number)
        self.squares = [[] for _ in range(k)]
        for c, f in enumerate(field):
            self.squares[f].append(c)
        self.gates = [[] for _ in range(k)]  # field -> edges that cross its hedge
        self.hedges = []  # pairs of squares that face each other across a hedge
        for e, (a, b) in enumerate(self.ends):
            if field[a] != field[b]:
                self.gates[field[a]].append(e)
                self.gates[field[b]].append(e)
                self.hedges.append((a, b))
        self.inner = [[] for _ in range(k)]  # field -> edges that stay inside it
        for e, (a, b) in enumerate(self.ends):
            if field[a] == field[b]:
                self.inner[field[a]].append(e)


class Contradiction(Exception):
    pass


def reason(b: Board, edge: list[int], used: list[int], steps: list | None = None) -> bool:
    """Draws every conclusion the rules allow. Changes edge and used in place; appends
    (reason, 'e' or 'c', index, value, subject) to steps. Returns True when every edge is decided."""

    def set_edge(e: int, v: int, why: int, subject: int) -> None:
        if edge[e] == v:
            return
        if edge[e] != U:
            raise Contradiction
        edge[e] = v
        if steps is not None:
            steps.append((why, "e", e, v, subject))

    def set_used(c: int, v: int, why: int, subject: int) -> None:
        if used[c] == v:
            return
        if used[c] != 0:
            raise Contradiction
        used[c] = v
        if steps is not None:
            steps.append((why, "c", c, v, subject))

    changed = True
    while changed:
        before = (tuple(edge), tuple(used))
        # squares
        for c in range(b.w * b.h):
            on = [e for e in b.of[c] if edge[e] == ON]
            open_ = [e for e in b.of[c] if edge[e] == U]
            if len(on) > 2:
                raise Contradiction
            if on:
                set_used(c, YES, R_CELL, c)
            if len(on) == 2:
                for e in open_:
                    set_edge(e, OFF, R_FULL, c)
                continue
            if len(on) + len(open_) < 2:
                if on:
                    raise Contradiction
                set_used(c, NO, R_DEAD, c)
            if used[c] == NO:
                if on:
                    raise Contradiction
                for e in open_:
                    set_edge(e, OFF, R_EMPTY, c)
            elif used[c] == YES and len(on) + len(open_) == 2:
                for e in open_:
                    set_edge(e, ON, R_CELL, c)
        # fields: gates
        for f in range(len(b.number)):
            on = [e for e in b.gates[f] if edge[e] == ON]
            open_ = [e for e in b.gates[f] if edge[e] == U]
            if len(on) > 2 or len(on) + len(open_) < 2:
                raise Contradiction
            if len(on) == 2:
                for e in open_:
                    set_edge(e, OFF, R_GATES_DONE, f)
            elif len(on) + len(open_) == 2:
                for e in open_:
                    set_edge(e, ON, R_GATES, f)
            # fields: numbers
            yes = [c for c in b.squares[f] if used[c] == YES]
            unk = [c for c in b.squares[f] if used[c] == 0]
            n = b.number[f]
            if n >= 0:
                if len(yes) > n or len(yes) + len(unk) < n:
                    raise Contradiction
                if len(yes) == n:
                    for c in unk:
                        set_used(c, NO, R_COUNT_DONE, f)
                elif len(yes) + len(unk) == n:
                    for c in unk:
                        set_used(c, YES, R_COUNT_ALL, f)
            else:
                if not yes and not unk:
                    raise Contradiction
                if not yes and len(unk) == 1:
                    set_used(unk[0], YES, R_LAST, f)
            # fields: n squares in one piece of road are joined by n - 1 stretches inside the field
            yes = [c for c in b.squares[f] if used[c] == YES]
            unk = [c for c in b.squares[f] if used[c] == 0]
            m = n if n >= 0 else (len(yes) if not unk else -1)
            if m >= 1:
                on = [e for e in b.inner[f] if edge[e] == ON]
                open_ = [e for e in b.inner[f] if edge[e] == U]
                if len(on) > m - 1 or len(on) + len(open_) < m - 1:
                    raise Contradiction
                if len(on) == m - 1:
                    for e in open_:
                        set_edge(e, OFF, R_INNER_DONE, f)
                elif len(on) + len(open_) == m - 1:
                    for e in open_:
                        set_edge(e, ON, R_INNER_ALL, f)
        # hedges
        for a, c in b.hedges:
            if used[a] == NO and used[c] == NO:
                raise Contradiction
            if used[a] == NO:
                set_used(c, YES, R_HEDGE, a)
            elif used[c] == NO:
                set_used(a, YES, R_HEDGE, c)
        # a stretch that would close the road too early
        _early(b, edge, used, set_edge)
        changed = before != (tuple(edge), tuple(used))
    return all(v != U for v in edge)


def _early(b: Board, edge: list[int], used: list[int], set_edge) -> None:
    n = b.w * b.h
    chain = [-1] * n  # which piece of road a square is on
    pieces = 0
    deg = [sum(1 for e in b.of[c] if edge[e] == ON) for c in range(n)]
    for start in range(n):
        if deg[start] == 0 or chain[start] >= 0:
            continue
        stack = [start]
        chain[start] = pieces
        while stack:
            c = stack.pop()
            for e in b.of[c]:
                if edge[e] == ON:
                    a, d = b.ends[e]
                    o = d if a == c else a
                    if chain[o] < 0:
                        chain[o] = pieces
                        stack.append(o)
        pieces += 1
    if pieces == 0:
        return
    for e in range(b.ne):
        if edge[e] != U:
            continue
        a, c = b.ends[e]
        if chain[a] < 0 or chain[a] != chain[c] or deg[a] != 1 or deg[c] != 1:
            continue
        # e would close piece chain[a] into a ring. Allowed only when that ring is the whole answer.
        p = chain[a]
        whole = pieces == 1
        if whole:
            for s in range(n):
                if used[s] == YES and chain[s] != p:
                    whole = False
                    break
        if whole:
            for f in range(len(b.number)):
                on_ring = sum(1 for s in b.squares[f] if chain[s] == p)
                if on_ring == 0 or (b.number[f] >= 0 and on_ring != b.number[f]):
                    whole = False
                    break
        if whole:
            # the ring must also cross every hedge twice and leave no two empty squares facing
            for f in range(len(b.number)):
                crossing = sum(1 for g in b.gates[f] if edge[g] == ON or g == e)
                if crossing != 2:
                    whole = False
                    break
        if whole:
            for s, t in b.hedges:
                if chain[s] != p and chain[t] != p:
                    whole = False
                    break
        if not whole:
            set_edge(e, OFF, R_LOOP, e)


def think(b: Board, edge: list[int], used: list[int], steps: list | None = None, most: int = 0) -> bool:
    """reason(), and where that stops, up to `most` times: suppose one stretch is road (or is not), and
    if reason() then runs into a contradiction, the opposite is true. Lowest edge first, road before no road."""
    tried = 0
    while True:
        if reason(b, edge, used, steps):
            return True
        if tried >= most:
            return False
        found = False
        for e in range(b.ne):
            if edge[e] != U:
                continue
            for v in (ON, OFF):
                e2, u2 = list(edge), list(used)
                e2[e] = v
                try:
                    reason(b, e2, u2)
                except Contradiction:
                    edge[e] = OFF if v == ON else ON
                    if steps is not None:
                        steps.append((R_TRY_OFF if v == ON else R_TRY_ON, "e", e, edge[e], e))
                    found = True
                    break
            if found:
                break
        if not found:
            return False
        tried += 1


def solve(b: Board, most: int = 0) -> list[int] | None:
    edge = [U] * b.ne
    used = [0] * (b.w * b.h)
    try:
        if think(b, edge, used, None, most):
            return edge
    except Contradiction:
        return None
    return None


def is_answer(b: Board, road: list[int]) -> bool:
    """Checks a finished road against the four rules, without the reasoner."""
    n = b.w * b.h
    deg = [0] * n
    for e, v in enumerate(road):
        if v == ON:
            a, c = b.ends[e]
            deg[a] += 1
            deg[c] += 1
    if any(d not in (0, 2) for d in deg) or sum(deg) == 0:
        return False
    start = next(c for c in range(n) if deg[c] == 2)
    seen = {start}
    stack = [start]
    while stack:
        c = stack.pop()
        for e in b.of[c]:
            if road[e] == ON:
                a, d = b.ends[e]
                o = d if a == c else a
                if o not in seen:
                    seen.add(o)
                    stack.append(o)
    if len(seen) != sum(1 for d in deg if d == 2):
        return False
    for f in range(len(b.number)):
        if sum(1 for g in b.gates[f] if road[g] == ON) != 2:
            return False
        count = sum(1 for s in b.squares[f] if deg[s] == 2)
        if count == 0 or (b.number[f] >= 0 and count != b.number[f]):
            return False
    return all(deg[s] == 2 or deg[t] == 2 for s, t in b.hedges)


# ── making ──────────────────────────────────────────────────────────────────
def random_road(w: int, h: int, rng: random.Random) -> tuple[list[int], list[int]] | None:
    """A random ring as the outline of a patch of grid faces. Returns (edges, squares in order)."""
    fw, fh = w - 1, h - 1
    blank = Board(w, h, [0] * (w * h), [-1])
    chosen = set()

    def edges_of(faces: set) -> list[int]:
        road = [0] * blank.ne
        for (i, j) in faces:
            # the four edges round face (i, j)
            for e in (j * (w - 1) + i, (j + 1) * (w - 1) + i, blank.nh + j * w + i, blank.nh + j * w + i + 1):
                road[e] ^= 1
        return road

    def ring(road: list[int]) -> list[int] | None:
        deg = [0] * (w * h)
        for e, v in enumerate(road):
            if v:
                a, c = blank.ends[e]
                deg[a] += 1
                deg[c] += 1
        if any(d not in (0, 2) for d in deg):
            return None
        start = next((c for c in range(w * h) if deg[c]), None)
        if start is None:
            return None
        order = [start]
        prev_e = -1
        c = start
        while True:
            nxt = next(e for e in blank.of[c] if road[e] and e != prev_e)
            a, d = blank.ends[nxt]
            c = d if a == c else a
            prev_e = nxt
            if c == start:
                break
            order.append(c)
        return order if len(order) == sum(1 for d in deg if d) else None

    start = (rng.randrange(fw), rng.randrange(fh))
    chosen.add(start)
    want = rng.randint(int(fw * fh * 0.4), int(fw * fh * 0.7))
    tries = 0
    while len(chosen) < want and tries < 400:
        tries += 1
        i, j = rng.choice(sorted(chosen))
        di, dj = rng.choice([(1, 0), (-1, 0), (0, 1), (0, -1)])
        f = (i + di, j + dj)
        if f in chosen or not (0 <= f[0] < fw and 0 <= f[1] < fh):
            continue
        # a 2 by 2 block of faces leaves the square in its middle empty: mostly avoid it
        block = any(all((f[0] + a + p, f[1] + c + q) in chosen or (a + p, c + q) == (0, 0) for p in (0, 1) for q in (0, 1)) for a in (-1, 0) for c in (-1, 0))
        if block and rng.random() < 0.85:
            continue
        chosen.add(f)
        if ring(edges_of(chosen)) is None:
            chosen.remove(f)
    road = edges_of(chosen)
    order = ring(road)
    if order is None:
        return None
    return road, order


def cut_fields(w: int, h: int, order: list[int], rng: random.Random, longest: int) -> list[int] | None:
    n = w * h
    field = [-1] * n
    k = 0
    i = rng.randrange(len(order))
    order = order[i:] + order[:i]
    at = 0
    while at < len(order):
        length = min(rng.choice([1, 2, 2, 3, 3, 3, 4, 4, 5, 6][: max(3, longest * 2 - 2)]), longest, len(order) - at)
        for c in order[at : at + length]:
            field[c] = k
        at += length
        k += 1
    if k < 3:
        return None
    # empty squares: each connected patch goes whole to one field beside it
    def beside(c: int) -> list[int]:
        x, y = c % w, c // w
        out = []
        if x > 0:
            out.append(c - 1)
        if x < w - 1:
            out.append(c + 1)
        if y > 0:
            out.append(c - w)
        if y < h - 1:
            out.append(c + w)
        return out

    seen = set()
    for c in range(n):
        if field[c] >= 0 or c in seen:
            continue
        patch = [c]
        seen.add(c)
        stack = [c]
        while stack:
            s = stack.pop()
            for o in beside(s):
                if field[o] < 0 and o not in seen:
                    seen.add(o)
                    patch.append(o)
                    stack.append(o)
        if len(patch) > 4:
            return None
        near = sorted({field[o] for s in patch for o in beside(s) if field[o] >= 0 and o not in seen})
        if not near:
            return None
        f = rng.choice(near)
        for s in patch:
            field[s] = f
    return field


def make(w: int, h: int, rng: random.Random, longest: int, keep: float, most: int = 0) -> dict | None:
    got = random_road(w, h, rng)
    if got is None:
        return None
    road, order = got
    share = len(order) / (w * h)
    if share < 0.55 or share > 0.9:
        return None
    field = cut_fields(w, h, order, rng, longest)
    if field is None:
        return None
    k = max(field) + 1
    on_road = set(order)
    number = [sum(1 for c in range(w * h) if field[c] == f and c in on_road) for f in range(k)]
    b = Board(w, h, field, list(number))
    answer = [ON if v else OFF for v in road]
    if not is_answer(b, answer) or solve(b, most) != answer:
        return None
    # take numbers away while the board still falls to reason alone
    fields = list(range(k))
    rng.shuffle(fields)
    least = int(round(k * keep))
    shown = k
    for f in fields:
        if shown <= least:
            break
        was = b.number[f]
        b.number[f] = -1
        if solve(b, most) == answer:
            shown -= 1
        else:
            b.number[f] = was
    steps: list = []
    edge = [U] * b.ne
    used = [0] * (w * h)
    think(b, edge, used, steps, most)
    return {
        "w": w,
        "h": h,
        "f": "".join(chr(97 + f) if f < 26 else chr(65 + f - 26) for f in field),
        "n": b.number,
        "road": "".join("1" if v == ON else "0" for v in answer),
        "_loops": sum(1 for s in steps if s[0] == R_LOOP),
        "t": sum(1 for s in steps if s[0] in (R_TRY_ON, R_TRY_OFF)),
        "_shown": shown / k,
    }


def read_board(d: dict) -> Board:
    field = [ord(ch) - 97 if ch.islower() else ord(ch) - 65 + 26 for ch in d["f"]]
    return Board(int(d["w"]), int(d["h"]), field, [int(v) for v in d["n"]])


# six parishes of thirty: size, longest stretch in one field, share of fields that keep a number
PARISHES = [
    ("Low Meadow", 4, 4, 3, 1.0, 0),
    ("Orchard End", 5, 5, 4, 0.8, 0),
    ("Mill Bottom", 5, 6, 4, 0.7, 1),
    ("Long Furlong", 6, 6, 5, 0.7, 2),
    ("High Common", 6, 7, 5, 0.6, 4),
    ("Far Acres", 7, 8, 6, 0.5, 6),
]


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--seed", type=int, default=6901)
    ap.add_argument("--check", action="store_true")
    args = ap.parse_args()
    path = Path(__file__).resolve().parent.parent / "data" / "fields.json"
    if args.check:
        data = json.loads(path.read_text(encoding="utf-8"))
        seen = set()
        for i, d in enumerate(data["boards"]):
            b = read_board(d)
            answer = [ON if ch == "1" else OFF for ch in d["road"]]
            assert is_answer(b, answer), f"board {i}: the stored road breaks a rule"
            assert solve(b, int(d["t"])) == answer, f"board {i}: reason does not reach the stored road"
            key = (d["w"], d["h"], d["f"], tuple(d["n"]))
            assert key not in seen, f"board {i}: twice"
            seen.add(key)
        print(f"{len(data['boards'])} boards: every road keeps the rules and is the only one (reached by reasoning, no guess kept)")
        return 0
    rng = random.Random(args.seed)
    boards = []
    seen = set()
    for name, w, h, longest, keep, most in PARISHES:
        made = []
        tries = 0
        while len(made) < 30 and tries < 200000:
            tries += 1
            d = make(w, h, rng, longest, keep, most)
            if d is None or (d["f"], d["road"]) in seen:
                continue
            if sum(1 for v in d["n"] if v >= 0) == 0:
                continue
            seen.add((d["f"], d["road"]))
            made.append(d)
        if len(made) < 30:
            print(f"{name}: only {len(made)} boards after {tries} tries", file=sys.stderr)
            return 1
        # gentler boards first: more numbers shown, fewer early-ring conclusions
        made.sort(key=lambda d: (d["t"], round(1.0 - d["_shown"], 1), d["_loops"]))
        print(f"{name}: 30 boards in {tries} tries", file=sys.stderr)
        for d in made:
            boards.append({k: v for k, v in d.items() if not k.startswith("_")})
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps({"parishes": [p[0] for p in PARISHES], "boards": boards}, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"wrote {len(boards)} boards to {path}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
