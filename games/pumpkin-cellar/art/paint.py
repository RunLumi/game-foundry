"""Paints the pictures of Pumpkin Cellar with art/paint.cpp, which is compiled first.
Usage: python3 art/paint.py sprites | floors | scene <name> <width> <height> <out.png> [samples]"""
from __future__ import annotations

import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
OUT = HERE.parent / "assets" / "art"
SPRITE = 216  # pixels for 1.5 squares: sharp on a phone with three pixels to a point
SQUARE = 72
KINDS = {"badger": range(16), "glad": [0], "rollx": range(12), "rollz": range(12), "home": [0], "hatch": [0],
         "thing": [p * 10 + k for p in range(6) for k in range(3)]}


def compiled() -> Path:
    binary = Path(tempfile.mkdtemp()) / "paint"
    subprocess.run(["clang++", "-O3", "-ffast-math", "-std=c++17", "-o", str(binary), str(HERE / "paint.cpp")], check=True)
    return binary


def raw(binary: Path, args: list[str], size: tuple[int, int]) -> Image.Image:
    data = subprocess.run([str(binary), *args], check=True, capture_output=True).stdout
    return Image.frombytes("RGBA", size, data)


def sprite(binary: Path, kind: str, n: int) -> None:
    raw(binary, ["sprite", kind, str(n), str(SPRITE)], (SPRITE, SPRITE)).save(OUT / f"{kind}_{n}.png", optimize=True)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    binary = compiled()
    what = sys.argv[1] if len(sys.argv) > 1 else ""
    if what == "sprites":
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(lambda j: sprite(binary, *j), [(k, n) for k, ns in KINDS.items() for n in ns]))
    elif what == "floors":
        for part in range(6):
            raw(binary, ["floor", str(part), str(SQUARE)], (SQUARE * 8, SQUARE * 10)).convert("RGB").save(OUT / f"floor_{part}.png", optimize=True)
    elif what == "scene":
        name, w, h, out = sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), sys.argv[5]
        raw(binary, ["scene", name, str(w), str(h), *sys.argv[6:]], (w, h)).convert("RGB").save(out)
    else:
        print(__doc__)
        return 2
    return 0


if __name__ == "__main__":
    sys.exit(main())
