"""One Path 1.1: every new board, checked and written to games/one-path/scripts/level_books.gd.

A board is a drawing of dots and lines that one finger can trace, each line once. Lines never
cross outside a dot, dots keep a finger's distance, and no two boards are the same drawing, also
not turned or mirrored. How hard a board is was measured, not guessed: the share of 400 blind
walks (any free line, from a good start) that finish it.

A run is limited by time, so it draws other boards each time. The shipped file is not to be written
again: saves name boards by number.

  python3 tools/levelgen/one_path_books.py --signs      # check the drawings only
  python3 tools/levelgen/one_path_books.py --write      # everything (about a minute, 4 processes)
"""
import argparse, math, pickle, random, re, subprocess, sys, tempfile
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
from one_path_signs import SIGNS

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "games/one-path/scripts/level_books.gd"
BOARD = 295.0      # points a drawing gets on the narrowest phone (375 wide)
DOT_GAP = 43.0     # between two dots there
LINE_GAP = 17.0    # between a dot and a line that is not its own
PLAIN, ONE_WAY, TWICE = 0, 1, 2


# ── drawings ────────────────────────────────────────────────────────────────
def bend(a, b, k, steps=12):
    """The points of a line; k bends it to the left of its direction (a quadratic curve)."""
    if not k:
        return [a, b]
    dx, dy = b[0] - a[0], b[1] - a[1]
    c = ((a[0] + b[0]) / 2 + dy * 2 * k, (a[1] + b[1]) / 2 - dx * 2 * k)
    return [tuple((1 - t) ** 2 * a[i] + 2 * t * (1 - t) * c[i] + t * t * b[i] for i in (0, 1))
            for t in (s / steps for s in range(steps + 1))]


class Draft:
    def __init__(self):
        self.points, self.edges = [], {}

    def dot(self, p):
        for i, q in enumerate(self.points):
            if math.dist(p, q) < 0.02:
                return i
        self.points.append(p)
        return len(self.points) - 1

    def line(self, p, q, k=0.0, kind=PLAIN):
        a, b = self.dot(p), self.dot(q)
        if a == b or (a, b) in self.edges or (b, a) in self.edges:
            raise ValueError("line drawn twice %s %s" % (p, q))
        self.edges[(a, b)] = (kind, k)

    def fitted(self):
        """The same drawing scaled to fill 0..1 with its middle in the middle."""
        cloud = [p for (a, b), (_, k) in self.edges.items() for p in bend(self.points[a], self.points[b], k)]
        x0, x1 = min(p[0] for p in cloud), max(p[0] for p in cloud)
        y0, y1 = min(p[1] for p in cloud), max(p[1] for p in cloud)
        s = 1.0 / max(x1 - x0, y1 - y0)
        self.points = [(0.5 + (p[0] - (x0 + x1) / 2) * s, 0.5 + (p[1] - (y0 + y1) / 2) * s) for p in self.points]
        return self


def drawn(strokes):
    d = Draft()
    for s in strokes:
        if s[0] in "RS":
            kind, at, r1, r2 = s.split()
            n = int(kind[1:]); cx, cy = map(float, at.split(",")); r1, r2 = float(r1), float(r2)
            at = lambda r, k: (cx + r * math.sin(k * math.tau / n), cy - r * math.cos(k * math.tau / n))
            for i in range(n):
                if kind[0] == "R":  # a ring with a ray on every side
                    d.line(at(r1, i), at(r1, i + 1)); d.line(at(r1, i), at(r1 + r2, i + .5)); d.line(at(r1 + r2, i + .5), at(r1, i + 1))
                else:               # a star with the ring inside
                    d.line(at(r1, i), at(r2, i + .5)); d.line(at(r2, i + .5), at(r1, i + 1)); d.line(at(r2, i + .5), at(r2, i + 1.5))
            continue
        last, k = None, 0.0
        for word in s.split():
            if word[0] == "~":
                k = float(word[1:]); continue
            p = tuple(map(float, word.split(",")))
            if last is not None:
                d.line(last, p, k)
            last, k = p, 0.0
    return d.fitted()


# ── checks ──────────────────────────────────────────────────────────────────
def crossing(p, q, r, s):
    o = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    return o(p, q, r) * o(p, q, s) < -1e-12 and o(r, s, p) * o(r, s, q) < -1e-12


