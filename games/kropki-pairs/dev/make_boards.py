"""Makes the boards of Kropki Pairs and writes scripts/level_books.gd.

    python3 dev/make_boards.py OLD_FACTORY   write the books (OLD_FACTORY: level_factory.gd of 1.0)
    python3 dev/make_boards.py --verify      read the books back and solve every board again

A board is a Latin square in which every pair of neighbours tells its relation: "w" one apart,
"b" double, "." neither. 1 beside 2 fits both dots and shows one of them. A board counts only when
solve() finishes it by reasons, so it has one answer and never needs a guess. logic.gd is written
apart from this file and must agree (tests/test_logic*.gd); rules.gd counts answers by plain search.

One line for each board: answer | dots | tied beads (1) | beads at the start.
Dots: first every row from left to right, then every column pair from top to bottom, row by row.
"""
import json
import pathlib
import random
import re
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent.parent
OUT = HERE / "scripts" / "level_books.gd"
SIZES = {5: (140, 40), 6: (150, 60), 7: (100, 40)}  # books, days
POOL = {5: 900, 6: 900, 7: 500}
SEED = 20270101


def kind(a, b):
    return ("w" if abs(a - b) == 1 else "") + ("b" if max(a, b) == 2 * min(a, b) else "") or "."


def edges(n):
    return [(r * n + c, r * n + c + 1) for r in range(n) for c in range(n - 1)] + \
           [(r * n + c, r * n + n + c) for r in range(n - 1) for c in range(n)]


def fits(dot, a, b):
    return a != b and (dot in kind(a, b) if dot != "." else kind(a, b) == ".")


class Board:
    def __init__(self, n, dots):
        self.n = n
        self.edges = list(zip(edges(n), dots))
        self.lines = [[r * n + c for c in range(n)] for r in range(n)] + [[r * n + c for r in range(n)] for c in range(n)]
        self.ok = {d: [sum(1 << b for b in range(n) if fits(d, a + 1, b + 1)) for a in range(n)] for d in "wb."}
        at = {e: d for e, d in self.edges}
        self.trios = [(l[i], l[i + 1], l[i + 2], at[l[i], l[i + 1]], at[l[i + 1], l[i + 2]]) for l in self.lines for i in range(n - 2)]


def bits(m):
    while m:
        low = m & -m
        yield low.bit_length() - 1
        m ^= low


