"""Google Play header: the lit sailboat on the right, the name on the dark wall on its left.
Usage: python3 make_feature.py"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[3] / "games" / "one-path" / "fonts"
W, H = 1024, 500
art = Image.open(HERE.parent / "concepts" / "play-a.png").convert("RGB")
scale = W / art.width
art = art.resize((W, round(art.height * scale)), Image.LANCZOS)
top = (art.height - H) // 2 - 10
canvas = art.crop((0, top, W, top + H))
draw = ImageDraw.Draw(canvas)
name = ImageFont.truetype(str(FONTS / "Comfortaa-Variable.ttf"), 86)
name.set_variation_by_axes([700])
line = ImageFont.truetype(str(FONTS / "Manrope-Variable.ttf"), 31)
line.set_variation_by_axes([600])
draw.text((52, 132), "One Path", font=name, fill="#FFF6E3")
draw.rounded_rectangle((56, 252, 132, 258), 3, fill="#FFC45E")
draw.text((54, 282), "Light the sign", font=line, fill="#D3E3E3")
draw.text((54, 324), "with one line.", font=line, fill="#D3E3E3")
canvas.save(HERE / "play-feature-1024x500.png", optimize=True)
