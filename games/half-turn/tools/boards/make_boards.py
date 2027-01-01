"""Make the Half Turn boards (Galaxies / Tentai Show) and write data/boards.json.

Run from the game folder:
    python tools/boards/make_boards.py           # generate (fixed seed, same file every run)
    python tools/boards/make_boards.py --check   # reload the file and verify every rule again

Coordinates: a pin sits at half-square position (px, py); the centre of square
(x, y) is (2x+1, 2y+1). The twin of square (x, y) about a pin is (px-1-x, py-1-y).

How puzzles are made: a random partition of the board into half-turn-symmetric,
connected regions ("papers") is grown, one pin per region, centre pins preferred.
Only the pins are kept. The exhaustive solver then counts solutions up to 2; a
puzzle is kept only with exactly 1. Thin boards are dropped: at least half of the
squares must be free (not under a pin) at the start, at most 35 % of the papers
may be only their pin squares, at most 25 % single squares, pins from area/6 to
area/4.5, a paper of 6+ squares from 6x6 on, and a minimum number of taps
(free squares / 2). A board equal to an earlier one after turning or mirroring
is dropped too.

How puzzles are ordered: the first key is the number of squares still empty when
the game's own simple rule stalls (an empty square that exactly one pin can take
is laid with its twin; no connectivity reasoning). Ties go to the stronger
measures: squares undecided after propagation with connectivity, search nodes,
squares undecided before any deduction, number of pins. Each part of 30 takes 10
boards that the simple rule solves alone and 20 that it does not, spread evenly
over the range found, sorted easiest first.
"""
import json
import os
import random
import sys
import time

SIZES = [(5, 5), (6, 6), (6, 7), (7, 7), (7, 8), (7, 9)]
PER_PART = 30
EASY_PER_PART = 10      # boards per part that propagation solves alone
SEED = 20270101
NODE_CAP = 400          # boards needing more search nodes than this are dropped
POOL_EASY, POOL_HARD, MAX_TRIES = 40, 80, 600000
MIN_TAPS = {(5, 5): 5, (6, 6): 8, (6, 7): 9, (7, 7): 11, (7, 8): 13, (7, 9): 14}
PIN_WEIGHTS = (3, 2, 1)                     # centre, edge, corner
TARGETS = (5, 6, 7, 8, 9, 10, 12, 14)       # paper sizes the grower aims for
OUT = os.path.join("data", "boards.json")


