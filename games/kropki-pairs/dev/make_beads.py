"""Draws the beads of Kropki Pairs (numpy, Pillow): python3 dev/make_beads.py [SCALE OUT_DIR]

raw_0..2    cloudy amber: something around the bead is not right yet
lit_0..5    clear amber with the light behind it and something old inside
pearl, jet  the two dots
All shapes, noise and inclusions are made here; no picture from anywhere else is used.
"""
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SCALE = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0
OUT = pathlib.Path(sys.argv[2]) if len(sys.argv) > 2 else pathlib.Path(__file__).resolve().parent.parent / "assets" / "beads"
SIDE = int(224 * SCALE)


def rgb(text):
    return np.array([int(text[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def noise(side, cells, seed):
    """Smooth noise between 0 and 1."""
    rng = np.random.default_rng(seed)
    total, weight = np.zeros((side, side)), 0.0
    for k in range(4):
        n = cells * 2 ** k
        small = Image.fromarray((rng.random((n + 3, n + 3)) * 255).astype("uint8"))
        total += np.asarray(small.resize((side, side), Image.BICUBIC), float) / 255 * 0.55 ** k
        weight += 0.55 ** k
    return total / weight


def field(side, power):
    """Coordinates, height and normals of a polished bead that fills 94 % of the picture."""
    y, x = np.mgrid[0:side, 0:side]
    x, y = (x + 0.5) / side * 2 - 1, (y + 0.5) / side * 2 - 1
    x, y = x / 0.94, y / 0.94
    r = (np.abs(x) ** power + np.abs(y) ** power) ** (1 / power)
    h = np.sqrt(np.clip(1 - r ** 2.4, 0, 1))
    slope = np.clip(r, 1e-6, 1) ** 1.9
    length = np.sqrt(x ** 2 + y ** 2) + 1e-9
    nx, ny = x / length * slope, y / length * slope
    nz = np.sqrt(np.clip(1 - nx ** 2 - ny ** 2, 0.02, 1))
    return x, y, r, h, nx, ny, nz


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def shine(nx, ny, nz, direction, sharp):
    d = np.array(direction) / np.linalg.norm(direction)
    return np.clip(nx * d[0] + ny * d[1] + nz * d[2], 0, 1) ** sharp


def save(name, color, r, side):
    alpha = np.clip((1 - r) * side * 0.47 + 0.5, 0, 1)
    data = np.dstack([np.clip(color, 0, 1), alpha])
    Image.fromarray((data * 255 + 0.5).astype("uint8"), "RGBA").save(OUT / (name + ".png"), optimize=True)


def inclusion(kind, side):
    """A mask, 0 to 1, of what the amber holds; it stays at the rim so that the number is clear."""
    big = side * 2
    im = Image.new("L", (big, big), 0)
    d = ImageDraw.Draw(im)
    p = lambda x, y: (big * x, big * y)
    w = max(2, int(big * 0.012))
    if kind == 0:  # a fern
        pts = [(0.17 + 0.05 * np.sin(t * 2.2), 0.80 - 0.56 * t) for t in np.linspace(0, 1, 30)]
        d.line([p(*q) for q in pts], fill=255, width=w)
        for i in range(3, 29, 2):
            x, y = pts[i]
            leaf = 0.085 * (1 - i / 32)
            for s in (-1, 1):
                d.line([p(x, y), p(x + s * leaf, y - leaf * 0.75)], fill=235, width=w)
    elif kind == 1:  # a gnat
        x, y = 0.80, 0.73
        d.ellipse([p(x - 0.022, y - 0.055)[0], p(0, y - 0.055)[1], p(x + 0.022, 0)[0], p(0, y + 0.06)[1]], fill=255)
        d.ellipse([p(x - 0.022, 0)[0], p(0, y - 0.095)[1], p(x + 0.022, 0)[0], p(0, y - 0.05)[1]], fill=255)
        for s in (-1, 1):
            d.ellipse([p(min(x, x + s * 0.11), 0)[0], p(0, y - 0.06)[1], p(max(x, x + s * 0.11), 0)[0], p(0, y - 0.01)[1]], outline=190, width=w // 2 + 1)
            for k in (-0.02, 0.02, 0.05):
                d.line([p(x, y + k), p(x + s * 0.06, y + k + 0.02), p(x + s * 0.085, y + k + 0.065)], fill=220, width=w // 2 + 1)
    elif kind == 2:  # air bubbles
        for x, y, r in [(0.20, 0.72, 0.035), (0.27, 0.80, 0.022), (0.16, 0.62, 0.016), (0.80, 0.26, 0.026), (0.76, 0.18, 0.014), (0.33, 0.86, 0.013), (0.84, 0.36, 0.012)]:
            d.ellipse([big * (x - r), big * (y - r), big * (x + r), big * (y + r)], outline=255, width=w)
    elif kind == 3:  # a small flower
        cx, cy = 0.79, 0.76
        for a in np.arange(5) * 2 * np.pi / 5 - 0.3:
            x, y = cx + 0.055 * np.cos(a), cy + 0.055 * np.sin(a)
            d.ellipse([big * (x - 0.036), big * (y - 0.036), big * (x + 0.036), big * (y + 0.036)], outline=255, width=w)
        d.ellipse([big * (cx - 0.02), big * (cy - 0.02), big * (cx + 0.02), big * (cy + 0.02)], fill=255)
    elif kind == 4:  # pine needles
        for x, y, a, l in [(0.13, 0.74, -1.45, 0.36), (0.16, 0.78, -1.2, 0.20), (0.86, 0.78, -1.7, 0.30), (0.70, 0.88, -0.35, 0.16)]:
            d.line([p(x, y), p(x + l * np.cos(a), y + l * np.sin(a))], fill=255, width=w)
    else:  # a feather
        pts = [(0.84 - 0.06 * np.sin(t * 1.8), 0.28 + 0.50 * t) for t in np.linspace(0, 1, 34)]
        d.line([p(*q) for q in pts], fill=255, width=w)
        for i in range(2, 27):
            x, y = pts[i]
            b = 0.06 * np.sin(np.pi * (i + 2) / 30)
            d.line([p(x, y), p(x - b, y - b * 0.8)], fill=215, width=w // 2 + 1)
            d.line([p(x, y), p(x + b * 0.8, y - b * 0.8)], fill=215, width=w // 2 + 1)
    return np.asarray(im.filter(ImageFilter.GaussianBlur(big * 0.002)).resize((side, side), Image.LANCZOS), float) / 255


def raw(index):
    x, y, r, h, nx, ny, nz = field(SIDE, 2.5)
    swirl = noise(SIDE, 3, 40 + index)
    bands = 0.5 + 0.5 * np.sin((x * (0.8 + index * 0.3) + y * 1.3 + swirl * 2.6) * 5.0)
    color = mix(np.broadcast_to(rgb("#E3B76E"), (SIDE, SIDE, 3)), rgb("#F3D798"), bands * 0.55 + swirl * 0.35)
    light = 0.72 + 0.34 * np.clip(-0.45 * nx - 0.65 * ny + 0.62 * nz, -0.4, 1)
    color = color * light[..., None]
    color = mix(color, rgb("#8A5A22"), np.clip((r - 0.80) / 0.20, 0, 1) ** 2 * 0.75)
    color = mix(color, rgb("#FFF6E0"), shine(nx, ny, nz, (-0.5, -0.72, 0.62), 22) * 0.55)
    save("raw_%d" % index, color, r, SIDE)


def lit(index):
    x, y, r, h, nx, ny, nz = field(SIDE, 2.5)
    swirl = noise(SIDE, 3, 70 + index)
    deep, clear, glow = rgb("#D9780C"), rgb("#FFB631"), rgb("#FFE07A")
    color = mix(np.broadcast_to(clear, (SIDE, SIDE, 3)), deep, np.clip((r - 0.62) / 0.38, 0, 1) ** 1.6 * 0.95)
    color = mix(color, rgb("#F59A1C"), np.clip(swirl - 0.52, 0, 1) * 1.4 * np.clip(r * 1.3, 0, 1))
    color = mix(color, glow, np.exp(-(((x - 0.12) / 0.75) ** 2 + ((y - 0.42) / 0.55) ** 2)) * 0.80)  # light from behind gathers below
    color = mix(color, rgb("#8E4203"), inclusion(index, SIDE) * 0.78)
    rim = np.exp(-((r - 0.90) / 0.045) ** 2) * np.clip(0.55 * ny + 0.35 * nx + 0.25, 0, 1)
    color = mix(color, rgb("#FFF0AE"), rim * 0.95)
    color = mix(color, rgb("#A54E04"), np.clip((r - 0.955) / 0.045, 0, 1) * 0.8)
    window = np.exp(-(((x + 0.34) / 0.26) ** 4 + ((y + 0.66) / 0.10) ** 4))
    color = mix(color, rgb("#FFFFFF"), window * 0.85)
    save("lit_%d" % index, color, r, SIDE)


def dot(name):
    side = int(96 * SCALE)
    x, y, r, h, nx, ny, nz = field(side, 2.0)
    if name == "pearl":
        tint = mix(np.broadcast_to(rgb("#FBF7F0"), (side, side, 3)), rgb("#E9D9E2"), np.clip(0.5 + 0.9 * nx, 0, 1) * 0.6)
        tint = mix(tint, rgb("#CFE0E6"), np.clip(0.4 + 0.9 * ny, 0, 1) * 0.6)
        color = tint * (0.80 + 0.24 * np.clip(-0.4 * nx - 0.6 * ny + 0.7 * nz, 0, 1))[..., None]
        color = mix(color, rgb("#7F8C93"), np.clip((r - 0.86) / 0.14, 0, 1) * 0.8)
        color = mix(color, rgb("#FFFFFF"), shine(nx, ny, nz, (-0.45, -0.6, 0.66), 40))
    else:
        color = np.broadcast_to(rgb("#0B0E12"), (side, side, 3)) + np.clip(0.10 * (-nx - ny) + 0.05, 0, 1)[..., None]
        color = mix(color, rgb("#DDE7EA"), shine(nx, ny, nz, (-0.45, -0.6, 0.66), 30) * 0.95)
        color = mix(color, rgb("#F2F7F8"), np.clip((r - 0.82) / 0.07, 0, 1))  # a bright rim: jet must show on a dark tray
    save(name, color, r, side)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for i in range(3):
        raw(i)
    for i in range(6):
        lit(i)
    dot("pearl")
    dot("jet")
