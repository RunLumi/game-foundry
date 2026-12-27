"""Builds scripts/presses.gd (grids without a word list) and scripts/sayings.gd (cryptograms).

Every puzzle is proven here: starting from the given letters, a solver that never guesses narrows
the readings of each word (tools/words_proof.txt) until one letter is left for every number. So
each puzzle has exactly one answer in that vocabulary and can be reached by reasoning alone.
Usage: python3 tools/build_puzzles.py   (from the game folder; about a minute)
"""
import json
import pathlib
import random
import string
from concurrent.futures import ProcessPoolExecutor

GAME = pathlib.Path(__file__).resolve().parents[1]
ROWS_7, ROWS_8 = 24, 24          # how many presses of each size
SAYING_WIDTH = 8
FILL = {}
for _w in (GAME / "tools/words_fill.txt").read_text().upper().split():
    FILL.setdefault(len(_w), set()).add(_w)
PROOF = {}
for _w in (GAME / "tools/words_proof.txt").read_text().upper().split():
    PROOF.setdefault(len(_w), []).append(_w)


def shape(w):
    return tuple(w.index(c) for c in w)


def deduce(words, given):
    """words: tuples of cipher symbols. given: symbol -> letter. Returns (solution or None, rounds)."""
    know = dict(given)
    letters = {s: set(string.ascii_uppercase) for w in words for s in w}
    cand = {w: [c for c in PROOF.get(len(w), []) if shape(c) == shape(w)] for w in set(words)}
    rounds = 0
    while True:
        rounds += 1
        changed = False
        for s, c in know.items():
            if s in letters and letters[s] != {c}:
                letters[s] = {c}
                changed = True
            for o in letters:
                if o != s and c in letters[o]:
                    letters[o].discard(c)
                    changed = True
        for w in cand:
            keep = [c for c in cand[w] if all(ch in letters[s] for s, ch in zip(w, c))]
            if len(keep) != len(cand[w]):
                cand[w] = keep
                changed = True
            for i, s in enumerate(w):
                narrowed = letters[s] & {c[i] for c in keep}
                if narrowed != letters[s]:
                    letters[s] = narrowed
                    changed = True
        for s, opts in letters.items():
            if not opts:
                return None, rounds
            if len(opts) == 1 and s not in know:
                know[s] = next(iter(opts))
                changed = True
        if not changed:
            return (know if all(s in know for s in letters) else None), rounds


def least_givens(words, answer, rng, floor):
    """Drops given letters while the puzzle can still be deduced; keeps at least `floor`."""
    order = sorted(answer, key=lambda s: (-sum(w.count(s) for w in words), rng.random()))
    given = dict(answer)
    for s in order:
        if len(given) <= floor:
            break
        trial = {k: v for k, v in given.items() if k != s}
        got, _ = deduce(words, trial)
        if got == answer:
            given = trial
    return given


def cipher(letters, rng):
    numbers = rng.sample(range(1, 27), len(letters))
    return dict(zip(sorted(letters), numbers))


# ── grids ──────────────────────────────────────────────────────────────────
def runs(cells):
    out, cur = [], []
    for ok, pos in cells + [(False, -1)]:
        if ok:
            cur.append(pos)
        else:
            if len(cur) > 1:
                out.append(cur)
            cur = []
    return out


