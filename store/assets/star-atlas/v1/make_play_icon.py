#!/usr/bin/env python3
"""The Android icon: a queen on one painted square, its neighbours met by the dark borders of the board.

Usage: python3 make_play_icon.py   (reads ../concepts/icon-c.png)
Writes play-icon-512.png here and icon_android.png, icon_fg.png and icon_bg.png of the game. icon.png and icon-1024.png,
the icon of the live iPhone app, are left alone: the owner decides about them."""
from pathlib import Path

from PIL import Image, ImageOps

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


def main() -> None:
    art = Image.open(HERE.parent / "concepts" / "icon-c.png").convert("RGB")
    icon = square(art, SHOWN)
    icon.resize((512, 512), Image.LANCZOS).save(HERE / "play-icon-512.png", optimize=True)
    icon.resize((192, 192), Image.LANCZOS).save(GAME / "icon_android.png", optimize=True)
    layer(art).save(GAME / "icon_bg.png", optimize=True)
    Image.new("RGBA", (LAYER, LAYER), (0, 0, 0, 0)).save(GAME / "icon_fg.png", optimize=True)


if __name__ == "__main__":
    main()
