"""Cuts whole figures out of games/prop-and-cop/art/src and enlarges them without blur.

The pictures are flat colour, so each is enlarged, every pixel is set to the nearest colour of the picture's own
palette, and the result is made smaller again: edges stay as sharp as if they had been drawn at that size.
Usage: python3 figures.py   (writes figures/<name>.png)
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
SRC = HERE.parents[3] / "games" / "prop-and-cop" / "art" / "src"
# name: sheet, left, top, right, bottom
CUTS = {"rose": ("queens", 385, 185, 762, 826), "pearls": ("queens", 772, 185, 1154, 826), "umbrella": ("queens", 1150, 190, 1532, 826),
        "veil": ("queens", 4, 190, 384, 826), "guard": ("jacks", 2, 215, 390, 867), "porter": ("jacks", 394, 168, 752, 867),
        "watch": ("kings", 398, 190, 764, 880), "lantern": ("kings", 1150, 168, 1530, 880), "map": ("kings", 776, 172, 1138, 880)}
OUT = 2.0  # enlargement
UP = 4


def cut(sheet: str, box: tuple[int, int, int, int]) -> Image.Image:
    part = Image.open(SRC / f"{sheet}.jpg").convert("RGB").crop(box).filter(ImageFilter.MedianFilter(3))
    pal = part.quantize(14, method=Image.Quantize.MEDIANCUT, kmeans=3)
    colours = np.array(pal.getpalette()[:14 * 3], float).reshape(-1, 3)
    big = part.resize((part.width * UP, part.height * UP), Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.6))
    a = np.asarray(big, float)
    best = np.zeros(a.shape[:2], int)
    least = np.full(a.shape[:2], 1e12)
    for i, c in enumerate(colours):
        d = ((a - c) ** 2).sum(2)
        m = d < least
        best[m] = i
        least[m] = d[m]
    flat = Image.fromarray(colours[best].round().astype("uint8"), "RGB")
    wide = Image.new("RGB", (flat.width + 2, flat.height + 1), flat.getpixel((4, 4)))
    wide.paste(flat, (1, 1))
    mark = (255, 0, 255)
    for x in (0, wide.width - 1):
        ImageDraw.floodfill(wide, (x, 0), mark, thresh=26)
    diff = ImageChops.difference(wide, Image.new("RGB", wide.size, mark)).convert("L")
    alpha = diff.point(lambda v: 0 if v == 0 else 255).crop((1, 1, flat.width + 1, flat.height + 1)).filter(ImageFilter.MinFilter(3))
    flat.putalpha(alpha)
    return flat.resize((int(part.width * OUT), int(part.height * OUT)), Image.LANCZOS)


if __name__ == "__main__":
    (HERE / "figures").mkdir(exist_ok=True)
    for name, (sheet, *box) in CUTS.items():
        cut(sheet, tuple(box)).save(HERE / "figures" / f"{name}.png")
