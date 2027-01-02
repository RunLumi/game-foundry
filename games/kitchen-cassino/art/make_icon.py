"""Draw the app icon: a wooden clothes peg holding two cards on the green checked oilcloth.

Writes, beside project.godot, icon.png (1024 square, no alpha), icon_bg.png (the cloth, for
the Android adaptive background) and icon_fg.png (the peg and cards on nothing, kept inside
the adaptive safe zone). The two cards are the ten of diamonds and the two of spades.

Usage (needs Pillow): python art/make_icon.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

GAME = Path(__file__).resolve().parents[1]
SIZE = 1024
K = 3  # drawn this much larger, then reduced, for smooth edges

CLOTH = (0x2F, 0x52, 0x4B)
CHECK = (0x37, 0x60, 0x5A)
PAPER = (0xFA, 0xF4, 0xE6)
CARD = (0xFF, 0xFD, 0xF7)
INK = (0x1F, 0x2A, 0x2B)
RED = (0xA8, 0x33, 0x2A)
BEECH = (0xD9, 0xA9, 0x68)
EDGE = (0x8C, 0x5F, 0x2C)
BUTTER = (0xF2, 0xD1, 0x6B)


def mix(a, b, t):
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def cloth() -> Image.Image:
    side = SIZE * K
    img = Image.new("RGB", (side, side), CLOTH)
    d = ImageDraw.Draw(img)
    tile = side // 5
    half = tile // 2
    for ix in range(-1, 11):
        for iy in range(-1, 11):
            across, down = ix % 2 == 0, iy % 2 == 0
            col = CHECK if across and down else (mix(CLOTH, CHECK, 0.5) if across or down else CLOTH)
            d.rectangle([ix * half, iy * half, (ix + 1) * half, (iy + 1) * half], fill=col)
    for i in range(0, 11, 2):
        at = i * half + half // 2
        d.line([(at, 0), (at, side)], fill=mix(CHECK, PAPER, 0.12), width=K * 3)
        d.line([(0, at), (side, at)], fill=mix(CHECK, PAPER, 0.12), width=K * 3)
    rng = random.Random(41)
    for _ in range(26000):
        x, y = rng.randrange(side), rng.randrange(side)
        base = img.getpixel((x, y))
        shade = mix(base, PAPER if rng.random() > 0.5 else INK, 0.09)
        d.ellipse([x, y, x + K * 2, y + K * 2], fill=shade)
    # Light falls on the middle of the table.
    glow = Image.new("L", (side, side), 0)
    ImageDraw.Draw(glow).ellipse([side * 0.05, side * 0.0, side * 0.95, side * 0.92], fill=46)
    glow = glow.filter(ImageFilter.GaussianBlur(side // 9))
    return Image.composite(Image.new("RGB", (side, side), mix(CHECK, PAPER, 0.35)), img, glow)


def suit_points(suit: str, cx: float, cy: float, h: float):
    r = h / 2.0
    if suit == "D":
        tips = [(0, -r), (r * 0.76, 0), (0, r), (-r * 0.76, 0)]
        pts = []
        for i in range(4):
            ax, ay = tips[i]
            bx, by = tips[(i + 1) % 4]
            mx, my = (ax + bx) * 0.42, (ay + by) * 0.42
            for k in range(8):
                t = k / 8.0
                pts.append((cx + (1 - t) ** 2 * ax + 2 * (1 - t) * t * mx + t * t * bx,
                            cy + (1 - t) ** 2 * ay + 2 * (1 - t) * t * my + t * t * by))
        return [pts]
    heart = []
    for i in range(60):
        t = math.tau * i / 60
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        heart.append((x * r * 0.94 / 14.6, (y + 2.5) * r * 0.94 / 14.6))
    spade = [(cx + x, cy + y - 0.1 * r) for x, y in heart]
    stem = [(cx - 0.08 * r, cy + 0.12 * r), (cx + 0.08 * r, cy + 0.12 * r), (cx + 0.4 * r, cy + r), (cx - 0.4 * r, cy + r)]
    return [spade, stem]


def card(rank: str, suit: str, w: int, h: int) -> Image.Image:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=w // 10, fill=CARD, outline=(150, 140, 120), width=K * 3)
    col = RED if suit == "D" else INK
    font = ImageFont.truetype(str(GAME / "fonts" / "Bitter-Variable.ttf"), int(w * 0.24))
    font.set_variation_by_name("Bold")

    def index(layer: ImageDraw.ImageDraw) -> None:
        box = layer.textbbox((0, 0), rank, font=font)
        cx = w * 0.18
        layer.text((cx - (box[2] - box[0]) / 2 - box[0], h * 0.035), rank, font=font, fill=col)
        for pts in suit_points(suit, cx, h * 0.25, w * 0.15):
            layer.polygon(pts, fill=col)

    index(d)
    corner = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    index(ImageDraw.Draw(corner))
    img.alpha_composite(corner.rotate(180))
    if rank == "10":
        places = [(0, 0), (1, 0), (0.5, 0.167), (0, 0.333), (1, 0.333), (0, 0.667), (1, 0.667), (0.5, 0.833), (0, 1), (1, 1)]
        pip = w * 0.15
    else:
        places = [(0.5, 0.06), (0.5, 0.94)]
        pip = w * 0.3
    for px, py in places:
        x, y = w * (0.37 + 0.26 * px), h * (0.17 + 0.66 * py)
        for pts in suit_points(suit, x, y, pip):
            if py > 0.55:
                pts = [(2 * x - a, 2 * y - b) for a, b in pts]
            d.polygon(pts, fill=col)
    return img


def peg(w: int, h: int) -> Image.Image:
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    outline = [(0.24, 0.0), (0.76, 0.0), (0.86, 0.05), (0.86, 0.55), (0.75, 0.62), (0.86, 0.74), (0.74, 0.995),
               (0.26, 0.995), (0.14, 0.74), (0.25, 0.62), (0.14, 0.55), (0.14, 0.05)]
    pts = [(x * w, y * h) for x, y in outline]
    d.polygon(pts, fill=BEECH)
    d.line([(0.26 * w, 0.04 * h), (0.23 * w, 0.3 * h), (0.25 * w, 0.52 * h)], fill=(0xEB, 0xC7, 0x8E), width=int(w * 0.06), joint="curve")
    for a, b, c in [((0.68, 0.04), (0.62, 0.26), (0.72, 0.52)), ((0.4, 0.1), (0.46, 0.3), (0.38, 0.5)), ((0.4, 0.74), (0.34, 0.86), (0.36, 0.97))]:
        d.line([(a[0] * w, a[1] * h), (b[0] * w, b[1] * h), (c[0] * w, c[1] * h)], fill=mix(BEECH, EDGE, 0.55), width=int(w * 0.018), joint="curve")
    d.line(pts + [pts[0]], fill=EDGE, width=int(w * 0.035), joint="curve")
    d.line([(0.5 * w, 0.74 * h), (0.5 * w, h)], fill=EDGE, width=int(w * 0.05))
    for i in range(3):
        y = 0.585 + i * 0.045
        d.line([(0.03 * w, y * h), (0.97 * w, (y + 0.028) * h)], fill=(0x5D, 0x65, 0x6B), width=int(w * 0.1))
        d.line([(0.07 * w, (y - 0.004) * h), (0.93 * w, (y + 0.022) * h)], fill=(0xC7, 0xCD, 0xD1), width=int(w * 0.034))
    return img


def paste(base: Image.Image, part: Image.Image, cx: float, cy: float, angle: float, shadow: bool = True) -> None:
    turned = part.rotate(angle, expand=True, resample=Image.BICUBIC)
    at = (round(cx - turned.width / 2), round(cy - turned.height / 2))
    if shadow:
        soft = Image.new("RGBA", base.size, (0, 0, 0, 0))
        dark = Image.new("RGBA", turned.size, (0, 0, 0, 115))
        soft.paste(dark, (at[0] + 14 * K, at[1] + 20 * K), turned.getchannel("A"))
        base.alpha_composite(soft.filter(ImageFilter.GaussianBlur(12 * K)))
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    layer.paste(turned, at)
    base.alpha_composite(layer)


def things(scale: float) -> Image.Image:
    side = SIZE * K
    layer = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    cw, ch = int(500 * K * scale), int(700 * K * scale)
    mid = side / 2
    paste(layer, card("2", "S", cw, ch), mid + 160 * K * scale, mid + 104 * K * scale, -11)
    paste(layer, card("10", "D", cw, ch), mid - 138 * K * scale, mid + 100 * K * scale, 9)
    paste(layer, peg(int(208 * K * scale), int(520 * K * scale)), mid + 14 * K * scale, mid - 214 * K * scale, -4)
    return layer


def save(img: Image.Image, name: str) -> None:
    img.resize((SIZE, SIZE), Image.LANCZOS).save(GAME / name, optimize=True)
    print(name)


def main() -> None:
    ground = cloth()
    icon = ground.convert("RGBA")
    icon.alpha_composite(things(1.0))
    save(icon.convert("RGB"), "icon.png")
    save(ground, "icon_bg.png")
    save(things(0.68), "icon_fg.png")


if __name__ == "__main__":
    main()
