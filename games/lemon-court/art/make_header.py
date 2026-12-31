#!/usr/bin/env python3
"""Google Play header, 1024 x 500: three glazed tiles at the right, the title on the blue wall.

Run after `python3 tools/brand/brand_kit.py lemon-court`, which writes a plainer header to the
same path. Usage: python3 games/lemon-court/art/make_header.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/lemon-court/concepts/play-a.png"
OUT = ROOT / "store/assets/lemon-court/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/lemon-court/fonts"
K = 2  # drawn at twice the size
W, H = 1024 * K, 500 * K


def face(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px * K)
    if weight != 400:  # Yeseva One has one weight
        f.set_variation_by_axes([weight])
    return f


def main() -> None:
    art = Image.open(ART).convert("RGB")
    scale = max(W / art.width, H / art.height)
    art = art.resize((round(art.width * scale), round(art.height * scale)), Image.LANCZOS)
    top = round((art.height - H) * 0.42)
    img = art.crop((art.width - W, top, art.width, top + H))
    veil = Image.new("L", (W, 1), 0)
    for x in range(W):
        veil.putpixel((x, 0), max(0, round(170 * (1 - x / (W * 0.52)))))
    img.paste(Image.new("RGB", (W, H), "#0E2C5C"), (0, 0), veil.resize((W, H)))
    d = ImageDraw.Draw(img)
    d.text((46 * K, 168 * K), "Lemon Court", font=face("YesevaOne-Regular.ttf", 56, 400), fill="#FFF8EA", anchor="lm")
    for i, line in enumerate(("Rummy tiles,", "no clock, no ads")):
        d.text((50 * K, (238 + 36 * i) * K), line, font=face("SofiaSans-Variable.ttf", 28, 700), fill="#FFE2A3", anchor="lm")
    img.resize((1024, 500), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