def to_line(p, a, b):
    vx, vy = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((p[0] - a[0]) * vx + (p[1] - a[1]) * vy) / (vx * vx + vy * vy or 1)))
    return math.dist(p, (a[0] + t * vx, a[1] + t * vy))


def faults(d, odd_ok=True):
    out = []
    P = d.points
    for i in range(len(P)):
        for j in range(i):
            if math.dist(P[i], P[j]) * BOARD < DOT_GAP:
                out.append("dots %s %s are %.0f apart" % (P[i], P[j], math.dist(P[i], P[j]) * BOARD))
    runs = {e: bend(P[e[0]], P[e[1]], k) for e, (_, k) in d.edges.items()}
    keys = list(runs)
    for x, e in enumerate(keys):
        for i, p in enumerate(P):
            if i not in e and min(to_line(p, *s) for s in zip(runs[e], runs[e][1:])) * BOARD < LINE_GAP:
                out.append("dot %d lies on line %s" % (i, e))
        for f in keys[:x]:
            if any(crossing(*s, *t) for s in zip(runs[e], runs[e][1:]) for t in zip(runs[f], runs[f][1:])):
                out.append("lines %s %s cross" % (e, f))
            shared = set(e) & set(f)
            if shared:  # two lines that leave a dot side by side cannot be told apart
                v = shared.pop()
                u = [r if ed[0] == v else r[::-1] for r, ed in ((runs[e], e), (runs[f], f))]
                ang = [math.atan2(r[1][1] - r[0][1], r[1][0] - r[0][0]) for r in u]
                if abs((ang[0] - ang[1] + math.pi) % math.tau - math.pi) < math.radians(13):
                    out.append("lines %s %s leave dot %d side by side" % (e, f, v))
    odd = [i for i, n in degrees(d).items() if n % 2]
    if odd_ok and len(odd) > 2:
        out.append("odd dots: %s" % [tuple(round(v, 2) for v in P[i]) for i in odd])
    return out


def degrees(d):
    deg = defaultdict(int)
    for (a, b), (kind, _) in d.edges.items():
        n = 2 if kind == TWICE else 1
        deg[a] += n; deg[b] += n
    return deg


class Walk:
    """Remaining passes per line; the same rules as scripts/rules.gd."""
    def __init__(self, d):
        self.edges = [(a, b, kind) for (a, b), (kind, _) in d.edges.items()]
        self.n = len(d.points)
        self.near = defaultdict(list)
        for i, (a, b, kind) in enumerate(self.edges):
            self.near[a].append((i, b))
            if kind != ONE_WAY:
                self.near[b].append((i, a))
        self.full = [2 if k == TWICE else 1 for _, _, k in self.edges]

    def can_finish(self, left, at):
        """Exact, for lines with and without direction: joined, right parity, and in = out can be
        balanced by choosing the direction of the free lines."""
        rest = [i for i, n in enumerate(left) if n]
        if not rest:
            return True
        near, deg, over = defaultdict(list), defaultdict(int), defaultdict(int)
        free = defaultdict(lambda: defaultdict(int))
        for i in rest:
            a, b, kind = self.edges[i]
            for _ in range(left[i]):
                near[a].append(b); near[b].append(a); deg[a] += 1; deg[b] += 1
                over[a] += 1; over[b] -= 1
                if kind != ONE_WAY:
                    free[a][b] += 1  # drawn a>b for now, may be turned
        if at not in deg:
            return False
        seen, todo = {at}, [at]
        while todo:
            for w in near[todo.pop()]:
                if w not in seen:
                    seen.add(w); todo.append(w)
        if len(seen) != len(deg):
            return False
        odd = [v for v in deg if deg[v] % 2]
        if len(odd) > 2 or (odd and at not in odd):
            return False
        want = defaultdict(int)
        if odd:
            want[at] = 1
            want[odd[0] if odd[1] == at else odd[1]] = -1
        need = {v: over[v] - want[v] for v in deg}
        while True:  # turning a path of free lines moves two units from its start to its end
            src = next((v for v in deg if need[v] > 0), None)
            if src is None:
                return True
            back, todo = {src: None}, [src]
            end = None
            while todo and end is None:
                v = todo.pop(0)
                for w, n in free[v].items():
                    if n and w not in back:
                        back[w] = v
                        if need[w] < 0:
                            end = w; break
                        todo.append(w)
            if end is None:
                return False
            w = end
            while back[w] is not None:
                v = back[w]; free[v][w] -= 1; free[w][v] += 1; w = v
            need[src] -= 2; need[end] += 2

    def starts(self):
        return [v for v in range(self.n) if self.can_finish(self.full, v)]

    def solve(self, rng):
        at = rng.choice(self.starts())
        left, path = self.full[:], [at]
        while any(left):
            ways = self.near[at][:]
            rng.shuffle(ways)
            for i, w in ways:
                if left[i]:
                    left[i] -= 1
                    if self.can_finish(left, w):
                        path.append(w); at = w
                        break
                    left[i] += 1
            else:
                raise AssertionError("no way on")
        return path

    def blind(self, rng, tries=400):
        """Share of walks that finish when every free line is as good as another."""
        good, starts = 0, self.starts()
        for _ in range(tries):
            at, left = rng.choice(starts), self.full[:]
            while True:
                ways = [(i, w) for i, w in self.near[at] if left[i]]
                if not ways:
                    break
                i, at = rng.choice(ways)
                left[i] -= 1
            good += not any(left)
        return good / tries


