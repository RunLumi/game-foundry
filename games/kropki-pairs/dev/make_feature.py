#!/usr/bin/env python3
"""Google Play header: the words on the left, the bead with the fern on the right.
Run after tools/brand/brand_kit.py, which writes a plainer one: python3 games/kropki-pairs/dev/make_feature.py
"""
import sys
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "brand"))
from brand_kit import BRANDS, wordmark  # noqa: E402

ART = ROOT / "store/assets/kropki-pairs"
W, H = 1024, 500
brand = BRANDS["kropki-pairs"]
art = Image.open(ART / "app-store-banners/source-search.png").convert("RGB").resize((1080, 720), Image.LANCZOS)
at = (250, -128)
out = Image.new("RGB", (W, H))
left = art.crop((0, 0, 40, 720)).resize((at[0] + 60, 720)).filter(ImageFilter.GaussianBlur(24))  # the sea goes on to the left
out.paste(left, (0, at[1]))
seam = Image.linear_gradient("L").rotate(90).resize((60, 720))
mask = Image.new("L", art.size, 255)
mask.paste(seam, (0, 0))
out.paste(art, at, mask)
shade = Image.new("L", (W, H), 0)
for x in range(W):
    shade.paste(int(225 * max(0.0, min(1.0, (600 - x) / 260))), (x, 0, x + 1, H))
out.paste(Image.new("RGB", (W, H), brand["bg"]), (0, 0), shade)
out = out.convert("RGBA")
wordmark(out, brand, 44, 172, 58, 330)
out.convert("RGB").save(ART / "v1/play-feature-1024x500.png", optimize=True)
