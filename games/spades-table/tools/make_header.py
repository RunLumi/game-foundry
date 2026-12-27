#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the evening card table, a thread between the partners, with the game's name in its own font.

Usage: python3 games/spades-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/spades-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/spades-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/spades-table/fonts"
K = 2


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size * K)
    axes = {b"Weight": weight}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB")
    # The picture is 3:2. Its left side is bare felt, so the header grows to the left with a mirror
    # image of that felt instead of cutting the cards above and below.
    extra = round(art.height * 1024 / 500) - art.width
    wide = Image.new("RGB", (art.width + extra, art.height))
    wide.paste(ImageOps.mirror(art.crop((0, 0, extra, art.height))), (0, 0))
    wide.paste(art, (extra, 0))
    # The felt darkens toward the old edge; a soft band hides the line where the two halves meet.
    band = wide.crop((extra - 160, 0, extra + 160, art.height)).filter(ImageFilter.GaussianBlur(24))
    mask = Image.new("L", band.size, 0)
    for x in range(band.width):
        mask.paste(round(255 * (1 - abs(x - 160) / 160)), (x, 0, x + 1, band.height))
    wide.paste(band, (extra - 160, 0), mask)
    img = wide.resize((1024 * K, 500 * K), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    title = face("Alegreya-Variable.ttf", 90, 800)
    for i, line in enumerate(("Spades", "Table")):
        d.text((48 * K, (148 + i * 100) * K), line, font=title, fill="#FBF7EE", anchor="lm")
    d.rounded_rectangle([51 * K, 304 * K, 121 * K, 310 * K], 3 * K, fill="#F2C14E")
    d.text((50 * K, 342 * K), "Bid together, win together", font=face("Manrope-Variable.ttf", 25, 700), fill="#EAF1EC", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
