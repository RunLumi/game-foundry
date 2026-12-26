#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the domino train with the game's name in its own font.

Usage: python3 games/dominoes-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/dominoes-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/dominoes-table/v1/play-feature-1024x500.png"
SERIF = ROOT / "games/dominoes-table/fonts/SourceSerif4-Variable.ttf"
K = 2


def main() -> None:
    art = Image.open(ART).convert("RGB")
    # The train keeps to the right; the title stands on the empty felt at the left.
    art = art.crop((40, 134, 1536, 134 + round(1496 * 500 / 1024)))
    img = art.resize((1024 * K, 500 * K), Image.LANCZOS)
    font = ImageFont.truetype(str(SERIF), 76 * K)
    axes = {b"Weight": 700, b"Optical Size": 60}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    d = ImageDraw.Draw(img)
    for i, line in enumerate(("Dominoes", "Table")):
        d.text((48 * K, (170 + i * 84) * K), line, font=font, fill="#F6EDD6", anchor="lm")
    d.rounded_rectangle([50 * K, 312 * K, 134 * K, 318 * K], 3 * K, fill="#C9892B")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
