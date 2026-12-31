#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the table and its crowd at the right, the title on the quiet sea.

Run after `python3 tools/brand/brand_kit.py puffin-pier`, which writes a plainer header to the
same path. Usage: python3 games/puffin-pier/art/make_header.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/puffin-pier/concepts/play-a.png"
OUT = ROOT / "store/assets/puffin-pier/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/puffin-pier/fonts"
K = 2  # drawn at twice the size
W, H = 1024 * K, 500 * K


def face(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px * K)
    if weight != 400:  # Dela Gothic One has one weight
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
    img.paste(Image.new("RGB", (W, H), "#0C2E40"), (0, 0), veil.resize((W, H)))
    d = ImageDraw.Draw(img)
    d.text((50 * K, 168 * K), "Puffin", font=face("DelaGothic-Pier.ttf", 82, 400), fill="#FFF8EA", anchor="lm")
    d.text((50 * K, 262 * K), "Pier", font=face("DelaGothic-Pier.ttf", 82, 400), fill="#FFB45C", anchor="lm")
    d.text((54 * K, 340 * K), "Air hockey for one or two", font=face("Mulish-Variable.ttf", 27, 700), fill="#EAF5F9", anchor="lm")
    img.resize((1024, 500), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