def shape_key(d):
    """One key for a figure in all eight turned and mirrored positions. Arrows and double lines do
    not count: the same star with other arrows is the same star to a player."""
    best = None
    for m in range(8):
        def put(p):
            x, y = p[0] - .5, p[1] - .5
            if m & 1: x = -x
            if m & 2: y = -y
            if m & 4: x, y = y, x
            return round(x * 40), round(y * 40)
        key = []
        for (a, b), (kind, k) in d.edges.items():
            run = bend(d.points[a], d.points[b], k, 2)
            pa, pb, mid = put(run[0]), put(run[-1]), put(run[1] if k else ((run[0][0] + run[1][0]) / 2, (run[0][1] + run[1][1]) / 2))
            key.append((min(pa, pb), max(pa, pb), mid))
        key = tuple(sorted(key))
        best = key if best is None or key < best else best
    return best


# ── patterns ────────────────────────────────────────────────────────────────
def lattice(rng):
    """[dots, possible lines, the ways to turn or mirror it] for one kind of ground."""
    kind = rng.choice(["square", "square", "tall", "rings", "rings", "tri"])
    lines = []
    if kind in ("square", "tall"):
        w, h = rng.choice([(4, 4), (5, 5), (5, 5)]) if kind == "square" else rng.choice([(4, 5), (5, 4), (3, 5)])
        dots = [(x, y) for y in range(h) for x in range(w)]
        for x, y in dots:
            for dx, dy in [(1, 0), (0, 1), (1, 1), (1, -1), (2, 1), (1, 2), (2, -1), (1, -2)]:
                if (x + dx, y + dy) in dots:
                    lines.append(((x, y), (x + dx, y + dy), 0.0))
                    if abs(dx) + abs(dy) == 1:
                        for k in (.3, -.3):
                            lines.append(((x, y), (x + dx, y + dy), k))
        mx, my = lambda p: (w - 1 - p[0], p[1]), lambda p: (p[0], h - 1 - p[1])
        turns = [[(mx, -1)], [(my, -1)], [(lambda p: mx(my(p)), 1)], [(mx, -1), (my, -1), (lambda p: mx(my(p)), 1)]]
        if w == h:
            r = lambda p: (h - 1 - p[1], p[0])
            turns.append([(r, 1), (lambda p: r(r(p)), 1), (lambda p: r(r(r(p))), 1)])
    else:
        n = {"rings": rng.choice([5, 6, 6, 8]), "tri": 3}[kind]
        rings = rng.choice([[1, 2], [1.15, 2.2], [1, 2]]) if kind == "rings" else [1.1, 2.3]
        m = n if kind == "rings" else 6
        shift = rng.choice([0, .5])
        at = lambda r, k: (round(rings[r] * math.sin((k + shift * r) % m * math.tau / m), 6), round(-rings[r] * math.cos((k + shift * r) % m * math.tau / m), 6))
        dots = [at(r, k) for r in (0, 1) for k in range(m)] + ([(0.0, 0.0)] if rng.random() < .7 else [])
        near = [math.dist(p, q) for p in dots for q in dots if p != q]
        for i, p in enumerate(dots):
            for q in dots[:i]:
                if math.dist(p, q) < 1.75:
                    lines.append((p, q, 0.0))
                    if abs(math.hypot(*p) - math.hypot(*q)) < .01 and math.hypot(*p) > 1.9:
                        side = p[0] * q[1] - p[1] * q[0]
                        lines.append((p, q, .2 if side > 0 else -.2))
        def turn(j):
            c, s = math.cos(j * math.tau / n), math.sin(j * math.tau / n)
            return lambda p: min(dots, key=lambda q: math.dist(q, (p[0] * c - p[1] * s, p[0] * s + p[1] * c)))
        mirror = lambda p: min(dots, key=lambda q: math.dist(q, (-p[0], p[1])))
        turns = [[(turn(j), 1) for j in range(1, n)], [(mirror, -1)]]
    return dots, lines, rng.choice(turns)


