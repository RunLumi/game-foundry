#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the lakehouse card table at night, with the game's name in its own font.

Usage: python3 games/euchre-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/euchre-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/euchre-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/euchre-table/fonts"
K = 2


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size * K)
    axes = {b"Weight": weight}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB")
    height = round(art.width * 500 / 1024)
    top = (art.height - height) // 2
    img = art.crop((0, top, art.width, top + height)).resize((1024 * K, 500 * K), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    title = face("Literata-Variable.ttf", 80, 700)
    for i, line in enumerate(("Euchre", "Table")):
        d.text((48 * K, (168 + i * 84) * K), line, font=title, fill="#FBF7EE", anchor="lm")
    d.rounded_rectangle([51 * K, 304 * K, 121 * K, 310 * K], 3 * K, fill="#E8A93C")
    d.text((50 * K, 342 * K), "with a computer partner", font=face("Nunito-Variable.ttf", 26, 700), fill="#EAF1F7", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT, OUT.stat().st_size)


if __name__ == "__main__":
    main()
