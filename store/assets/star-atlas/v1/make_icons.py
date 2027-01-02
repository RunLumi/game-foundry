#!/usr/bin/env python3
"""The icon of both stores: a queen on one painted square, its neighbours met by the dark borders of the board.

Usage: python3 make_icons.py   (reads ../concepts/icon-c.png)
Writes play-icon-512.png here and icon_android.png, icon_fg.png, icon_bg.png and icon_mono.png of the game, and for the iPhone
icon-1024.png here and icon.png of the game (the owner chose the queen for both stores on 2027-01-02)."""
from pathlib import Path

from PIL import Image, ImageDraw, ImageOps

HERE = Path(__file__).resolve().parent
GAME = HERE.parents[3] / "games" / "star-atlas"
SHOWN = 0.90  # the share of the painting an icon shows, across
LAYER, MASK = 432, 288  # an adaptive layer, and the middle of it that a launcher shows


def square(art: Image.Image, share: float) -> Image.Image:
    cut = round(art.width * (1 - share) / 2)
    return art.crop((cut, cut, art.width - cut, art.height - cut))


def layer(art: Image.Image) -> Image.Image:
    """The painting so large that the launcher's middle shows the same part as the store icon; mirrored outwards."""
    side = round(MASK / SHOWN)
    small = art.resize((side, side), Image.LANCZOS)
    pad = (LAYER - side) // 2 + 1
    wide = Image.new("RGB", (side * 3, side * 3))
    for row in range(3):
        for column in range(3):
            tile = ImageOps.mirror(small) if column != 1 else small
            wide.paste(ImageOps.flip(tile) if row != 1 else tile, (column * side, row * side))
    at = side - pad
    return wide.crop((at, at, at + LAYER, at + LAYER))


def crown() -> Image.Image:
    """The one-color crown for themed icons (Android 13 and later), which would show the engine's robot without it."""
    k = 4
    shape = Image.new("L", (LAYER * k, LAYER * k))
    draw = ImageDraw.Draw(shape)
    at = lambda x, y: (x * k, y * k)
    draw.polygon([at(*p) for p in ((140, 178), (186, 222), (216, 158), (246, 222), (292, 178), (276, 252), (156, 252))], fill=255)
    draw.rounded_rectangle((*at(156, 262), *at(276, 284)), 8 * k, fill=255)
    for x, y in ((138, 166), (216, 142), (294, 166)):
        draw.ellipse((*at(x - 15, y - 15), *at(x + 15, y + 15)), fill=255)
    white = Image.new("RGBA", (LAYER, LAYER), (255, 255, 255, 0))
    white.putalpha(shape.resize((LAYER, LAYER), Image.LANCZOS))
    return white


def main() -> None:
    art = Image.open(HERE.parent / "concepts" / "icon-c.png").convert("RGB")
    icon = square(art, SHOWN)
    icon.resize((512, 512), Image.LANCZOS).save(HERE / "play-icon-512.png", optimize=True)
    for path in (HERE / "icon-1024.png", GAME / "icon.png"):
        icon.resize((1024, 1024), Image.LANCZOS).save(path, optimize=True)
    icon.resize((192, 192), Image.LANCZOS).save(GAME / "icon_android.png", optimize=True)
    layer(art).save(GAME / "icon_bg.png", optimize=True)
    crown().save(GAME / "icon_mono.png", optimize=True)
    Image.new("RGBA", (LAYER, LAYER), (0, 0, 0, 0)).save(GAME / "icon_fg.png", optimize=True)


if __name__ == "__main__":
    main()