class Ground:
    """A lattice with its groups of lines, and which groups cross each other (remembered)."""
    def __init__(self, dots, lines, turns):
        name = lambda p, q, k: (p, q, k) if p < q else (q, p, -k)
        seen, self.groups, self.apart = set(), [], {}
        for p, q, k in lines:
            group = {name(p, q, k)} | {name(f(p), f(q), k * s) for f, s in turns}
            first = min(group)
            if first in seen or len({g[:2] for g in group}) != len(group):
                continue
            seen.add(first)
            group = sorted(group)
            if not self._cross(group, group):
                self.groups.append(group)

    @staticmethod
    def _cross(one, two):
        for g in one:
            for h in two:
                if g is h:
                    continue
                if g[:2] == h[:2]:
                    return True
                r, o = bend(g[0], g[1], g[2], 6), bend(h[0], h[1], h[2], 6)
                if any(crossing(*s, *u) for s in zip(r, r[1:]) for u in zip(o, o[1:])):
                    return True
        return False

    def clear(self, i, others):
        for j in others:
            key = (i, j) if i < j else (j, i)
            if key not in self.apart:
                self.apart[key] = not self._cross(self.groups[i], self.groups[j])
            if not self.apart[key]:
                return False
        return True


GROUNDS = {}


def pattern(rng, sizes, twists):
    """Fills a ground at random, then swaps groups of lines until at most two dots are odd."""
    seed = rng.randrange(160)
    if seed not in GROUNDS:
        GROUNDS[seed] = Ground(*lattice(random.Random(seed)))
    ground = GROUNDS[seed]
    order, chosen, count = list(range(len(ground.groups))), set(), 0
    rng.shuffle(order)
    goal = rng.randint(*sizes)
    for i in order:
        if count >= goal:
            break
        if ground.clear(i, chosen):
            chosen.add(i); count += len(ground.groups[i])
    def odd_dots(some):
        deg = defaultdict(int)
        for i in some:
            for p, q, _ in ground.groups[i]:
                deg[p] += 1; deg[q] += 1
        return sum(n % 2 for n in deg.values())
    odd = odd_dots(chosen)
    for _ in range(80):
        if odd <= 2:
            break
        i = rng.randrange(len(ground.groups))
        after = chosen ^ {i}
        if i not in chosen and not ground.clear(i, chosen):
            continue
        now = odd_dots(after)
        if now < odd or (now == odd and rng.random() < .3):
            chosen, odd = after, now
    if odd > 2:
        return None
    d = Draft()
    for i in sorted(chosen):
        for p, q, k in ground.groups[i]:
            d.line(p, q, k)
    if not sizes[0] <= len(d.edges) <= sizes[1]:
        return None
    if twists:
        edges = list(d.edges)
        for e in rng.sample(edges, min(len(edges), rng.choice([0, 1, 2, 2]))):
            d.edges[e] = (TWICE, d.edges[e][1])
    odd = [v for v, n in degrees(d).items() if n % 2]
    if len(odd) > 2 or min(degrees(d).values(), default=0) < 1:
        return None
    if sum(n > 2 for n in degrees(d).values()) < 3:
        return None  # a ring with nothing to decide
    walk = Walk(d)
    if not walk.can_finish(walk.full, odd[0] if odd else 0):
        return None
    if twists:  # arrows follow a real solution, so the board stays possible
        path, plain = walk.solve(rng), [e for e, v in d.edges.items() if v[0] == PLAIN]
        steps = {(a, b) for a, b in zip(path, path[1:])}
        for e in rng.sample(plain, min(len(plain), rng.randint(2, 5))):
            kind, k = d.edges.pop(e)
            a, b = e if e in steps else e[::-1]
            d.edges[(a, b)] = (ONE_WAY, k if (a, b) == e else -k)
    d.fitted()
    return None if faults(d) else d


