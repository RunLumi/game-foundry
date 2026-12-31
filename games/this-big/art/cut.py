"""Cuts the three portraits into round pictures and presses the two table pictures small.
Usage: python3 games/this-big/art/cut.py   (needs Pillow)"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "games/this-big/assets"
ART = ROOT / "store/assets/this-big/concepts"

for who in ("maud", "olaf", "rita"):
    im = Image.open(ART / f"{who}.png").convert("RGB")
    side = min(im.size)
    im = im.crop(((im.width - side) // 2, (im.height - side) // 2, (im.width + side) // 2, (im.height + side) // 2)).resize((640, 640), Image.LANCZOS)
    mask = Image.new("L", (640, 640), 0)
    ImageDraw.Draw(mask).ellipse((4, 4, 635, 635), fill=255)
    im.putalpha(mask.filter(ImageFilter.GaussianBlur(1.5)))
    im.resize((192, 192), Image.LANCZOS).save(OUT / f"{who}.png")
day = Image.open(ART / "table-day.png")
day.convert("RGB").save(OUT / "table-day.jpg", quality=84)
night = ImageOps.colorize(ImageOps.autocontrast(day.convert("L"), cutoff=1), "#112823", "#1E423B")
night.save(OUT / "table-dusk.jpg", quality=84)
