#!/usr/bin/env python3
"""Google Play header, 1024 x 500: five dice on the veranda rail, with the game's name in its own font.

Usage: python3 games/yatzy-veranda/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/yatzy-veranda/concepts/header-v1.png"
OUT = ROOT / "store/assets/yatzy-veranda/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/yatzy-veranda/fonts"
K = 2
TOP = 92  # the crop keeps the lantern and the dice
# The picture came with one centre pip almost missing: it gets a copy of its neighbour.
PIP_FROM, PIP_TO, PIP_R = (993, 582), (950, 585), (15, 9)


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size * K)
    axes = {b"Weight": weight}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB")
    rx, ry = PIP_R
    pip = art.crop((PIP_FROM[0] - rx, PIP_FROM[1] - ry, PIP_FROM[0] + rx, PIP_FROM[1] + ry))
    mask = Image.new("L", pip.size, 0)
    ImageDraw.Draw(mask).ellipse((2, 1, 2 * rx - 3, 2 * ry - 2), fill=255)
    art.paste(pip, (PIP_TO[0] - rx, PIP_TO[1] - ry), mask.filter(ImageFilter.GaussianBlur(1)))
    img = art.crop((0, TOP, art.width, TOP + round(art.width * 500 / 1024))).resize((1024 * K, 500 * K), Image.LANCZOS)
    glow = Image.new("L", img.size, 0)
    ImageDraw.Draw(glow).rectangle((0, 0, 350 * K, 275 * K), fill=150)
    img.paste(Image.new("RGB", img.size, "#F6E7CC"), (0, 0), glow.filter(ImageFilter.GaussianBlur(70 * K)))
    d = ImageDraw.Draw(img)
    title = face("Fraunces-Variable.ttf", 74, 700)
    for i, line in enumerate(("Yatzy", "Veranda")):
        d.text((40 * K, (74 + i * 76) * K), line, font=title, fill="#8F3D1B", anchor="lm")
    sub = face("Nunito-Variable.ttf", 26, 800)
    for i, line in enumerate(("Same dice for both.", "Only choices differ.")):
        d.text((43 * K, (212 + i * 33) * K), line, font=sub, fill="#2A2522", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__":
    main()
