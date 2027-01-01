"""The Google Play feature graphic (1024 x 500): the scene "feature" of art/scenes.h with the name of the game on it.
Run after tools/brand/brand_kit.py, which writes a plainer one to the same place. Usage: python3 art/feature.py"""
import subprocess
import sys
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[1]
OUT = GAME.parents[1] / "store/assets/pumpkin-cellar/v1/play-feature-1024x500.png"
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([sys.executable, str(GAME / "art/paint.py"), "scene", "feature", "2048", "1000", f"{tmp}/f.png", "2"], check=True)
    art = Image.open(f"{tmp}/f.png").convert("RGB")
shade = Image.linear_gradient("L").rotate(90).resize(art.size).point(lambda v: max(0, 205 - round(v * 1.75)))
art = Image.composite(Image.new("RGB", art.size, "#12241A"), art, shade)
draw = ImageDraw.Draw(art)


def face(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(GAME / "fonts" / name), px)
    font.set_variation_by_axes([weight] + [a["default"] for a in font.get_variation_axes()[1:]])
    return font


title = face("Alegreya-Variable.ttf", 232, 900)
for line, y in (("Pumpkin", 226), ("Cellar", 430)):
    draw.text((124, y), line, font=title, fill="#FFF1D6")
draw.text((130, 704), "Push puzzles with a badger", font=face("Commissioner-Variable.ttf", 54, 650), fill="#F4D9A4")
art.resize((1024, 500), Image.LANCZOS).save(OUT, optimize=True)
