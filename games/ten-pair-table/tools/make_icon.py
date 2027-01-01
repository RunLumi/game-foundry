"""Draw Ten Pair's Google Play icon and Android launcher layer from the design in tools/store_catalog.

play-icon-512.png   the same picture as the App Store icon, without the thin white outlines that
                    the drawing kit once left at the foot of both tiles
icon_bg.png         the launcher layer, drawn smaller, so that a round launcher mask keeps both tiles whole
icon.png (the live App Store icon) is not touched: the owner decides about that one.

Usage: python3 games/ten-pair-table/tools/make_icon.py
"""
from __future__ import annotations

import sys
import tempfile
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))
from logo_designs import DESIGNS  # noqa: E402
from logo_kit import W, Logo  # noqa: E402

SLUG = "ten-pair-table"
LAUNCHER_SCALE = 0.76  # the outer tile corners then lie inside the 66 % circle every launcher shows


def draw(scale: float, size: int) -> Image.Image:
    top, bottom, paint = DESIGNS[SLUG]
    logo = Logo(top, bottom)
    paint(logo)
    if scale != 1.0:
        side = round(W * scale)
        small = logo.layer.resize((side, side), Image.LANCZOS)
        logo.layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        logo.layer.paste(small, ((W - side) // 2, (W - side) // 2))
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "icon.png"
        logo.save(path)
        return Image.open(path).convert("RGB").resize((size, size), Image.LANCZOS)


if __name__ == "__main__":
    draw(1.0, 512).save(ROOT / "store/assets" / SLUG / "v1/play-icon-512.png", optimize=True)
    draw(LAUNCHER_SCALE, 432).save(ROOT / "games" / SLUG / "icon_bg.png", optimize=True)
