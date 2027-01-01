"""Cuts the twelve court figures out of the three sheets and packs them into assets/courts.png.

The sheets (art/src/*.jpg) were made for this game with Codex image generation on 2027-01-01; the prompts are in
art/README.md. The game draws each figure twice, the second time upside down, as on a printed card.
Usage: python3 art/courts.py
"""
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
CELL = (330, 290)
# sheet: [left, top, width] of each figure's head and shoulders; the height follows from the cell
SHEETS = {
    "jacks": [(30, 42, 400), (455, 46, 400), (890, 82, 400), (1345, 50, 400)],
    "queens": [(20, 125, 400), (440, 140, 400), (885, 140, 400), (1394, 150, 378)],
    "kings": [(10, 90, 400), (430, 105, 400), (872, 75, 400), (1365, 85, 400)],
}


def figure(sheet: Image.Image, left: int, top: int, width: int) -> Image.Image:
    height = round(width * CELL[1] / CELL[0])
    part = sheet.crop((left, top, left + width, top + height)).convert("RGB")
    # The paper around the figure becomes clear: everything cream that touches the upper edge.
    mark = (255, 0, 255)
    wide = Image.new("RGB", (part.width + 2, part.height + 1), part.getpixel((3, 3)))
    wide.paste(part, (1, 1))
    for x in (0, wide.width - 1):
        ImageDraw.floodfill(wide, (x, 0), mark, thresh=42)
    diff = ImageChops.difference(wide, Image.new("RGB", wide.size, mark)).convert("L")
    alpha = diff.point(lambda v: 0 if v == 0 else 255).crop((1, 1, part.width + 1, part.height + 1))
    part.putalpha(alpha.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8)))
    return part.resize(CELL, Image.LANCZOS)


def main() -> None:
    atlas = Image.new("RGBA", (CELL[0] * 4, CELL[1] * 3), (0, 0, 0, 0))
    for row, (name, boxes) in enumerate(SHEETS.items()):
        sheet = Image.open(HERE / "src" / f"{name}.jpg")
        for col, box in enumerate(boxes):
            atlas.paste(figure(sheet, *box), (col * CELL[0], row * CELL[1]))
    atlas.save(HERE.parent / "assets" / "courts.png", optimize=True)


if __name__ == "__main__":
    main()
