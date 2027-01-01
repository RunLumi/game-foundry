"""Exact layouts of two real boards of the game, as references for the image model (so every paper is truly symmetric).
Usage: python3 layout.py   (needs Pillow; writes layout-header.png, layout-search.png and layout-icon.png beside this script)"""
import json, math
from pathlib import Path
from PIL import Image, ImageDraw
HERE = Path(__file__).resolve().parent
ROOT = next(p for p in HERE.parents if (p / "games").is_dir()) if any((p / "games").is_dir() for p in HERE.parents) else Path("/Volumes/SSD/launch-worktrees/game-foundry-20270101-1843")
BOARDS = json.loads((ROOT / "games/half-turn/data/boards.json").read_text(encoding="utf-8"))
PAPERS = ["#FFE98A", "#FFB9B0", "#A9D8F2", "#B9E2A8", "#D6BDF0", "#FFC78A"]
INK, CORK, WOOD, PIN = "#1F2A33", "#C9975E", "#6E4A2B", "#D8362A"

def turned(b):  # transpose: wider than high, still the same puzzle
    return {"w": b["h"], "h": b["w"], "pins": [[y, x] for x, y in b["pins"]],
            "answer": ["".join(b["answer"][x][y] for x in range(b["h"])) for y in range(b["w"])]}

def colours(b, star):
    n = len(b["pins"]); near = [set() for _ in range(n)]; a = [[ord(c) - 97 for c in r] for r in b["answer"]]
    for y in range(b["h"]):
        for x in range(b["w"]):
            for dx, dy in ((1, 0), (0, 1)):
                if x + dx < b["w"] and y + dy < b["h"] and a[y][x] != a[y + dy][x + dx]:
                    near[a[y][x]].add(a[y + dy][x + dx]); near[a[y + dy][x + dx]].add(a[y][x])
    out = {star: 0}
    def go(i):
        if i == n: return True
        if i == star: return go(i + 1)
        for k in range(5):
            p = 1 + (i + k) % 5
            if all(out.get(o) != p for o in near[i]):
                out[i] = p
                if go(i + 1): return True
                del out[i]
        return False
    assert go(0); return a, out

def paper(d, squares, cell, at, colour, turn=0.0, pin=(0, 0), lw=8):
    c, s = math.cos(turn), math.sin(turn); px, py = at(*pin)
    def rot(x, y):
        X, Y = at(x, y); X -= px; Y -= py
        return px + X * c - Y * s, py + X * s + Y * c
    for x, y in squares: d.polygon([rot(x, y), rot(x + 1, y), rot(x + 1, y + 1), rot(x, y + 1)], fill=colour, outline=colour)
    for x, y in squares:
        for (ox, oy), e in (((0, -1), ((x, y), (x + 1, y))), ((0, 1), ((x, y + 1), (x + 1, y + 1))), ((-1, 0), ((x, y), (x, y + 1))), ((1, 0), ((x + 1, y), (x + 1, y + 1)))):
            if (x + ox, y + oy) not in squares: d.line([rot(*e[0]), rot(*e[1])], fill=INK, width=lw)

def draw(size, b, star, cell, turn, name):
    im = Image.new("RGB", size, WOOD); d = ImageDraw.Draw(im); a, col = colours(b, star)
    ox, oy = (size[0] - b["w"] * cell) // 2, (size[1] - b["h"] * cell) // 2
    d.rectangle([20, 20, size[0] - 20, size[1] - 20], fill=CORK)
    at = lambda x, y: (ox + x * cell, oy + y * cell)
    for i in [i for i in col if i != star] + [star]:
        sq = {(x, y) for y in range(b["h"]) for x in range(b["w"]) if a[y][x] == i}; p = (b["pins"][i][0] / 2, b["pins"][i][1] / 2)
        assert all((int(2 * p[0] - x - 1), int(2 * p[1] - y - 1)) in sq for x, y in sq), i
        paper(d, sq, cell, at, PAPERS[col[i]], turn if i == star else 0, p)
    for i, (x, y) in enumerate(b["pins"]):
        X, Y = at(x / 2, y / 2); r = cell * (.2 if i == star else .14); d.ellipse([X - r, Y - r, X + r, Y + r], fill=PIN, outline=INK, width=4)
    im.save(HERE / name)

draw((1920, 823), turned(BOARDS[129]), 5, 100, math.radians(-24), "layout-header.png")
draw((1536, 1024), turned(BOARDS[149]), 5, 126, 0, "layout-search.png")
S = {(0, 0), (1, 0), (1, 1), (1, 2), (1, 3), (2, 3)}
im = Image.new("RGB", (1024, 1024), CORK); d = ImageDraw.Draw(im); at = lambda x, y: (512 + (x - 1.5) * 200, 512 + (y - 2) * 200)
paper(d, S, 200, at, PAPERS[0], math.radians(18), (1.5, 2), 22); d.ellipse([402, 402, 622, 622], fill=PIN, outline=INK, width=18); im.save(HERE / "layout-icon.png")