BOOKS = [  # name, count, lines from-to, share of blind walks from-to, with twists
    ("EASY", 100, (8, 15), (.45, .85), False), ("MEDIUM", 100, (13, 22), (.25, .42), False),
    ("HARD", 100, (18, 32), (.0, .22), False), ("ONE_WAY", 100, (10, 24), (.004, .20), True),
    ("DAY_EASY", 106, (8, 15), (.45, .85), False), ("DAY_MEDIUM", 106, (13, 22), (.25, .42), False),
    ("DAY_ONE_WAY", 106, (10, 24), (.004, .20), True), ("DAY_HARD", 53, (18, 32), (.0, .22), False),
]


def batch(job):
    book, seed, seconds = job
    import time
    name, count, sizes, share, twists = BOOKS[book]
    rng, out, end = random.Random(seed), [], time.process_time() + seconds
    while time.process_time() < end:
        d = pattern(rng, sizes, twists)
        if d is None:
            continue
        walk = Walk(d)
        p = walk.blind(random.Random(seed), 60)
        if not share[0] * .5 <= p <= share[1] * 1.3:
            continue
        p = walk.blind(random.Random(seed), 400)
        if share[0] <= p <= share[1]:
            out.append((shape_key(d), p, d, walk.solve(rng)))
    return book, out


def worker(job):
    """One batch in a process of its own."""
    with tempfile.TemporaryFile() as out:
        subprocess.run([sys.executable, __file__, "--job", *map(str, job)], stdout=out, check=True)
        out.seek(0)
        return pickle.load(out)


def text(d, path):
    """points|lines|path: thousandths; a line is from,to and, when needed, kind and bend."""
    pts = " ".join("%d,%d" % (round(p[0] * 1000), round(p[1] * 1000)) for p in d.points)
    ln = " ".join(",".join(str(v) for v in ((a, b) if not kind and not k else (a, b, kind, round(k * 1000)) if k else (a, b, kind)))
                  for (a, b), (kind, k) in d.edges.items())
    return "%s|%s|%s" % (pts, ln, " ".join(map(str, path)))


def read(line):
    """A board of the shipped file as a drawing."""
    pts, lines, _ = line.split("|")
    d = Draft()
    d.points = [tuple(int(v) / 1000 for v in p.split(",")) for p in pts.split()]
    for word in lines.split():
        a, b, kind, k = (list(map(int, word.split(","))) + [0, 0])[:4]
        d.edges[(a, b)] = (kind, k / 1000)
    return d


def again(name, seed, seconds):
    """Draws one book and its days anew before it has shipped; every other board stays."""
    day = "DAY_" + name
    source = OUT.read_text(encoding="utf-8")
    first = (OUT.parent / "first_trails.gd").read_text(encoding="utf-8")
    lists = {m[1]: re.findall(r'"([^"]+)"', m[2]) for m in re.finditer(r"const (\w+) := \[\n(.*?)\n\]", source + first, re.S)}
    keys = {shape_key(read(row)) for other, rows in lists.items() if other not in (name, day) for row in rows}
    book = [b[0] for b in BOOKS].index(name)
    with ThreadPoolExecutor(4) as pool:
        found = [r for _, part in pool.map(worker, [(book, seed + s, seconds) for s in range(4)]) for r in part]
    fresh = []
    for key, p, d, path in found:
        if key not in keys:
            keys.add(key); fresh.append((p, d, path))
    count = {b[0]: b[1] for b in BOOKS}
    print("%s: %d drawn, %d figures nobody has seen, %d needed" % (name, len(found), len(fresh), count[name] + count[day]))
    if len(fresh) < count[name] + count[day]:
        return 1
    random.Random(seed).shuffle(fresh)
    rows = {name: sorted(fresh[:count[name]], key=lambda r: (-r[0], len(r[1].edges))), day: fresh[count[name]:count[name] + count[day]]}
    for n, part in rows.items():
        source = re.sub(r"const %s := \[\n.*?\n\]" % n, lambda _: "const %s := [\n%s\n]" % (n, "\n".join('\t"%s",' % text(d, path) for _, d, path in part)), source, flags=re.S)
        source = re.sub(r"const %s_SHARE := \[.*?\]" % n, lambda _: "const %s_SHARE := [%s]" % (n, ", ".join("%d" % round(p * 100) for p, _, _ in part)), source)
    OUT.write_text(source, encoding="utf-8")
    return 0


