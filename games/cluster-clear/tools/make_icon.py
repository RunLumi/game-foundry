"""Draw the icon of Cluster Clear (our own drawing, no outside art).

Three pieces of sea glass that touch, each with its mark, on wet slate: the group the player is
about to collect. Writes icon.png, icon_fg.png and icon_bg.png into the game folder.
Run from the repository root: python games/cluster-clear/tools/make_icon.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parents[1]
SIZE = 1024
SS = 3

SLATE = (31, 58, 67)
SLATE_LIGHT = (44, 78, 89)
SUN = (255, 210, 94)
INK = (16, 38, 45)
AQUA = (125, 214, 202)
AMBER = (240, 176, 76)
GREEN = (140, 196, 111)


def outline(cx: float, cy: float, r: float, variant: int) -> list[tuple[float, float]]:
    """The uneven pebble of the game (scripts/glass.gd), in pixels."""
    pts = []
    for i in range(11):
        wobble = 0.9 + 0.1 * math.sin(variant * 1.7 + i * 2.9) + 0.04 * math.sin((variant + i) * 4.3)
        a = math.tau * i / 11 + 0.35 * math.sin(variant)
        pts.append((cx + math.cos(a) * r * wobble, cy + math.sin(a) * r * wobble))
    for _ in range(3):
        soft = []
        for i, a in enumerate(pts):
            b = pts[(i + 1) % len(pts)]
            soft.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
            soft.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        pts = soft
    return pts


def darker(c: tuple[int, int, int], k: float) -> tuple[int, int, int]:
    return tuple(int(v * (1 - k)) for v in c)


def background(side: int) -> Image.Image:
    img = Image.new("RGB", (side, side), SLATE)
    draw = ImageDraw.Draw(img)
    rng = random.Random(144)
    for _ in range(420):
        x, y = rng.randrange(side), rng.randrange(side)
        r = rng.choice([2, 3, 3, 4, 6]) * SS
        draw.ellipse([x - r, y - r, x + r, y + r], fill=SLATE_LIGHT)
    return img.filter(ImageFilter.GaussianBlur(SS * 1.5))


def piece(img: Image.Image, cx: float, cy: float, r: float, color, mark: str, variant: int) -> None:
    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).polygon(outline(cx, cy, r * 1.14, variant), fill=SUN + (255,))
    img.alpha_composite(glow)
    shadow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).polygon(outline(cx, cy + r * 0.1, r, variant), fill=(0, 0, 0, 120))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(r * 0.07)))
    draw = ImageDraw.Draw(img)
    draw.polygon(outline(cx, cy, r, variant), fill=darker(color, 0.25))
    draw.polygon(outline(cx - r * 0.05, cy - r * 0.07, r * 0.9, variant), fill=color)
    shine = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(shine).polygon(outline(cx - r * 0.34, cy - r * 0.38, r * 0.27, variant + 3), fill=(255, 255, 255, 110))
    img.alpha_composite(shine.filter(ImageFilter.GaussianBlur(r * 0.03)))
    draw = ImageDraw.Draw(img)
    s = r * 0.47
    w = int(s * 0.34)
    if mark == "ring":
        draw.ellipse([cx - s * 0.95, cy - s * 0.95, cx + s * 0.95, cy + s * 0.95], outline=INK, width=w)
    elif mark == "triangle":
        draw.polygon([(cx, cy - s * 0.95), (cx + s * 0.95, cy + s * 0.68), (cx - s * 0.95, cy + s * 0.68)], fill=INK)
    else:
        draw.rounded_rectangle([cx - s * 0.7, cy - s * 0.7, cx + s * 0.7, cy + s * 0.7], radius=s * 0.12, fill=INK)


def pieces(side: int, scale: float) -> Image.Image:
    img = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    mid = side / 2
    u = side * scale
    piece(img, mid - u * 0.18, mid + u * 0.15, u * 0.2, AQUA, "ring", 5)
    piece(img, mid + u * 0.2, mid + u * 0.14, u * 0.2, AQUA, "ring", 9)
    piece(img, mid + u * 0.0, mid - u * 0.2, u * 0.2, AQUA, "ring", 2)
    return img


def main() -> None:
    big = SIZE * SS
    icon = background(big).convert("RGBA")
    icon.alpha_composite(pieces(big, 1.02))
    icon.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(HERE / "icon.png")
    background(big).resize((432, 432), Image.LANCZOS).save(HERE / "icon_bg.png")
    pieces(big, 0.74).resize((432, 432), Image.LANCZOS).save(HERE / "icon_fg.png")
    print("wrote icon.png, icon_fg.png, icon_bg.png")


if __name__ == "__main__":
    main()
