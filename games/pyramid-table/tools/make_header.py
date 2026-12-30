#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the card pyramid under a saffron lamp, with the game's name in its own font.

Usage: python3 games/pyramid-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/pyramid-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/pyramid-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/pyramid-table/fonts"
K = 2
BARE = 480  # the left of the picture that is bare baize
SEAM = 50


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size * K)
    axes = {b"Weight": weight}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB")
    # The mirror image of the bare baize carries the table on to the left.
    extra = round(art.height * 1024 / 500) - art.width
    wide = Image.new("RGB", (art.width + extra, art.height))
    wide.paste(ImageOps.mirror(art.crop((0, 0, BARE, art.height))).resize((extra, art.height), Image.LANCZOS), (0, 0))
    wide.paste(art, (extra, 0))
    band = wide.crop((extra - SEAM, 0, extra + SEAM, art.height)).filter(ImageFilter.GaussianBlur(8))
    mask = Image.new("L", band.size, 0)
    for x in range(band.width):
        mask.paste(round(180 * (1 - abs(x - SEAM) / SEAM)), (x, 0, x + 1, band.height))
    wide.paste(band, (extra - SEAM, 0), mask)
    img = wide.resize((1024 * K, 500 * K), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    title = face("Fraunces-Variable.ttf", 78, 700)
    for i, line in enumerate(("Pyramid", "Table")):
        d.text((48 * K, (168 + i * 86) * K), line, font=title, fill="#FBF7EE", anchor="lm")
    d.rounded_rectangle([52 * K, 312 * K, 122 * K, 318 * K], 3 * K, fill="#F5A524")
    sub = face("Nunito-Variable.ttf", 25, 700)
    for i, line in enumerate(("Stuck? Go back to", "where you can win.")):
        d.text((51 * K, (350 + i * 33) * K), line, font=sub, fill="#E3E7FA", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__":
    main()
