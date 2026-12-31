#!/usr/bin/env python3
"""Android icon layers. Launchers show the middle two thirds, so the picture is set at 300 of 432
pixels and the ground round it is its own mirrored edge, blurred outwards; the front layer is empty.
Run after tools/brand/brand_kit.py, which overwrites both."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "games/lemon-court"
SIZE, ART = 432, 300
EDGE = (SIZE - ART) // 2

art = Image.open(ROOT / "store/assets/lemon-court/concepts/icon-a.png").convert("RGB").resize((ART, ART), Image.LANCZOS)
ground = Image.new("RGB", (SIZE, SIZE))
rim = art.crop((0, 0, 14, 14)).resize((1, 1), Image.BOX).getpixel((0, 0))
ground.paste(rim, (0, 0, SIZE, SIZE))
for box, at in (((0, 0, ART, 10), (EDGE, EDGE - 10)), ((0, ART - 10, ART, ART), (EDGE, EDGE + ART))):
    ground.paste(ImageOps.flip(art.crop(box)).resize((ART, EDGE)), (EDGE, 0 if at[1] < EDGE else EDGE + ART))
for box, x in (((0, 0, 10, ART), 0), ((ART - 10, 0, ART, ART), EDGE + ART)):
    ground.paste(ImageOps.mirror(art.crop(box)).resize((EDGE, ART)), (x, EDGE))
ground = ground.filter(ImageFilter.GaussianBlur(22))
mask = Image.new("L", (ART, ART), 0)
ImageDraw.Draw(mask).rectangle([4, 4, ART - 5, ART - 5], fill=255)  # launchers cut inside this square
ground.paste(art, (EDGE, EDGE), mask.filter(ImageFilter.GaussianBlur(3)))
ground.save(GAME / "icon_bg.png")
Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0)).save(GAME / "icon_fg.png")
