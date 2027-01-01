"""Google Play header: the rendered scene with the name in the game's own font.

Usage: python3 games/box-forecast/dev/feature.py <scene.png>   (scene: render_art.gd -- play scene.png 2048 1000)
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
FONTS = ROOT / "games/box-forecast/fonts"


def font(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px)
    f.set_variation_by_axes([weight if a["name"] in (b"Weight", "Weight") else a["default"] for a in f.get_variation_axes()])
    return f


art = Image.open(sys.argv[1]).convert("RGBA").resize((2048, 1000), Image.LANCZOS)
words = [((92, 290), "Box", font("Bitter-Variable.ttf", 196, 850), "#FFF8E8"), ((92, 470), "Forecast", font("Bitter-Variable.ttf", 196, 850), "#FFF8E8"),
         ((98, 716), "Shut the Box with honest odds", font("SofiaSans-Variable.ttf", 62, 750), "#FFF8E8")]
shade = Image.new("RGBA", art.size, (0, 0, 0, 0))
for at, text, f, _ in words:
    ImageDraw.Draw(shade).text((at[0] + 4, at[1] + 10), text, font=f, fill=(8, 20, 32, 235), stroke_width=10, stroke_fill=(8, 20, 32, 150))
art.alpha_composite(shade.filter(ImageFilter.GaussianBlur(16)))
for at, text, f, ink in words:
    ImageDraw.Draw(art).text(at, text, font=f, fill=ink)
art.convert("RGB").resize((1024, 500), Image.LANCZOS).save(ROOT / "store/assets/box-forecast/v1/play-feature-1024x500.png")
