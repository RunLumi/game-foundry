#!/usr/bin/env python3
"""Google Play header, 1024 x 500: three peaks of cards and a golf flag, with the game's name in its own font.

Usage: python3 games/tripeaks-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/tripeaks-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/tripeaks-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/tripeaks-table/fonts"
K = 2


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size * K)
    axes = {b"Weight": weight}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB").crop((0, 128, 1536, 878))
    img = art.resize((1024 * K, 500 * K), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    title = face("Fraunces-Variable.ttf", 78, 700)
    for i, line in enumerate(("TriPeaks", "Table")):
        d.text((48 * K, (128 + i * 82) * K), line, font=title, fill="#FBF7EE", anchor="lm")
    d.rounded_rectangle([51 * K, 264 * K, 121 * K, 270 * K], 3 * K, fill="#F2B544")
    d.text((50 * K, 304 * K), "and Golf Solitaire", font=face("Nunito-Variable.ttf", 32, 700), fill="#EEF6EF", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