def core(w, px, py):
    """Squares touching a pin: 1 (centre), 2 (edge) or 4 (corner)."""
    xs = [px // 2] if px % 2 else [px // 2 - 1, px // 2]
    ys = [py // 2] if py % 2 else [py // 2 - 1, py // 2]
    return [y * w + x for y in ys for x in xs]


def twin_of(w, h, px, py, c):
    tx, ty = px - 1 - c % w, py - 1 - c // w
    return ty * w + tx if 0 <= tx < w and 0 <= ty < h else -1


def bounds(w, h):
    """Allowed number of pins: about area/6 to area/4.5."""
    return w * h // 6, -(-w * h * 2 // 9)


def canon(w, h, pins):
    """Smallest pin set over the board's 4 (or 8, if square) symmetries."""
    forms = []
    for swap in ((False, True) if w == h else (False,)):
        for fx in (False, True):
            for fy in (False, True):
                f = [(2 * w - x if fx else x, 2 * h - y if fy else y) for x, y in pins]
                forms.append(tuple(sorted((y, x) if swap else (x, y) for x, y in f)))
    return min(forms)


class Solver:
    """Exhaustive solver. P[i] is a bitmask of the squares pin i may still own.

    Every mask stays half-turn symmetric about its pin and connected to the pin's
    own squares, so when each square has one candidate left the regions are valid.
    """

    def __init__(self, w, h, pins):
        n = w * h
        self.w, self.n, self.full = w, n, (1 << n) - 1
        self.notl = sum(1 << c for c in range(n) if c % w)
        self.notr = sum(1 << c for c in range(n) if c % w != w - 1)
        self.twin = [[twin_of(w, h, px, py, c) for c in range(n)] for px, py in pins]
        self.core = [sum(1 << c for c in core(w, px, py)) for px, py in pins]

    def start(self):
        """Static candidates: twin on the board, neither square touches another pin."""
        every = 0
        for m in self.core:
            every |= m
        P = []
        for t, own in zip(self.twin, self.core):
            other, m = every & ~own, 0
            for c in range(self.n):
                if t[c] >= 0 and not (other >> c | other >> t[c]) & 1:
                    m |= 1 << c
            P.append(m)
        return P

    def propagate(self, P, done, conn=True):
        """Deduce until nothing changes. Returns the mask of squares with 2+
        candidates, or -1 if some square has none. done[i] = squares handled.
        conn=False is the game's simple rule: no connectivity reasoning."""
        w, twin = self.w, self.twin
        while True:
            changed = False
            for i, m in enumerate(P if conn else ()):   # keep squares connected to the pin
                f = self.core[i]
                if f & ~m:
                    return -1
                while True:
                    g = (f | (f << 1 & self.notl) | (f >> 1 & self.notr) | f << w | f >> w) & m
                    if g == f:
                        break
                    f = g
                if f != m:
                    P[i], changed = f, True
            ones = twos = 0
            for m in P:
                twos |= ones & m
                ones |= m
            if ones != self.full:
                return -1
            for i in range(len(P)):         # single candidate: the twin is owned too
                new = P[i] & ~twos & ~done[i]
                while new:
                    b = new & -new
                    t = twin[i][b.bit_length() - 1]
                    tb = 1 << t
                    new &= ~(b | tb)
                    done[i] |= b | tb
                    for j, q in enumerate(P):
                        if j != i and q & tb:
                            P[j] = q & ~(tb | 1 << twin[j][t])
                            changed = True
            if not changed:
                return twos

    def solve(self, cap=NODE_CAP):
        """Returns (solutions found up to 2, first solution, undecided after
        propagation, search nodes, undecided before propagation, squares
        left empty by the simple rule)."""
        P = self.start()
        simple = self.propagate(P, [0] * len(P), conn=False).bit_count()
        P = self.start()
        ones = twos = 0
        for m in P:
            twos |= ones & m
            ones |= m
        before = twos.bit_count()
        done = [0] * len(P)
        left = self.propagate(P, done)
        self.cap, self.nodes, self.sols = cap, 0, []
        self._search(P, done, left)
        return len(self.sols), (self.sols[0] if self.sols else None), \
            (left.bit_count() if left >= 0 else -1), self.nodes, before, simple

    def _search(self, P, done, left):
        self.nodes += 1
        if left < 0 or self.nodes > self.cap:
            return
        if left == 0:
            self.sols.append(P)
            return
        best, best_k, t = 0, 99, left       # most constrained square first
        while t and best_k > 2:
            b = t & -t
            t ^= b
            k = sum(1 for m in P if m & b)
            if k < best_k:
                best, best_k = b, k
        c = best.bit_length() - 1
        for i, m in enumerate(P):
            if m & best:
                Q = [q if j == i or not q & best else q & ~(best | 1 << self.twin[j][c])
                     for j, q in enumerate(P)]
                d = done[:]
                self._search(Q, d, self.propagate(Q, d))
                if len(self.sols) >= 2 or self.nodes > self.cap:
                    return

    def rows(self, P, h):
        own = [0] * self.n
        for i, m in enumerate(P):
            for c in range(self.n):
                if m >> c & 1:
                    own[c] = i
        return ["".join(chr(97 + own[y * self.w + x]) for x in range(self.w)) for y in range(h)]


def shape(w, h, pins, sizes):
    """(free squares, papers that are only their pin squares, single squares)."""
    cores = [len(core(w, px, py)) for px, py in pins]
    return (w * h - sum(cores), sum(c == s for c, s in zip(cores, sizes)), sizes.count(1))


def interesting(w, h, pins, sizes):
    lo, hi = bounds(w, h)
    free, pin_only, singles = shape(w, h, pins, sizes)
    return (lo <= len(pins) <= hi and 2 * free >= w * h and free // 2 >= MIN_TAPS[w, h]
            and 100 * pin_only <= 35 * len(pins) and 4 * singles <= len(pins)
            and (w * h < 36 or max(sizes) >= 6))


def random_pins(w, h, rng):
    """Grow a random valid partition; return its pins sorted by (py, px), or None if boring."""
    n = w * h
    owner, pins, sizes = [-1] * n, [], []
    order = list(range(n))
    rng.shuffle(order)
    for c in order:
        if owner[c] >= 0:
            continue
        x, y = c % w, c // w
        opts = [(2 * x + dx, 2 * y + dy) for dx in (0, 1, 2) for dy in (0, 1, 2)
                if 1 <= 2 * x + dx <= 2 * w - 1 and 1 <= 2 * y + dy <= 2 * h - 1
                and all(owner[d] < 0 for d in core(w, 2 * x + dx, 2 * y + dy))]
        px, py = rng.choices(opts, [PIN_WEIGHTS[(p % 2 == 0) + (q % 2 == 0)] for p, q in opts])[0]
        i, cells = len(pins), core(w, px, py)
        pins.append((px, py))
        for d in cells:
            owner[d] = i
        target = rng.choice(TARGETS)
        while len(cells) < target:          # add a free square and its free twin
            front = []
            for d in cells:
                for e in (d - w, d + w, d - 1 if d % w else -1, d + 1 if d % w != w - 1 else -1):
                    if 0 <= e < n and owner[e] < 0:
                        t = twin_of(w, h, px, py, e)
                        if t >= 0 and owner[t] < 0:
                            front.append((e, t))
            if not front:
                break
            e, t = rng.choice(front)
            owner[e] = owner[t] = i
            cells += [e, t]
        sizes.append(len(cells))
    return sorted(pins, key=lambda p: (p[1], p[0])) if interesting(w, h, pins, sizes) else None


def spread(items, k):
    """k items evenly spaced over a sorted list."""
    if k <= 0 or len(items) <= k:
        return items[:max(k, 0)]
    return [items[round(i * (len(items) - 1) / (k - 1))] for i in range(k)] if k > 1 else items[:1]


def build_part(w, h, rng):
    """Collect unique boards for one size and pick 30, easiest first."""
    seen, easy, hard, tries = set(), [], [], 0
    while (len(easy) < POOL_EASY or len(hard) < POOL_HARD) and tries < MAX_TRIES:
        tries += 1
        pins = random_pins(w, h, rng)
        if pins is None or canon(w, h, pins) in seen:
            continue
        s = Solver(w, h, pins)
        count, sol, left, nodes, before, simple = s.solve()
        if count != 1 or nodes > NODE_CAP:
            continue
        pool = hard if simple else easy
        if len(pool) < (POOL_HARD if simple else POOL_EASY):
            seen.add(canon(w, h, pins))
            pool.append((simple, left, nodes, before, len(pins), pins, s.rows(sol, h)))
    easy.sort()
    hard.sort()
    n_easy = max(min(EASY_PER_PART, len(easy)), PER_PART - len(hard))
    chosen = easy[:3] + spread(easy[3:], n_easy - 3) + spread(hard, PER_PART - n_easy)
    print(f"  {w}x{h}: tries {tries}, pool easy {len(easy)} hard {len(hard)}, chosen {len(chosen)}")
    return [{"w": w, "h": h, "pins": [list(p) for p in c[5]], "answer": c[6]} for c in sorted(chosen)]


def generate():
    t0 = time.time()
    rng = random.Random(SEED)
    boards = []
    for w, h in SIZES:
        boards += build_part(w, h, rng)
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("[\n" + ",\n".join(json.dumps(b, separators=(",", ":")) for b in boards) + "\n]\n")
    print(f"wrote {len(boards)} boards to {OUT} in {time.time() - t0:.1f} s")


def answer_errors(b):
    """Check one answer against every rule with plain loops (no solver code)."""
    w, h, pins, rows = b["w"], b["h"], [tuple(p) for p in b["pins"]], b["answer"]
    err = []
    if len(rows) != h or any(len(r) != w for r in rows):
        return ["answer shape"]
    if pins != sorted(set(pins), key=lambda p: (p[1], p[0])) or not 1 <= len(pins) <= 26:
        err.append("pins not sorted, repeated or too many")
    if any(not (1 <= px <= 2 * w - 1 and 1 <= py <= 2 * h - 1) for px, py in pins):
        return err + ["pin off the board"]
    own = [ord(ch) - 97 for r in rows for ch in r]
    if any(not 0 <= o < len(pins) for o in own):
        return err + ["letter without a pin"]
    for i, (px, py) in enumerate(pins):
        cells = {c for c in range(w * h) if own[c] == i}
        if not set(core(w, px, py)) <= cells:
            err.append(f"pin {i} not inside its region")
            continue
        if any(twin_of(w, h, px, py, c) not in cells for c in cells):
            err.append(f"region {i} not symmetric")
        stack, seen = [min(cells)], {min(cells)}
        while stack:
            c = stack.pop()
            for e in (c - w, c + w, c - 1 if c % w else -1, c + 1 if c % w != w - 1 else -1):
                if e in cells and e not in seen:
                    seen.add(e)
                    stack.append(e)
        if seen != cells:
            err.append(f"region {i} not connected")
    return err


def first_board_errors(b):
    """Board 1: 3+ pins need more squares, and each of those has an empty square
    next to its pin squares that it can take at the start."""
    w, h, pins = b["w"], b["h"], [tuple(p) for p in b["pins"]]
    under = {c: i for i, (px, py) in enumerate(pins) for c in core(w, px, py)}
    need = 0
    for i, (px, py) in enumerate(pins):
        mine = core(w, px, py)
        if sum(r.count(chr(97 + i)) for r in b["answer"]) == len(mine):
            continue
        need += 1
        near = {e for c in mine for e in (c - w, c + w, c - 1 if c % w else -1,
                                          c + 1 if c % w != w - 1 else -1) if 0 <= e < w * h}
        if not any(e not in under and twin_of(w, h, px, py, e) >= 0
                   and twin_of(w, h, px, py, e) not in under for e in near):
            return [f"#1: pin {i} has no square to take next to it"]
    return [] if need >= 3 else [f"#1: only {need} pins need more squares"]


def median(v):
    v = sorted(v)
    return (v[(len(v) - 1) // 2] + v[len(v) // 2]) / 2


def check():
    t0 = time.time()
    with open(OUT, encoding="utf-8") as f:
        text = f.read()
    boards = json.loads(text)
    bad = []
    if len(boards) != PER_PART * len(SIZES) or len(text.splitlines()) != len(boards) + 2:
        bad.append(f"count or line layout: {len(boards)} boards, {len(text.splitlines())} lines")
    seen, kinds, papers, bare = set(), [0, 0, 0], 0, 0
    for k, (w, h) in enumerate(SIZES):
        part, keys, stats = boards[k * PER_PART:(k + 1) * PER_PART], [], []
        for n, b in enumerate(part):
            name = f"#{k * PER_PART + n + 1} ({w}x{h})"
            if (b["w"], b["h"]) != (w, h):
                bad.append(f"{name}: wrong size")
                continue
            bad += [f"{name}: {e}" for e in answer_errors(b)]
            pins = [tuple(p) for p in b["pins"]]
            s = Solver(w, h, pins)
            count, sol, left, nodes, before, simple = s.solve(cap=10 ** 7)
            if count != 1 or s.rows(sol, h) != b["answer"]:
                bad.append(f"{name}: {count} solutions or answer differs")
            key = (w, h, canon(w, h, pins))
            if key in seen:
                bad.append(f"{name}: repeats an earlier board")
            seen.add(key)
            sizes = [sum(r.count(chr(97 + i)) for r in b["answer"]) for i in range(len(pins))]
            free, pin_only, singles = shape(w, h, pins, sizes)
            if not interesting(w, h, pins, sizes):
                bad.append(f"{name}: thin (pins {len(pins)}, free {free}, pin-only {pin_only}, "
                           f"region sizes {sorted(sizes)})")
            if n < EASY_PER_PART and simple:
                bad.append(f"{name}: in the first ten but the simple rule leaves {simple} empty")
            for px, py in pins:
                kinds[(px % 2 == 0) + (py % 2 == 0)] += 1
            papers += len(pins)
            bare += pin_only
            keys.append((simple, left, nodes, before, len(pins)))
            stats.append((len(pins), 100 * free / (w * h), free // 2, 100 * pin_only / len(pins),
                          simple, left, nodes, max(sizes)))
        if keys != sorted(keys):
            bad.append(f"part {w}x{h}: not ordered easiest first")
        c = list(zip(*stats))
        print(f"{w}x{h}: {len(part)} boards | pins {min(c[0])}-{max(c[0])} | free share min "
              f"{min(c[1]):.0f} % median {median(c[1]):.0f} % | taps {min(c[2])}/{median(c[2]):g}/"
              f"{max(c[2])} (min/median/max) | pin-only papers max {max(c[3]):.0f} % | simple rule "
              f"solves {c[4].count(0)}, leaves up to {max(c[4])} | undecided after propagation "
              f"{min(c[5])}-{max(c[5])} | nodes {min(c[6])}-{max(c[6])} | largest paper "
              f"{min(c[7])}-{max(c[7])}")
    bad += first_board_errors(boards[0])
    if 0 in kinds:
        bad.append("a kind of pin position is missing from the set")
    print(f"pins: {kinds[0]} centre, {kinds[1]} edge, {kinds[2]} corner | papers {papers}, only pin "
          f"squares {bare} ({100 * bare / papers:.0f} %) | check took {time.time() - t0:.1f} s")
    print("\n".join(bad) if bad else f"OK: {len(boards)} boards, all rules and limits hold, each has "
          "one solution, no repeats under turning or mirroring")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(check() if "--check" in sys.argv[1:] else generate())
