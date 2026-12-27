#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the late card table in a quiet parlour, with the game's name in its own font.

Usage: python3 games/hearts-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/hearts-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/hearts-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/hearts-table/fonts"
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
    img = wide.resize((1024 * K, 500 * K), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    title = face("Fraunces-Variable.ttf", 84, 700)
    for i, line in enumerate(("Hearts", "Table")):
        d.text((48 * K, (168 + i * 84) * K), line, font=title, fill="#FBF7EE", anchor="lm")
    d.rounded_rectangle([51 * K, 304 * K, 121 * K, 310 * K], 3 * K, fill="#E9A46A")
    d.text((50 * K, 342 * K), "Pass three, duck the queen", font=face("Figtree-Variable.ttf", 26, 700), fill="#F7ECEF", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
