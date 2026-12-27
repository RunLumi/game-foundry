#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the night print shop, with the game's name in its own fonts.

Usage: python3 games/codeword-press/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/codeword-press/concepts/header-v1.png"
OUT = ROOT / "store/assets/codeword-press/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/codeword-press/fonts"
K = 2


def literata(size: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / "Literata-Variable.ttf"), size * K)
    axes = {b"Weight": 700, b"Optical Size": 36}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB")
    high = round(art.width * 500 / 1024)
    top = (art.height - high) // 2
    img = art.crop((0, top, art.width, top + high)).resize((1024 * K, 500 * K), Image.LANCZOS)
    # Night falls over the left side, so the name stands on plain slate.
    shade = Image.linear_gradient("L").rotate(270, expand=True).resize(img.size)
    shade = shade.point(lambda v: int(min(1.0, max(0.0, (v / 255 - 0.46) / 0.14)) * 235))
    img.paste(Image.new("RGB", img.size, "#1E2023"), (0, 0), shade)
    d = ImageDraw.Draw(img)
    for i, line in enumerate(("Codeword", "Press")):
        d.text((48 * K, (132 + i * 80) * K), line, font=literata(74), fill="#F3EBDD", anchor="lm")
    d.rounded_rectangle([50 * K, 268 * K, 120 * K, 274 * K], 3 * K, fill="#D08A4E")
    small = ImageFont.truetype(str(FONTS / "AtkinsonHyperlegible-Bold.ttf"), 28 * K)
    d.text((50 * K, 308 * K), "and Cryptograms", font=small, fill="#F0C9A2", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
