"""Google Play header: the solved board of the search art on the right, the name on calm water at the
left. Usage: python3 make_feature.py"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[3] / "games" / "bridge-isles" / "fonts"
W, H, K = 1024, 500, 2
art = Image.open(HERE.parent / "concepts" / "search-a.png").convert("RGB")
part = art.crop((200, 30, 1290, 990))  # the board and the sea close to it
side = H * K * 1.0 / part.height
part = part.resize((round(part.width * side), H * K), Image.LANCZOS)
left = W * K - part.width - 6 * K
sea = Image.new("RGB", (W * K, H * K))
sea.paste(part.crop((0, 0, 8, H * K)).resize((left + 8, H * K)), (0, 0))
sea.paste(part.crop((part.width - 8, 0, part.width, H * K)).resize((W * K - left, H * K)), (left, 0))
sea = sea.filter(ImageFilter.GaussianBlur(40))
mask = Image.new("L", (W * K, H * K), 0)
mask.paste(255, (left + 60, 0, left + part.width - 24, H * K))
mask = mask.filter(ImageFilter.GaussianBlur(22))
board = Image.new("RGB", (W * K, H * K))
board.paste(part, (left, 0))
out = Image.composite(board, sea, mask)
shade = Image.linear_gradient("L").rotate(90, expand=True).resize((W * K, H * K)).point(lambda v: max(0, 120 - v) // 2)
out = Image.composite(Image.new("RGB", out.size, "#063A41"), out, shade)
out = out.resize((W, H), Image.LANCZOS)
draw = ImageDraw.Draw(out)
name = ImageFont.truetype(str(FONTS / "YoungSerif-Regular.ttf"), 100)
line = ImageFont.truetype(str(FONTS / "Commissioner-Variable.ttf"), 30)
line.set_variation_by_axes([600, 0, 0, 0][: len(line.get_variation_axes())])
draw.text((48, 118), "Bridge", font=name, fill="#FFF4DC")
draw.text((48, 218), "Isles", font=name, fill="#FFF4DC")
draw.rounded_rectangle((54, 350, 128, 357), 3, fill="#F4C76F")
draw.text((52, 372), "Hashi puzzles", font=line, fill="#D8F0EB")
out.save(HERE / "play-feature-1024x500.png", optimize=True)
