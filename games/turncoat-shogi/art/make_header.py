#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the coats at the right, the title on the flannel.

Run after `python3 tools/brand/brand_kit.py turncoat-shogi`, which writes a plainer header to the
same path. Usage: python3 games/turncoat-shogi/art/make_header.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/turncoat-shogi/concepts/header-v1.png"
OUT = ROOT / "store/assets/turncoat-shogi/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/turncoat-shogi/fonts"
K = 2  # drawn at twice the size
W, H = 1024 * K, 500 * K


def face(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px * K)
    axes = f.get_variation_axes()
    f.set_variation_by_axes([weight if a["maximum"] >= 700 and a["minimum"] >= 100 else a["default"] for a in axes])
    return f


def main() -> None:
    art = Image.open(ART).convert("RGB")
    scale = max(W / art.width, H / art.height)
    art = art.resize((round(art.width * scale), round(art.height * scale)), Image.LANCZOS)
    top = round((art.height - H) * 0.55)  # keeps the inside-out coat and both rows of coats
    img = art.crop((art.width - W, top, art.width, top + H))
    veil = Image.new("L", (W, 1), 0)
    for x in range(W):
        veil.putpixel((x, 0), max(0, round(120 * (1 - x / (W * 0.5)))))
    img.paste(Image.new("RGB", (W, H), "#16202E"), (0, 0), veil.resize((W, H)))
    d = ImageDraw.Draw(img)
    d.text((56 * K, 186 * K), "Turncoat", font=face("Vollkorn-Variable.ttf", 84, 700), fill="#FFF6E6", anchor="lm")
    d.text((56 * K, 272 * K), "Shogi", font=face("Vollkorn-Variable.ttf", 84, 700), fill="#F0C98A", anchor="lm")
    d.text((58 * K, 344 * K), "Japanese chess you can read", font=face("Commissioner-Variable.ttf", 25, 600), fill="#E6EEF4", anchor="lm")
    img.resize((1024, 500), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
