#!/usr/bin/env python3
"""Google Play header, 1024 x 500: glazed number tiles on slate, 3 and 7 joined by a saffron thread,
with the game's name in its own fonts.

Usage: python3 games/ten-pair-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/ten-pair-table/concepts/header-v2.png"
OUT = ROOT / "store/assets/ten-pair-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/ten-pair-table/fonts"
K = 2
TOP = 58  # of the 1024 px high picture: both joined tiles stay inside the crop


def main() -> None:
    art = Image.open(ART).convert("RGB")
    height = round(art.width * 500 / 1024)
    img = art.crop((0, TOP, art.width, TOP + height)).resize((1024 * K, 500 * K), Image.LANCZOS)
    d = ImageDraw.Draw(img)
    title = ImageFont.truetype(str(FONTS / "Lora-Variable.ttf"), 86 * K)
    title.set_variation_by_axes([700])
    for i, line in enumerate(("Ten", "Pair")):
        d.text((50 * K, (150 + i * 88) * K), line, font=title, fill="#F6EEDF", anchor="lm")
    d.rounded_rectangle([54 * K, 296 * K, 124 * K, 302 * K], 3 * K, fill="#F0B13A")
    sub = ImageFont.truetype(str(FONTS / "AtkinsonHyperlegible-Bold.ttf"), 27 * K)
    for i, line in enumerate(("Hints that", "lead to a win.")):
        d.text((52 * K, (338 + i * 34) * K), line, font=sub, fill="#F6EEDF", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__":
    main()
