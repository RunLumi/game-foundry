#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the crowded room at the right, the title on the bare wall and floor.

Run after `python3 tools/brand/brand_kit.py mind-the-piano`, which writes a plainer header to the
same path. Usage: python3 games/mind-the-piano/art/make_header.py
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/mind-the-piano/concepts/header-v1.png"
OUT = ROOT / "store/assets/mind-the-piano/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/mind-the-piano/fonts"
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
    top = round((art.height - H) * 0.55)
    img = art.crop((art.width - W, top, art.width, top + H))
    veil = Image.new("L", (W, 1), 0)
    for x in range(W):
        veil.putpixel((x, 0), max(0, round(215 * (1 - x / (W * 0.56)))))
    img.paste(Image.new("RGB", (W, H), "#13262B"), (0, 0), veil.resize((W, H)))
    d = ImageDraw.Draw(img)
    d.text((54 * K, 158 * K), "Mind the", font=face("PlayfairDisplay-Variable.ttf", 74, 700), fill="#FBF8F0", anchor="lm")
    d.text((54 * K, 240 * K), "Piano", font=face("PlayfairDisplay-Variable.ttf", 100, 700), fill="#F2CE8A", anchor="lm")
    d.text((58 * K, 318 * K), "A sliding block puzzle", font=face("Jost-Variable.ttf", 27, 500), fill="#E8F0EC", anchor="lm")
    img.resize((1024, 500), Image.LANCZOS).save(OUT)


if __name__ == "__main__":
    main()
