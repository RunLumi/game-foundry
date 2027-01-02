"""Chalk Sixty-Six: the icon, drawn here from the game's own tokens (scripts/chalk.gd).

A school slate in its beech frame with brass corners, "66" chalked on it in the game's chalk
hand (Caveat, SIL OFL, fonts/), a chalk stroke under it and one red-chalk heart. Nothing is
copied from anywhere.

Writes icon.png (1024, no alpha), icon_fg.png and icon_bg.png (432, Android adaptive layers).
Usage: python art/make_icon.py        (needs Pillow)
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

GAME = Path(__file__).resolve().parents[1]
SLATE = (36, 49, 45)
SLATE_DEEP = (24, 33, 30)
CHALK = (245, 242, 233)
RED_CHALK = (244, 163, 150)
BRASS = (224, 188, 104)
FRAME = (138, 90, 51)
FRAME_LIGHT = (176, 122, 74)
FRAME_DARK = (96, 60, 32)
S = 4  # supersampling


def chalk_font(px: int) -> ImageFont.FreeTypeFont:
    font = ImageFont.truetype(str(GAME / "fonts" / "Caveat-Variable.ttf"), px)
    try:
        font.set_variation_by_axes([700])
    except OSError:
        pass
    return font


def heart(draw: ImageDraw.ImageDraw, cx: float, cy: float, size: float, fill) -> None:
    pts = []
    for i in range(72):
        t = 2 * math.pi * i / 72
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        pts.append((cx + x / 17 * size, cy + (y + 2.5) / 17 * size))
    draw.polygon(pts, fill=fill)


def slate_face(n: int, with_frame: bool) -> Image.Image:
    """The slate, n pixels square (supersampled by the caller)."""
    img = Image.new("RGB", (n, n), FRAME if with_frame else SLATE)
    d = ImageDraw.Draw(img)
    rng = random.Random(66)
    edge = int(n * 0.085) if with_frame else 0
    if with_frame:
        # Wood grain along the frame, lighter on the upper and left sides.
        for _ in range(900):
            y = rng.randrange(n)
            x = rng.randrange(n)
            length = rng.randrange(n // 10, n // 3)
            shade = rng.choice([FRAME_LIGHT, FRAME_DARK, FRAME])
            d.line([(x, y), (x + length, y + rng.randrange(-2, 3))], fill=shade, width=max(1, n // 700))
        d.rectangle([edge, edge, n - edge, n - edge], fill=SLATE)
        d.rectangle([edge, edge, n - edge, n - edge], outline=SLATE_DEEP, width=max(2, n // 180))
    # Wiped-chalk clouds.
    cloud = Image.new("L", (n, n), 0)
    cd = ImageDraw.Draw(cloud)
    for _ in range(26):
        x = rng.randrange(edge, n - edge)
        y = rng.randrange(edge, n - edge)
        r = rng.randrange(n // 9, n // 4)
        cd.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill=rng.randrange(10, 30))
    cloud = cloud.filter(ImageFilter.GaussianBlur(n // 18))
    img.paste(Image.new("RGB", (n, n), CHALK), (0, 0), cloud)
    if with_frame:
        d = ImageDraw.Draw(img)
        d.rectangle([0, 0, n, edge], fill=None)
        for cx, cy in [(edge, edge), (n - edge, edge), (edge, n - edge), (n - edge, n - edge)]:
            r = int(n * 0.03)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=BRASS, outline=FRAME_DARK, width=max(1, n // 300))
    return img


def writing(n: int, scale: float = 1.0) -> Image.Image:
    """The chalk writing on a transparent layer, n pixels square."""
    layer = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    font = chalk_font(int(n * 0.62 * scale))
    text = "66"
    box = d.textbbox((0, 0), text, font=font)
    tw, th = box[2] - box[0], box[3] - box[1]
    x = (n - tw) / 2 - box[0]
    y = n * 0.47 - th / 2 - box[1]
    d.text((x, y), text, font=font, fill=CHALK + (255,))
    # The stroke under the number, and the red-chalk heart at its end.
    y2 = n * 0.47 + th / 2 + n * 0.055 * scale
    d.line([(n / 2 - tw * 0.52, y2 + n * 0.012), (n / 2 + tw * 0.30, y2)], fill=CHALK + (255,), width=int(n * 0.022 * scale))
    heart(d, n / 2 + tw * 0.44, y2 - n * 0.004, n * 0.055 * scale, RED_CHALK + (255,))
    # Chalk is not solid: take a little out of it.
    rng = random.Random(7)
    grit = Image.new("L", (n // 2, n // 2), 255)
    gp = grit.load()
    for yy in range(n // 2):
        for xx in range(n // 2):
            if rng.random() < 0.07:
                gp[xx, yy] = rng.randrange(120, 215)
    grit = grit.resize((n, n), Image.BILINEAR)
    a = layer.split()[3]
    a = Image.composite(a, a.point(lambda v: int(v * 0.72)), grit.point(lambda v: 255 if v == 255 else 0))
    layer.putalpha(a)
    return layer


def main() -> None:
    n = 1024 * S
    icon = slate_face(n, True).convert("RGBA")
    icon.alpha_composite(writing(n))
    icon.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(GAME / "icon.png")
    m = 432 * S
    slate_face(m, False).resize((432, 432), Image.LANCZOS).save(GAME / "icon_bg.png")
    # Android masks the layers to a circle or squircle: the writing keeps to the middle two thirds.
    writing(m, 0.62).resize((432, 432), Image.LANCZOS).save(GAME / "icon_fg.png")
    print("wrote icon.png, icon_bg.png, icon_fg.png")


if __name__ == "__main__":
    main()
