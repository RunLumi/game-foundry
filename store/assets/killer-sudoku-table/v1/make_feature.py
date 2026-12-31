"""Google Play header: the rendered table on the right, the name on the calm bench at the left.
Usage: python3 make_feature.py   (after brand_kit.py, which writes a plainer one)"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[3] / "games" / "killer-sudoku-table" / "fonts"
W, H = 1024, 500
art = Image.open(HERE.parent / "concepts" / "play.png").convert("RGB").resize((W, H), Image.LANCZOS)
shade = Image.linear_gradient("L").rotate(90, expand=True).resize((W, H)).point(lambda v: max(0, 150 - v))
out = Image.composite(Image.new("RGB", (W, H), "#0F3A50"), art, shade)
draw = ImageDraw.Draw(out)


def face(name: str, size: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(FONTS / name), size)
    axes = font.get_variation_axes()
    font.set_variation_by_axes([weight if b"eight" in a["name"] else a["default"] for a in axes])
    return font


big, small = face("Literata-Variable.ttf", 72, 700), face("Manrope-Variable.ttf", 26, 700)
draw.text((44, 96), "Killer", font=big, fill="#FFF6E3")
draw.text((44, 174), "Sudoku", font=big, fill="#FFF6E3")
draw.rounded_rectangle((48, 282, 122, 289), 3, fill="#E0AF4A")
draw.text((46, 308), "480 boards", font=small, fill="#DCEBF0")
draw.text((46, 344), "No ads, no timer", font=small, fill="#DCEBF0")
out.save(HERE / "play-feature-1024x500.png", optimize=True)
