#!/usr/bin/env python3
"""Google Play header: the words on the left, the tiles of a real board on the right.
Run after tools/brand/brand_kit.py, which writes a plainer one:
  render_art.gd -- feature <art.png> 2048 1000   (see dev/render_art.gd)
  python3 games/cage-hearth/dev/make_feature.py <art.png>
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "brand"))
from brand_kit import BRANDS, wordmark  # noqa: E402

art = Image.open(sys.argv[1]).convert("RGBA").resize((1024, 500), Image.LANCZOS)
wordmark(art, BRANDS["cage-hearth"], 48, 158, 78, 420)
art.convert("RGB").save(ROOT / "store/assets/cage-hearth/v1/play-feature-1024x500.png", optimize=True)
