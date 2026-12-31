"""Google Play header: the art as it is, the name in the calm sky on its left. Usage: python3 make_feature.py"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[3] / "games" / "akari-evening" / "fonts"
art = Image.open(HERE.parent / "concepts" / "play-b.png").convert("RGB")
art = art.resize((1024, 683), Image.LANCZOS).crop((0, 92, 1024, 592))
draw = ImageDraw.Draw(art)
name = ImageFont.truetype(str(FONTS / "YesevaOne-Regular.ttf"), 84)
line = ImageFont.truetype(str(FONTS / "Commissioner-Variable.ttf"), 27)
line.set_variation_by_axes([600, 0, 0, 0][: len(line.get_variation_axes())])
draw.text((44, 128), "Akari", font=name, fill="#FFF3D6")
draw.text((44, 214), "Evening", font=name, fill="#FFF3D6")
draw.rounded_rectangle((48, 324, 118, 330), 3, fill="#FFD24A")
draw.text((46, 346), "Light Up puzzles", font=line, fill="#C3BAE6")
art.save(HERE / "play-feature-1024x500.png", optimize=True)