def signs():
    out, bad = [], 0
    for name, strokes in SIGNS:
        try:
            d = drawn(strokes)
            wrong = faults(d)
        except ValueError as err:
            d, wrong = None, [str(err)]
        if wrong:
            bad += 1
            print("SIGN", name, *wrong[:5], sep="\n    ")
        else:
            w = Walk(d)
            out.append((name, d, w.solve(random.Random(name)), w.blind(random.Random(name))))
    return out, bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--signs", action="store_true"); ap.add_argument("--write", action="store_true")
    ap.add_argument("--seconds", type=float, default=14); ap.add_argument("--seed", type=int, default=20270101)
    ap.add_argument("--job", nargs=3); ap.add_argument("--again", metavar="BOOK")
    args = ap.parse_args()
    if args.job:
        book, seed, seconds = args.job
        pickle.dump(batch((int(book), int(seed), float(seconds))), sys.stdout.buffer)
        return 0
    if args.again:
        return again(args.again, args.seed, args.seconds)
    drawings, bad = signs()
    print("signs: %d good, %d with faults" % (len(drawings), bad))
    if args.signs or bad:
        return int(bad > 0)
    keys, books = {shape_key(d) for _, d, _, _ in drawings}, defaultdict(list)
    jobs = [(b, args.seed + 1000 * b + s, args.seconds) for b in range(4) for s in range((2, 3, 7, 2)[b])]
    with ThreadPoolExecutor(4) as pool:
        found = list(pool.map(worker, jobs))
    for b in range(4):
        rows = [r for book, part in found if book == b for r in part]
        fresh = []
        for key, p, d, path in rows:
            if key not in keys:
                keys.add(key); fresh.append((p, d, path))
        need = BOOKS[b][1] + BOOKS[[4, 5, 7, 6][b]][1]
        print("%s: %d drawn, %d different, %d needed" % (BOOKS[b][0], len(rows), len(fresh), need))
        if len(fresh) < need:
            return 1
        random.Random(args.seed).shuffle(fresh)
        for name, part in ((BOOKS[b][0], fresh[:BOOKS[b][1]]), (BOOKS[[4, 5, 7, 6][b]][0], fresh[BOOKS[b][1]:need])):
            books[name] = sorted(part, key=lambda r: (-r[0], len(r[1].edges))) if not name.startswith("DAY") else part
    if args.write:
        lines = ["extends RefCounted", "## Every new board of One Path 1.1, written by tools/levelgen/one_path_books.py. Do not edit.",
                 "## points|lines|one way to do it: thousandths; a line is from,to[,kind[,bend]] with kind 1 = one way, 2 = twice.", ""]
        drawings.sort(key=lambda r: (r[0] != "heart", len(r[1].edges) * (1.2 - r[3]), r[0]))
        for name, rows in [("SIGNS", [(p, d, path) for _, d, path, p in drawings])] + [(b[0], books[b[0]]) for b in BOOKS]:
            lines.append("const %s := [" % name)
            lines += ['\t"%s",' % text(d, path) for _, d, path in rows]
            lines += ["]", "## Share of 400 blind walks that finish each board, in percent.",
                      "const %s_SHARE := [%s]" % (name, ", ".join("%d" % round(p * 100) for p, _, _ in rows)), ""]
        OUT.write_text("\n".join(lines), encoding="utf-8")
        print("wrote", OUT, OUT.stat().st_size)
    return 0


if __name__ == "__main__":
    sys.modules["one_path_books"] = sys.modules["__main__"]
    Draft.__module__ = "one_path_books"  # so that a worker's drawings can be read back
    sys.exit(main())
