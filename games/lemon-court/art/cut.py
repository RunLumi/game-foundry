"""Cuts the three faces out of the banner with the animals, and the joker's lemon out of the icon's cream tile.
Usage: python3 games/lemon-court/art/cut.py   (needs Pillow and NumPy)"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "games/lemon-court/assets"


CONCEPTS = ROOT / "store/assets/lemon-court/concepts"
FACES = {"hen": (596, 452, 88), "goat": (766, 372, 122), "cat": (956, 480, 104)}  # centre and radius in search-b.png


def plate(name: str) -> None:
    x, y, r = FACES[name]
    im = Image.open(CONCEPTS / "search-b.png").convert("RGB").crop((x - r, y - r, x + r, y + r)).resize((640, 640), Image.LANCZOS)
    mask = Image.new("L", (640, 640), 0)
    ImageDraw.Draw(mask).ellipse((4, 4, 635, 635), fill=255)
    im.putalpha(mask.filter(ImageFilter.GaussianBlur(1.5)))
    im.resize((160, 160), Image.LANCZOS).save(OUT / f"{name}.png")


def largest(arr: np.ndarray) -> np.ndarray:
    """The biggest connected patch of a mask."""
    seen, best = np.zeros_like(arr), []
    for y, x in zip(*np.nonzero(arr)):
        if seen[y, x]:
            continue
        todo, patch = [(y, x)], []
        seen[y, x] = True
        while todo:
            cy, cx = todo.pop()
            patch.append((cy, cx))
            for ny, nx in ((cy + 1, cx), (cy - 1, cx), (cy, cx + 1), (cy, cx - 1)):
                if 0 <= ny < arr.shape[0] and 0 <= nx < arr.shape[1] and arr[ny, nx] and not seen[ny, nx]:
                    seen[ny, nx] = True
                    todo.append((ny, nx))
        best = patch if len(patch) > len(best) else best
    out = np.zeros(arr.shape, "uint8")
    for y, x in best:
        out[y, x] = 255
    return out


def lemon(icon: Path, out: Path) -> None:
    im = Image.open(icon).convert("RGB")
    a = np.asarray(im).astype(int)
    paint = ((a.max(2) - a.min(2) > 88) | (a.sum(2) / 3 < 120)).astype("uint8") * 255
    box = (170, 140, 830, 860)  # inside the tile
    mask = Image.new("L", im.size, 0)
    mask.paste(Image.fromarray(paint).crop(box), box[:2])
    mask = mask.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    ground = mask.copy()
    ImageDraw.floodfill(ground, (0, 0), 128)
    mask = ground.point(lambda v: 0 if v == 128 else 255)  # light spots inside the fruit stay
    keep = Image.fromarray(largest(np.asarray(mask)[::4, ::4] > 0)).filter(ImageFilter.MaxFilter(5)).resize(im.size, Image.BILINEAR)
    mask = Image.fromarray(np.minimum(np.asarray(mask), np.asarray(keep))).filter(ImageFilter.GaussianBlur(1.2))
    im.putalpha(mask)
    im = im.crop(mask.point(lambda v: 255 if v > 60 else 0).getbbox())
    side = max(im.size)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(im, ((side - im.width) // 2, (side - im.height) // 2))
    square.resize((192, 192), Image.LANCZOS).save(out)


if __name__ == "__main__":
    for who in FACES:
        plate(who)
    lemon(CONCEPTS / "icon-a.png", OUT / "lemon.png")
