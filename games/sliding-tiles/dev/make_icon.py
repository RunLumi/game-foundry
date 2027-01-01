#!/usr/bin/env python3
"""The fox icon: one marquetry picture cut into four tiles, the last one still on its way in.

Usage: python3 games/sliding-tiles/dev/make_icon.py <fox painting, square png>
Writes store/assets/sliding-tiles/v1/{icon-1024,play-icon-512}.png and the Android launcher pictures icon_fg.png,
icon_bg.png and icon_android.png of the game. icon.png, the icon of the live iPhone app, is left alone: the owner decides about it."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

GAME = Path(__file__).resolve().parents[1]
STORE = GAME.parents[1] / "store/assets/sliding-tiles/v1"
SIDE, K = 1024, 2
WELL, SEAM, OFF = (34, 17, 11), 0.011, 0.055


def rounded(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size[0] - 1, size[1] - 1], radius, fill=255)
    return mask


def board(art: Image.Image, side: int) -> Image.Image:
    """Three tiles in place and the fourth a little outside; transparent around."""
    s = side * K
    whole = round(s / (1 + OFF))  # leaves room for the tile that is still outside
    art = art.resize((whole, whole), Image.LANCZOS)
    out = Image.new("RGBA", (s, s))
    half, gap = whole // 2, round(s * SEAM)
    for i in range(4):
        x, y = i % 2 * half, i // 2 * half
        tile = art.crop((x + gap, y + gap, x + half - gap, y + half - gap))
        mask = rounded(tile.size, round(s * 0.05))
        shift = round(whole * OFF) if i == 3 else 0
        at = (x + gap + shift, y + gap + shift)
        shade = Image.new("RGBA", (s, s))
        shade.paste((0, 0, 0, 190), (at[0], at[1] + round(s * 0.012)), mask)
        out = Image.alpha_composite(out, shade.filter(ImageFilter.GaussianBlur(s * 0.012)))
        edge = Image.new("RGBA", tile.size)
        draw = ImageDraw.Draw(edge)
        w = max(2, round(s * 0.005))
        draw.rounded_rectangle([0, 0, tile.width - 1, tile.height - 1], round(s * 0.05), outline=(255, 244, 220, 120), width=w)
        tile = Image.alpha_composite(tile.convert("RGBA"), edge)
        out.paste(tile, at, mask)
    return out.resize((side, side), Image.LANCZOS)


def main(path: str) -> None:
    art = Image.open(path).convert("RGB")
    STORE.mkdir(parents=True, exist_ok=True)
    icon = Image.new("RGBA", (SIDE, SIDE), WELL + (255,))
    inner = round(SIDE * 0.95)
    icon.alpha_composite(board(art, inner), ((SIDE - inner) // 2,) * 2)
    icon.convert("RGB").save(STORE / "icon-1024.png")
    icon.convert("RGB").resize((512, 512), Image.LANCZOS).save(STORE / "play-icon-512.png")
    icon.convert("RGB").resize((192, 192), Image.LANCZOS).save(GAME / "icon_android.png")
    for name in ("icon_fg", "icon_bg"):
        size = Image.open(GAME / f"{name}.png").size[0]
        layer = Image.new("RGBA", (size, size), (15, 70, 80, 255) if name == "icon_bg" else (0, 0, 0, 0))
        if name == "icon_fg":  # a round mask shows the middle two thirds
            part = round(size * 0.5)
            layer.alpha_composite(board(art, part), ((size - part) // 2 + round(size * 0.006),) * 2)
        layer.save(GAME / f"{name}.png")


if __name__ == "__main__":
    main(sys.argv[1])
