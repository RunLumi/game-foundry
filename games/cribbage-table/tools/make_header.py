#!/usr/bin/env python3
"""Google Play header, 1024 x 500: the maple peg board on a walnut table, with the game's name in its own font.

Usage: python3 games/cribbage-table/tools/make_header.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/cribbage-table/concepts/header-v1.png"
OUT = ROOT / "store/assets/cribbage-table/v1/play-feature-1024x500.png"
FONTS = ROOT / "games/cribbage-table/fonts"
K = 2
EXTRA = 320  # bare table added at the left, for the name
TOP = 60  # rows cut from the top; the rest is cut from the bottom


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size * K)
    axes = {b"Weight": weight}
    font.set_variation_by_axes([axes.get(v["name"], v["default"]) for v in font.get_variation_axes()])
    return font


def main() -> None:
    art = Image.open(ART).convert("RGB")
    # The left of the picture is bare walnut, so its mirror image carries the table on.
    wide = Image.new("RGB", (art.width + EXTRA, art.height))
    wide.paste(ImageOps.mirror(art.crop((0, 0, EXTRA, art.height))), (0, 0))
    wide.paste(art, (EXTRA, 0))
    # A soft band hides the line where the two halves meet.
    band = wide.crop((EXTRA - 60, 0, EXTRA + 60, art.height)).filter(ImageFilter.GaussianBlur(10))
    mask = Image.new("L", band.size, 0)
    for x in range(band.width):
        mask.paste(round(200 * (1 - abs(x - 60) / 60)), (x, 0, x + 1, band.height))
    wide.paste(band, (EXTRA - 60, 0), mask)
    high = round(wide.width * 500 / 1024)
    img = wide.crop((0, TOP, wide.width, TOP + high)).resize((1024 * K, 500 * K), Image.LANCZOS)
    # A little shade under the name keeps it easy to read on the grain.
    shade = Image.new("L", img.size, 0)
    ImageDraw.Draw(shade).ellipse([-260 * K, 40 * K, 440 * K, 460 * K], fill=120)
    img.paste(Image.new("RGB", img.size, "#2A1E17"), (0, 0), shade.filter(ImageFilter.GaussianBlur(70 * K)))
    d = ImageDraw.Draw(img)
    title = face("Lora-Variable.ttf", 74, 700)
    for i, line in enumerate(("Cribbage", "Table")):
        d.text((46 * K, (170 + i * 84) * K), line, font=title, fill="#FFFBF2", anchor="lm")
    d.rounded_rectangle([50 * K, 306 * K, 120 * K, 312 * K], 3 * K, fill="#E8B04A")
    d.text((49 * K, 344 * K), "Was that the right throw?", font=face("Nunito-Variable.ttf", 25, 700), fill="#F3E6D3", anchor="lm")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    img.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
    print("wrote", OUT.relative_to(ROOT), OUT.stat().st_size)


if __name__ == "__main__":
    main()
