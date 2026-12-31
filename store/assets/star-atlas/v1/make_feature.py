"""Google Play header: the whole board on the right, the name in the calm sky on its left.
Usage: python3 make_feature.py"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[3] / "games" / "star-atlas" / "fonts"
W, H = 1024, 500
art = Image.open(HERE.parent / "concepts" / "play-a.png").convert("RGB")
right = art.crop((470, 0, 1536, 1024)).resize((round(1066 * H / 1024), H), Image.LANCZOS)
left = W - right.width
canvas = Image.new("RGB", (W, H))
sky = right.crop((0, 0, 6, H)).resize((1, H)).filter(ImageFilter.GaussianBlur(6))
canvas.paste(sky.resize((W, H)), (0, 0))  # the sky at the edge of the art goes on to the left
fade = Image.new("L", right.size, 255)
for x in range(60):
    fade.paste(round(255 * x / 60), (x, 0, x + 1, H))
canvas.paste(right, (left, 0), fade)
draw = ImageDraw.Draw(canvas)
name = ImageFont.truetype(str(FONTS / "PlayfairDisplay-Variable.ttf"), 84)
name.set_variation_by_axes([800])
line = ImageFont.truetype(str(FONTS / "Commissioner-Variable.ttf"), 31)
line.set_variation_by_axes([600, 0, 0, 0][: len(line.get_variation_axes())])
draw.text((52, 122), "Star Atlas", font=name, fill="#FFF6E0")
draw.rounded_rectangle((56, 250, 132, 256), 3, fill="#F5D27A")
draw.text((54, 280), "The Queens puzzle.", font=line, fill="#D5DBF2")
draw.text((54, 322), "Never a guess.", font=line, fill="#D5DBF2")
canvas.save(HERE / "play-feature-1024x500.png", optimize=True)