def pattern(n, rng):
    """Words run along every second row and column, as in a newspaper grid, with a half-turn symmetry."""
    odd = 1 if n == 8 else 0
    live = [[r % 2 == 0 or c % 2 == odd for c in range(n)] for r in range(n)]
    if n == 8:  # a half turn swaps the kinds of row, so 8x8 mirrors its blocks along the diagonal instead
        turn = lambda r, c: (7 - c, 7 - r)
    else:
        turn = lambda r, c: (n - 1 - r, n - 1 - c)
    for _ in range(rng.randint(1, 4)):
        r, c = rng.randrange(n), rng.randrange(n)
        live[r][c] = False
        r, c = turn(r, c)
        live[r][c] = False
    slots = []
    for r in range(n):
        slots += runs([(live[r][c], r * n + c) for c in range(n)])
    for c in range(n):
        slots += runs([(live[r][c], r * n + c) for r in range(n)])
    if any(len(s) < 3 for s in slots):
        return None
    covered = {p for s in slots for p in s}
    if any(live[p // n][p % n] and p not in covered for p in range(n * n)):
        return None
    seen, todo = set(), [slots[0][0]]
    while todo:
        p = todo.pop()
        if p in seen:
            continue
        seen.add(p)
        todo += [q for s in slots if p in s for q in s]
    if seen != covered or not (0.42 if n == 7 else 0.4) * n * n <= len(covered):
        return None
    return slots


def fill(slots, rng, budget=4000):
    grid, used, steps = {}, set(), [0]

    def options(s):
        return [w for w in FILL.get(len(s), ()) if w not in used and all(grid.get(p, ch) == ch for p, ch in zip(s, w))]

    def go(rest):
        if not rest:
            return True
        steps[0] += 1
        if steps[0] > budget:
            return False
        opts, s = min(((options(s), s) for s in rest), key=lambda x: len(x[0]))
        rng.shuffle(opts)
        for w in opts[:12]:
            added = [p for p in s if p not in grid]
            for p, ch in zip(s, w):
                grid[p] = ch
            used.add(w)
            if go([x for x in rest if x is not s]):
                return True
            used.discard(w)
            for p in added:
                del grid[p]
        return False

    return grid if go(slots) else None


def make_grid(job):
    n, seed = job
    rng = random.Random(seed)
    for _ in range(400):
        slots = pattern(n, rng)
        if not slots:
            continue
        grid = fill(slots, rng)
        if grid:
            break
    else:
        return None
    key = cipher(set(grid.values()), rng)
    words = [tuple(key[grid[p]] for p in s) for s in slots]
    answer = {v: k for k, v in key.items()}
    given = least_givens(words, answer, rng, 2)
    _, rounds = deduce(words, given)
    codes = [key[grid[p]] if p in grid else 0 for p in range(n * n)]
    return {"w": n, "codes": codes, "slots": slots, "givens": sorted(given), "words": ["".join(grid[p] for p in s) for s in slots],
            "answer": [answer.get(i, "") for i in range(27)], "hard": round(rounds - 1.5 * len(given), 2)}


# ── sayings ────────────────────────────────────────────────────────────────
def make_saying(job):
    k, text = job
    rng = random.Random(9000 + k)
    codes, slots, col = [], [], 0
    key = cipher(set(text) - {" "}, rng)
    for w in text.split():
        if col and col + 1 + len(w) > SAYING_WIDTH:
            codes += [0] * (SAYING_WIDTH - col)
            col = 0
        elif col:
            codes.append(0)
            col += 1
        slots.append(list(range(len(codes), len(codes) + len(w))))
        codes += [key[c] for c in w]
        col += len(w)
    codes += [0] * (-len(codes) % SAYING_WIDTH)
    words = [tuple(codes[p] for p in s) for s in slots]
    answer = {v: c for c, v in key.items()}
    given = least_givens(words, answer, rng, 2)
    _, rounds = deduce(words, given)
    return {"w": SAYING_WIDTH, "codes": codes, "slots": slots, "givens": sorted(given), "words": text.split(),
            "answer": [answer.get(i, "") for i in range(27)], "hard": round(rounds - 1.5 * len(given) , 2)}


def ease(p, givens):
    """More given letters than the proof needs: the ones used most often, so a new player gets a start."""
    left = [n for n in range(1, 27) if p["answer"][n] and n not in p["givens"]]
    left.sort(key=lambda n: (-p["codes"].count(n), n))
    p["givens"] = sorted(p["givens"] + left[:max(0, givens - len(p["givens"]))])


def emit(name, doc, items):
    rows = []
    for p in items:
        rows.append(json.dumps({k: p[k] for k in ("w", "codes", "slots", "givens", "answer")}, separators=(",", ":")))
    (GAME / "scripts" / name).write_text(
        "extends RefCounted\n## " + doc + "\n## Built and proven by tools/build_puzzles.py. Do not edit by hand.\nconst LIST = [\n" + ",\n".join(rows) + ",\n]\n")


def main():
    texts = [t for t in (GAME / "tools/sayings.txt").read_text().splitlines() if t.strip()]
    with ProcessPoolExecutor(6) as ex:
        grids = {n: [g for g in ex.map(make_grid, [(n, 100 * n + s) for s in range(want + (40 if n == 7 else 130))]) if g] for n, want in ((7, ROWS_7), (8, ROWS_8))}
        sayings = list(ex.map(make_saying, enumerate(texts)))
    chosen, uses = [], {}
    for n, want in ((7, ROWS_7), (8, ROWS_8)):
        picked = []
        for g in sorted(grids[n], key=lambda g: len(g["givens"])):
            if len(picked) < want and len(g["givens"]) <= 6 and all(uses.get(w, 0) < (2 if n == 7 else 4) for w in g["words"]):
                picked.append(g)
                for w in g["words"]:
                    uses[w] = uses.get(w, 0) + 1
        print(n, "made", len(grids[n]), "picked", len(picked), "givens", sorted(len(g["givens"]) for g in picked), "words", sum(len(g["words"]) for g in picked))
        chosen += sorted(picked, key=lambda g: g["hard"])
    sayings.sort(key=lambda s: s["hard"])
    for start, size in ((0, ROWS_7), (ROWS_7, ROWS_8)):
        for i in range(size):
            ease(chosen[start + i], 6 - i * 4 // size)
    for i, s in enumerate(sayings):
        ease(s, 7 - i * 5 // len(sayings))
    print("sayings", len(sayings), "givens", [len(s["givens"]) for s in sayings], "letters", [sum(c > 0 for c in s["codes"]) for s in sayings][:10])
    emit("presses.gd", "Codeword grids without a word list: 24 of 7x7, then 24 of 8x8, each group from easy to hard.", chosen)
    emit("sayings.gd", "Cryptograms: one hundred original sayings written for this game, from easy to hard.", sayings)
    for p in (chosen[0], chosen[-1], sayings[0], sayings[-1]):
        print(p["words"], [p["answer"][g] for g in p["givens"]], p["hard"])


if __name__ == "__main__":
    main()
