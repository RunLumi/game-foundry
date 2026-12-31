"""Cuts the three portraits into round pictures and presses the two table pictures small.
Usage: python3 games/this-big/art/cut.py   (needs Pillow)"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
OUT = ROOT / "games/this-big/assets"
ART = ROOT / "store/assets/this-big/concepts"

for who in ("maud", "olaf", "rita"):
    if (ART / f"{who}.png").exists():
        im = Image.open(ART / f"{who}.png").convert("RGB")
        side = min(im.size)
        im = im.crop(((im.width - side) // 2, (im.height - side) // 2, (im.width + side) // 2, (im.height + side) // 2)).resize((640, 640), Image.LANCZOS)
        mask = Image.new("L", (640, 640), 0)
        ImageDraw.Draw(mask).ellipse((4, 4, 635, 635), fill=255)
        im.putalpha(mask.filter(ImageFilter.GaussianBlur(1.5)))
        im.resize((192, 192), Image.LANCZOS).save(OUT / f"{who}.png")
for look in ("day", "dusk"):
    if (ART / f"table-{look}.png").exists():
        Image.open(ART / f"table-{look}.png").convert("RGB").save(OUT / f"table-{look}.jpg", quality=84)
