"""Cuts the twelve court figures out of the three sheets and packs them into assets/courts.png.

The sheets (art/src/*.jpg) were made for this game with Codex image generation on 2027-01-01; the prompts are in
art/README.md. The game draws each figure twice, the second time upside down, as on a printed card.
Usage: python3 art/courts.py
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
CELL = (330, 290)
CUT = (365, 321)
# sheet: top of the cut, and the middle of each figure
SHEETS = {"jacks": (172, [186, 572, 940, 1330]), "queens": (190, [194, 578, 962, 1342]), "kings": (138, [200, 582, 958, 1342])}


def figure(sheet: Image.Image, mid: int, top: int) -> Image.Image:
    left = max(0, min(sheet.width - CUT[0], mid - CUT[0] // 2))
    part = sheet.crop((left, top, left + CUT[0], top + CUT[1])).convert("RGB")
    # The paper around the figure becomes clear: everything cream that touches the upper edge or the sides.
    wide = Image.new("RGB", (part.width + 2, part.height + 1), part.getpixel((3, 3)))
    wide.paste(part, (1, 1))
    mark = (255, 0, 255)
    for x, y in [(0, 0), (wide.width - 1, 0)]:
        ImageDraw.floodfill(wide, (x, y), mark, thresh=42)
    diff = ImageChops.difference(wide, Image.new("RGB", wide.size, mark)).convert("L")
    alpha = diff.point(lambda v: 0 if v == 0 else 255).crop((1, 1, part.width + 1, part.height + 1))
    part.putalpha(alpha.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8)))
    return part.resize(CELL, Image.LANCZOS)


def main() -> None:
    atlas = Image.new("RGBA", (CELL[0] * 4, CELL[1] * 3), (0, 0, 0, 0))
    for row, (name, (top, mids)) in enumerate(SHEETS.items()):
        sheet = Image.open(HERE / "src" / f"{name}.jpg")
        for col, mid in enumerate(mids):
            atlas.paste(figure(sheet, mid, top), (col * CELL[0], row * CELL[1]))
    atlas.quantize(160, method=Image.Quantize.FASTOCTREE).save(HERE.parent / "assets" / "courts.png", optimize=True)


if __name__ == "__main__":
    main()
