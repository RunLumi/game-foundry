"""Builds the picture books of Nonogram Canvas from the drawings in nonogram_art/.

Every board is solved line by line (nonogram_lines.py). Where a drawing would need a guess, painted
squares become squares that only get their color at the end, as few as possible: the finished picture
stays exactly as drawn.

Usage: python3 tools/levelgen/nonogram_build.py --sheet out.png [book]   look at the drawings
       python3 tools/levelgen/nonogram_build.py                          write games/.../picture_books.gd
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from nonogram_lines import clues, solve, unresolved  # noqa: E402
from nonogram_murals import ALL, panels  # noqa: E402

ART = Path(__file__).parent / "nonogram_art"
PAINTS = {
    "R": "#C8402F", "O": "#E0812F", "Y": "#EFBE3E", "G": "#5E9A4E", "D": "#2F6B4A", "B": "#3E78B8", "N": "#26456F",
    "L": "#8FC3DC", "P": "#7B4F96", "K": "#E58FA5", "W": "#FBF8F0", "C": "#EAD3A4", "T": "#8D5B3A", "S": "#7C8894",
    "X": "#2B2A30",
    # mixed for the murals
    "A": "#F2B98A", "E": "#1F6F78", "F": "#A9C77E", "H": "#C98B5A", "I": "#CFE4EC", "J": "#B9C2C9", "M": "#9C3A2C",
    "U": "#5A3A28", "V": "#B7A6D3", "Z": "#F7DDA6",
}
GROUNDS = {
    "sky": "#CFE4EC", "cream": "#F5E8CC", "mint": "#D5E6CC", "blush": "#F4D9CF", "sand": "#EFDDB2", "snow": "#DCE6EE",
    "night": "#33405F", "dusk": "#C9C3DF", "plum": "#DCCBE0", "sea": "#A9D2D6",
}


def read(path: Path, size: int) -> list[dict]:
    out = []
    for line in path.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        head, body = line.split()
        name, ground, *flags = head.split(":") if ":" in head else (head, "cream")
        rows = body.split("/")
        if "m" in flags:
            rows = [r + (r[::-1] if size % 2 == 0 else r[-2::-1]) for r in rows]
        assert len(rows) == size and all(len(r) == size for r in rows), f"{name}: wrong shape"
        out.append({"name": name, "ground": ground, "rows": rows})
    return out


def grid_of(rows: list[str]) -> list[int]:
    return [sum(1 << c for c, ch in enumerate(r) if ch.isupper()) for r in rows]


def fair(pic: dict, seed: int = 7) -> dict:
    """The same picture with as few squares as possible switched between painted and empty so that no
    guess is needed. Background squares are never painted."""
    rows = [list(r) for r in pic["rows"]]
    w = len(rows[0])
    rng = random.Random(seed)
    best = unresolved(grid_of(["".join(r) for r in rows]), w)
    flips, stale = 0, 0
    while best:
        r, c = rng.choice(best)
        if stale > 12:  # the trouble may start next to the open squares
            r, c = max(0, min(len(rows) - 1, r + rng.randint(-2, 2))), max(0, min(w - 1, c + rng.randint(-2, 2)))
        if rows[r][c] == ".":
            stale += 1
        else:
            rows[r][c] = rows[r][c].swapcase()
            left = unresolved(grid_of(["".join(x) for x in rows]), w)
            if len(left) < len(best):
                best, flips, stale = left, flips + 1, 0
            else:
                rows[r][c] = rows[r][c].swapcase()
                stale += 1
        if stale > 400:
            return pic | {"stuck": best, "flips": flips}
    fixed = ["".join(r) for r in rows]
    return pic | {"rows": fixed, "flips": flips, "sweeps": solve(*clues(grid_of(fixed), w))[2]}


LIVELY = 1.8  # numbers on the rim for each row, after the fine for lines that give themselves away


def share(rows: list[str]) -> float:
    return sum(ch.isupper() for r in rows for ch in r) / sum(len(r) for r in rows)


def rich(rows: list[str]) -> int:
    """Numbers on the rim, less a fine for lines that are empty or full: they give themselves away."""
    a, b = clues(grid_of(rows), len(rows[0]))
    n = len(rows[0])
    return sum(len(c) for c in a + b) - 3 * sum(c in ((), (n,)) for c in a + b)


def lively(pic: dict) -> dict:
    """A single picture as drawn, unless that gives itself away: then other paints of it go first."""
    made = fair(pic)
    if rich(made["rows"]) >= LIVELY * len(pic["rows"]):
        return made
    other = best_panel(pic)
    return other if rich(other["rows"]) > rich(made["rows"]) else made


def best_panel(pic: dict) -> dict:
    """A panel of a mural: which of its paints are painted first is free, because every square gets its
    color at the end. Take the choice that makes the best puzzle."""
    paints = sorted({ch.upper() for r in pic["rows"] for ch in r if ch != "."})
    options = []
    for bits in range(1, 2 ** len(paints) - 1):
        on = {p for i, p in enumerate(paints) if bits >> i & 1}
        rows = ["".join(ch.upper() if ch.upper() in on else ch.lower() for ch in r) for r in pic["rows"]]
        if 0.3 <= share(rows) <= 0.75:
            options.append((rich(rows), rows))
    options.sort(key=lambda o: -o[0])
    for _, rows in options[:200]:
        made = fair(pic | {"rows": rows})
        if "stuck" not in made and made["flips"] <= 14:
            return made
    return fair(pic)


def books() -> dict[str, list[dict]]:
    out = {"medium": read(ART / "medium.txt", 10)}
    if (ART / "large.txt").exists():
        out["large"] = read(ART / "large.txt", 15)
    for name, draw in ALL:
        out["mural_" + name] = panels(name, draw, PAINTS)
    return out


def sheet(pics: list[dict], path: str, cell: int = 8, across: int = 12) -> None:
    from PIL import Image, ImageDraw
    n = len(pics[0]["rows"])
    box = n * cell
    lines = -(-len(pics) // across)
    img = Image.new("RGB", (across * (box + 10) + 10, lines * (box + 24) + 10), "#888888")
    d = ImageDraw.Draw(img)
    for i, p in enumerate(pics):
        x0, y0 = 10 + i % across * (box + 10), 10 + i // across * (box + 24)
        d.rectangle([x0, y0, x0 + box - 1, y0 + box - 1], fill=GROUNDS[p["ground"]])
        for r, row in enumerate(p["rows"]):
            for c, ch in enumerate(row):
                if ch != ".":
                    d.rectangle([x0 + c * cell, y0 + r * cell, x0 + (c + 1) * cell - 1, y0 + (r + 1) * cell - 1], fill=PAINTS[ch.upper()])
        d.text((x0, y0 + box + 1), p["name"][:13], fill="white")
    img.save(path)


if __name__ == "__main__":
    made = {k: [(best_panel if k.startswith("mural_") else lively)(p) for p in v] for k, v in books().items()}
    for k, v in made.items():
        stuck = [p["name"] for p in v if "stuck" in p]
        print(k, len(v), "stuck:", stuck, "changed squares:", sorted([(p["flips"], p["name"]) for p in v if p["flips"]], reverse=True)[:12])
        empty = [(p["name"], i) for p in v for i, g in enumerate(grid_of(p["rows"])) if g == 0]
        print("   sweeps", sorted(p.get("sweeps", 0) for p in v), "empty rows", len(empty))
        poor = [(p["name"], rich(p["rows"]), round(share(p["rows"]), 2)) for p in v if rich(p["rows"]) < (22 if k.startswith("mural") else 12)]
        print("   poor:", poor)
    if "--sheet" in sys.argv:
        i = sys.argv.index("--sheet")
        sheet(made[sys.argv[i + 2]], sys.argv[i + 1], across=12 if sys.argv[i + 2] == "medium" else 10, cell=8 if sys.argv[i + 2] == "medium" else 6)


def wall(made: dict, path: str, cell: int = 9) -> None:
    """All murals side by side; above in their colors, below what the player paints."""
    from PIL import Image, ImageDraw
    names = [k for k in made if k.startswith("mural_")]
    img = Image.new("RGB", (len(names) * (30 * cell + 10), 80 * cell + 30), "#888888")
    d = ImageDraw.Draw(img)
    for m, k in enumerate(names):
        for i, p in enumerate(made[k]):
            for r, row in enumerate(p["rows"]):
                for c, ch in enumerate(row):
                    x, y = m * (30 * cell + 10) + (i % 3 * 10 + c) * cell, (i // 3 * 10 + r) * cell
                    d.rectangle([x, y, x + cell - 1, y + cell - 1], fill=PAINTS[ch.upper()])
                    y += 40 * cell + 20
                    d.rectangle([x, y, x + cell - 1, y + cell - 1], fill="#B8442F" if ch.isupper() else "#FFF8E8")
    img.save(path)


if __name__ == "__main__" and "--wall" in sys.argv:
    wall(made, sys.argv[sys.argv.index("--wall") + 1])


# ── what the game loads ─────────────────────────────────────────────────────
GAME = Path(__file__).resolve().parents[2] / "games/nonogram-canvas"
SMALL_LOOKS = [("cream", "R"), ("sky", "N"), ("mint", "D"), ("sand", "E"), ("blush", "M"), ("plum", "P"), ("night", "Y"), ("snow", "B"),
               ("sea", "U"), ("dusk", "N"), ("cream", "O"), ("night", "L"), ("mint", "R")]


def small() -> list[dict]:
    """The 130 boards of version 1.0, unchanged and in their old order; each gets a paint and a ground."""
    import json
    import re
    text = (GAME / "scripts/level_data.gd").read_text(encoding="utf-8") if (GAME / "scripts/level_data.gd").exists() else \
        (ART / "small.txt").read_text(encoding="utf-8")
    out = []
    for i, raw in enumerate(re.findall(r"^\t(\{.*?\}),?$", text, flags=re.M)):
        board = json.loads(raw)
        n = len(board["rows"])
        ground, paint = SMALL_LOOKS[i * 5 % len(SMALL_LOOKS)]
        rows = ["".join(paint if board["mask"][r * n + c] == 1 else "." for c in range(n)) for r in range(n)]
        out.append({"name": board["name"], "ground": ground, "rows": rows})
    return out


def effort(pic: dict) -> tuple[int, int]:
    """Sweeps over the board, then how many squares are still open after the first look at every line."""
    bits = grid_of(pic["rows"])
    n = len(pic["rows"][0])
    rows, cols = clues(bits, n)
    from nonogram_lines import forced
    known = set()
    for r, clue in enumerate(rows):
        a, b = forced(clue, n, 0, 0)
        known |= {(r, c) for c in range(n) if (a | b) >> c & 1}
    for c, clue in enumerate(cols):
        a, b = forced(clue, n, 0, 0)
        known |= {(r, c) for r in range(n) if (a | b) >> r & 1}
    return solve(rows, cols)[2], n * n - len(known)


def write() -> None:
    from nonogram_tiles import year
    shelves = [("SMALL", small())]
    shelves += [(k.upper(), sorted(v, key=effort)) for k, v in made.items() if not k.startswith("mural_")]
    shelves += [("MURALS", [p for k, v in made.items() if k.startswith("mural_") for p in v]), ("TILES", year())]
    lines = ["extends RefCounted", "## The pictures of Nonogram Canvas. GENERATED by tools/levelgen/nonogram_build.py: do not edit.",
             "## Each is \"ground rows\": a capital letter is a square to paint, a small letter shows its paint only when the",
             "## picture is done, a dot is the ground.", "", "const PAINTS := {"]
    lines += [f'\t"{k}": Color("{v}"),' for k, v in PAINTS.items()] + ["}", "const GROUNDS := {"]
    lines += [f'\t"{k}": Color("{v}"),' for k, v in GROUNDS.items()] + ["}"]
    for name, pics in shelves:
        lines += ["", f"const {name}: Array[String] = ["] + [f'\t"{p["ground"]} {"/".join(p["rows"])}",' for p in pics] + ["]"]
        bad = [p["name"] for p in pics if unresolved(grid_of(p["rows"]), len(p["rows"][0]))]
        print(name, len(pics), "need a guess:", bad)
    lines += ["", "const MURAL_NAMES: Array[String] = [" + ", ".join(f'"{k[6:]}"' for k in made if k.startswith("mural_")) + "]", ""]
    (GAME / "scripts/picture_books.gd").write_text("\n".join(lines), encoding="utf-8")
    dup = {}
    for name, pics in shelves:
        for i, p in enumerate(pics):
            dup.setdefault(tuple(grid_of(p["rows"])) + (len(p["rows"]),), []).append((name, i, p["name"]))
    print("same twice:", [v for v in dup.values() if len(v) > 1])
    print("order of Medium:", [p["name"] for p in dict(shelves)["MEDIUM"]])
    print("order of Large:", [p["name"] for p in dict(shelves)["LARGE"]])


if __name__ == "__main__" and "--sheet" not in sys.argv and "--wall" not in sys.argv:
    write()