def solve(board, known):
    """Returns (grid, effort); a square without a reason stays 0."""
    n, full = board.n, (1 << board.n) - 1
    cand, grid, effort = [full] * (n * n), [0] * (n * n), 0

    def put(c, v):
        grid[c] = v
        for line in (board.lines[c // n], board.lines[n + c % n]):
            for o in line:
                if o != c:
                    cand[o] &= ~(1 << v - 1)
        cand[c] = 1 << v - 1

    for c, v in known.items():
        put(c, v)
    while 0 in grid:
        found = False
        for c in range(n * n):
            if not grid[c] and cand[c] and cand[c] & (cand[c] - 1) == 0:
                put(c, cand[c].bit_length())
                found = True
        if not found:
            for line in board.lines:
                for v in range(n):
                    spots = [c for c in line if cand[c] >> v & 1]
                    if len(spots) == 1 and not grid[spots[0]]:
                        put(spots[0], v + 1)
                        found = True
        if found:
            continue
        for (a, b), d in board.edges:
            for x, y in ((a, b), (b, a)):
                can = 0
                for v in bits(cand[y]):
                    can |= board.ok[d][v]
                if cand[x] & ~can:
                    cand[x] &= can
                    effort += 1
                    found = True
        if found:
            continue
        for a, b, c, d, e in board.trios:
            use = [0, 0, 0]
            for v in bits(cand[b]):
                for u in bits(cand[a] & board.ok[d][v]):
                    for w in bits(cand[c] & board.ok[e][v] & ~(1 << u)):
                        use[0] |= 1 << u
                        use[1] |= 1 << v
                        use[2] |= 1 << w
            for cell, m in zip((a, b, c), use):
                if cand[cell] & ~m:
                    cand[cell] &= m
                    effort += 3
                    found = True
        if found:
            continue
        for line in board.lines:
            free = [c for c in line if not grid[c]]
            for i, a in enumerate(free):
                for j in range(i + 1, len(free)):
                    for group in [(a, free[j])] + [(a, free[j], k) for k in free[j + 1:]]:
                        if len(free) <= len(group):
                            continue
                        m = 0
                        for c in group:
                            m |= cand[c]
                        if bin(m).count("1") != len(group):
                            continue
                        for c in free:
                            if c not in group and cand[c] & m:
                                cand[c] &= ~m
                                effort += 5
                                found = True
        if not found:
            break
    return grid, effort


def latin(n, rng):
    """A random Latin square, filled square by square with steps back."""
    grid = [0] * (n * n)

    def fill(c):
        if c == n * n:
            return True
        used = set(grid[c - c % n:c]) | set(grid[c % n:c:n])
        for v in rng.sample(range(1, n + 1), n):
            if v not in used:
                grid[c] = v
                if fill(c + 1):
                    return True
        grid[c] = 0
        return False

    fill(0)
    return grid


def dots_of(answer, n, rng, keep=None):
    out = ""
    for e in edges(n):
        k = kind(answer[e[0]], answer[e[1]])
        out += (keep or {}).get(e) or (k if len(k) == 1 else rng.choice("wb"))
    return out


def shape(answer, n):
    """The same for a board and its turned and mirrored copies."""
    grid = [answer[i * n:i * n + n] for i in range(n)]
    out = []
    for _ in range(4):
        grid = [list(r) for r in zip(*grid[::-1])]
        out += [sum(grid, []), sum([r[::-1] for r in grid], [])]
    return tuple(min("".join(kind(g[a], g[b])[0] for a, b in edges(n)) for g in out))


def shuffled(answer, tied, n, rng):
    """The strings at the start: tied beads in place, at most one other bead of a row already right."""
    out = list(answer)
    for r in range(n):
        free = [c for c in range(r * n, r * n + n) if c not in tied]
        if len(free) < 2:
            continue
        while True:
            values = rng.sample([answer[c] for c in free], len(free))
            if sum(v == answer[c] for c, v in zip(free, values)) <= (1 if len(free) > 3 else 0):
                break
        for c, v in zip(free, values):
            out[c] = v
    return out


def make(job):
    n, seed = job
    rng = random.Random(seed)
    answer = latin(n, rng)
    dots = dots_of(answer, n, rng)
    board, tied = Board(n, dots), {}
    while True:
        grid, effort = solve(board, tied)
        open_cells = [c for c in range(n * n) if not grid[c]]
        if not open_cells:
            break
        c = rng.choice(open_cells)
        tied[c] = answer[c]
        if len(tied) > n:
            return None
    for c in list(tied):
        rest = {k: v for k, v in tied.items() if k != c}
        if 0 not in solve(board, rest)[0]:
            tied = rest
    grid, effort = solve(board, tied)
    assert grid == answer
    return {"n": n, "answer": answer, "dots": dots, "tied": sorted(tied), "effort": effort,
            "start": shuffled(answer, tied, n, rng), "shape": shape(answer, n)}


def line(b):
    word = lambda a: "".join(map(str, a))
    return "|".join([word(b["answer"]), b["dots"], word(int(c in b["tied"]) for c in range(b["n"] ** 2)), word(b["start"])])


def spread(pool, length):
    """An even climb; the last board of every ten is the easiest of its ten."""
    pool = sorted(pool, key=lambda b: (b["effort"], b["answer"]))
    picked = [pool[round(i * (len(pool) - 1) / (length - 1))] for i in range(length)]
    out = []
    for i in range(0, length, 10):
        ten = picked[i:i + 10]
        out += ten[1:] + ten[:1]
    return out


def old_books(path):
    """The boards of 1.0 with every dot shown. Boards that are then the same under turning and
    mirroring are kept once; the table says where each old board went."""
    boards = [json.loads(m) for m in re.findall(r'^(\{"name".*\}),?$', pathlib.Path(path).read_text(), re.M)]
    seen, kept, moved = {}, [], []
    for i, b in enumerate(boards):
        key = shape(b["solution"], 4)
        if key not in seen:
            rng = random.Random(SEED + i)
            seen[key] = len(kept)
            answer = b["solution"]
            keep = {(d[0], d[1]): d[2].lower() for d in b["dots"]}
            tied = {c: v for c, v in b["givens"]}
            dots = dots_of(answer, 4, rng, keep)
            for c in list(tied):  # fewer tied beads where the added dots make them needless
                rest = {k: v for k, v in tied.items() if k != c}
                if 0 not in solve(Board(4, dots), rest)[0]:
                    tied = rest
            grid, effort = solve(Board(4, dots), tied)
            assert grid == answer, i
            kept.append({"n": 4, "answer": answer, "dots": dots, "tied": sorted(tied), "effort": effort,
                         "start": shuffled(answer, tied, 4, rng)})
        moved.append(seen[key])
    extra = 0
    while len(kept) % 10:  # new boards fill the last row of ten
        b, extra = make((4, SEED + extra)), extra + 1
        if b and b["shape"] not in seen:
            seen[b["shape"]] = len(kept)
            kept.append(b)
    return [eased(b, max(0, round(6 * (1 - i / 30))), i) for i, b in enumerate(kept)], moved


def eased(b, extra, seed):
    """The same board with more tied beads, as a foothold."""
    rng = random.Random(seed)
    free = [c for c in range(b["n"] ** 2) if c not in b["tied"]]
    tied = sorted(b["tied"] + rng.sample(free, extra))
    return dict(b, tied=tied, start=shuffled(b["answer"], tied, b["n"], rng))


def book(n):
    """One size: {"BOOK_n": lines, "DAYS_n": lines}."""
    length, days = SIZES[n]
    pool, seen = [], set()
    for i in range(POOL[n]):
        b = make((n, SEED * 10 + n * 1000000 + i))
        if b and b["shape"] not in seen:
            seen.add(b["shape"])
            pool.append(b)
    random.Random(n).shuffle(pool)
    climb = spread(pool[days:], length)
    climb = [eased(b, max(0, round((n - 1) * (1 - 2 * i / length))), i) for i, b in enumerate(climb)]
    effort, tied = [b["effort"] for b in climb], [len(b["tied"]) for b in climb]
    print(n, "pool", len(pool), "effort", effort[0], effort[length // 2], max(effort), "tied", min(tied), sum(tied) / length, max(tied), file=sys.stderr)
    return {"BOOK_%d" % n: [line(b) for b in climb], "DAYS_%d" % n: [line(eased(b, 1, i)) for i, b in enumerate(pool[:days])]}


def write(old):
    """Each size is made by a process of its own."""
    parts = {n: subprocess.Popen([sys.executable, __file__, "--size", str(n)], stdout=subprocess.PIPE, text=True) for n in SIZES}
    kept, moved = old_books(old)
    books = {"BOOK_4": [line(b) for b in kept]}
    for part in parts.values():
        books.update(json.loads(part.communicate()[0]))
    text = ["extends RefCounted", "## All boards: answer | dots | tied beads | beads at the start.",
            "## Written by dev/make_boards.py, which explains the format; do not edit by hand.", "",
            "## Where each of the 120 boards of 1.0 is now.", "const MOVED := %s" % moved]
    for name, rows in books.items():
        text += ["", "const %s := [" % name] + ['\t"%s",' % row for row in rows] + ["]"]
    OUT.write_text("\n".join(text) + "\n")
    print("4x4:", len(kept), "boards")


def verify():
    count, seen = 0, set()
    for row in re.findall(r'^\t"([^"]+)",$', OUT.read_text(), re.M):
        answer, dots, tied, start = row.split("|")
        n = int(len(answer) ** 0.5)
        want = [int(v) for v in answer]
        assert all(fits(d, want[a], want[b]) for (a, b), d in zip(edges(n), dots)) and len(dots) == 2 * n * (n - 1)
        known = {c: want[c] for c in range(n * n) if tied[c] == "1"}
        assert solve(Board(n, dots), known)[0] == want
        assert all(sorted(start[r * n:r * n + n]) == sorted(answer[:n]) for r in range(n))
        assert all(start[c] == answer[c] for c in known) and start != answer
        key = shape(want, n)
        assert key not in seen
        seen.add(key)
        count += 1
    print("OK", count, "boards: one answer each by reasons, no two the same under turning and mirroring")


if __name__ == "__main__":
    if sys.argv[1] == "--verify":
        verify()
    elif sys.argv[1] == "--size":
        print(json.dumps(book(int(sys.argv[2]))))
    else:
        write(sys.argv[1])
