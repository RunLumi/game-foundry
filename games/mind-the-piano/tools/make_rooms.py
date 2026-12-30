#!/usr/bin/env python3
"""Chooses the sixty rooms from rooms.c candidates and writes data/rooms.json.

usage: make_rooms.py <folder with c<chapter>*.jsonl>
Ten rooms a chapter, on a rising curve of least moves. A room is refused when it is a mirror or a
turn of another, has fewer than half its pieces moving in the shortest way out, starts with the piano
beside the door, or has more positions than the hint table may hold.
"""
import glob, json, pathlib, sys

TARGET = [[2, 3, 3, 4, 5, 5, 6, 7, 8, 9], [8, 9, 11, 12, 14, 15, 17, 19, 22, 25], [10, 12, 13, 15, 17, 19, 21, 24, 27, 31],
          [12, 14, 16, 18, 21, 23, 26, 29, 32, 36], [18, 20, 23, 26, 28, 31, 34, 37, 41, 46], [38, 42, 46, 50, 55, 60, 66, 73, 81, 90]]
MAX_STATES = [2000, 6000, 16000, 20000, 20000, 26000]
CELLS = [[(0, 0), (1, 0), (0, 1), (1, 1)], [(0, 0)], [(0, 0), (1, 0)], [(0, 0), (0, 1)], [(0, 0), (1, 0), (2, 0)], [(0, 0), (0, 1), (0, 2)],
         [(0, 0), (0, 1), (1, 1)], [(0, 0), (1, 0), (0, 1)], [(0, 0), (1, 0), (1, 1)], [(1, 0), (0, 1), (1, 1)]]


def pieces(r):
    return [frozenset((a % r["w"] + x, a // r["w"] + y) for x, y in CELLS[k]) for k, a in r["pieces"]]


def shape(r):
    """The room up to turns and mirrors: the pieces, the pillars and the door."""
    w, h, g = r["w"], r["h"], r["goal"]
    ps = pieces(r)
    pil = [(i % w, i // w) for i in range(w * h) if r["pillars"] >> i & 1]
    door = [(g % w + x, g // w + y) for x, y in CELLS[0]]
    best = None
    for s in range(8):
        def f(c):
            x, y = c
            x = w - 1 - x if s & 1 else x
            y = h - 1 - y if s & 2 else y
            return (y, x) if s & 4 else (x, y)
        t = (str(sorted(map(f, ps[0]))), str(sorted(sorted(map(f, p)) for p in ps[1:])), str(sorted(map(f, pil))), str(sorted(map(f, door))))
        best = t if best is None or t < best else best
    return best


def score(r):
    kinds = {k for k, _ in r["pieces"]}
    return (r["used"] / r["np"], len(kinds), -r["firsts"], r["away"])


def main():
    src = pathlib.Path(sys.argv[1])
    out, seen = [], set()
    for ch in range(6):
        cand = [json.loads(l) for f in sorted(glob.glob(str(src / f"c{ch}*.jsonl"))) for l in open(f) if l.endswith("}\n")]
        cand = [r for r in cand if r["used"] * 2 >= r["np"] and r["away"] >= (1 if ch == 0 else 2) and r["states"] <= MAX_STATES[ch] and r["min"] <= 95]
        if ch == 3:
            cand = [r for r in cand if any(6 <= k <= 9 for k, _ in r["pieces"])]
        sides = [0, 0, 0, 0]
        for t in TARGET[ch]:
            pool = sorted(cand, key=lambda r: (abs(r["min"] - t), sides[r["side"]], tuple(-v for v in score(r))))
            for r in pool:
                if shape(r) not in seen:
                    seen.add(shape(r))
                    sides[r["side"]] += 1
                    out.append(r)
                    break
        out[-10:] = sorted(out[-10:], key=lambda r: r["min"])
    keep = ["ch", "w", "h", "pillars", "side", "goal", "min", "states", "pieces"]
    rooms = [{k: r[k] for k in keep} for r in out]
    dest = pathlib.Path(__file__).resolve().parents[1] / "data"
    dest.mkdir(exist_ok=True)
    (dest / "rooms.json").write_text("[\n" + ",\n".join(json.dumps(r, separators=(",", ":")) for r in rooms) + "\n]\n")
    for c in range(6):
        print(c, [r["min"] for r in rooms if r["ch"] == c], sum(r["states"] for r in rooms if r["ch"] == c), "doors", [r["side"] for r in rooms if r["ch"] == c])
    print("rooms", len(rooms), "positions", sum(r["states"] for r in rooms))


main()
