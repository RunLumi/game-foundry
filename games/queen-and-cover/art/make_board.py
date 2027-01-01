"""Draws assets/board.jpg: the frame, the powdered wood, the lines and the four pockets, at the measures of scripts/sim.gd.
Our own work, no photographs. Usage: uv run --with pillow --with numpy python3 art/make_board.py
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

GAME = Path(__file__).resolve().parents[1]
FRAME, SIZE, POCKET, COIN, BASE = 4.2, 74.0, 3.5, 2.1, 61.5
LEFT, RIGHT = 15.5, 58.5
FULL = SIZE + 2 * FRAME
PX = 1120
SS = 2
K = PX * SS / FULL
rng = np.random.default_rng(7)


def noise(w, h, cells_x, cells_y):
    small = rng.random((cells_y, cells_x)).astype(np.float32)
    return np.asarray(Image.fromarray(small).resize((w, h), Image.BICUBIC))


def wood(w, h, light, dark, along_x, grain):
    n = np.zeros((h, w), np.float32)
    for a, b, s in ((5, 90, 0.5), (9, 260, 0.3), (14, 600, 0.2)):
        n += s * (noise(w, h, a, b) if along_x else noise(w, h, b, a))
    n = np.clip((n - 0.5) * grain + 0.5, 0, 1)[..., None]
    return np.asarray(light, np.float32) * (1 - n) + np.asarray(dark, np.float32) * n


def p(x):
    return (x + FRAME) * K


def main():
    n = PX * SS
    frame_x = wood(n, n, (126, 30, 40), (72, 12, 22), True, 1.5)
    frame_y = wood(n, n, (120, 28, 38), (68, 11, 21), False, 1.5)
    yy, xx = np.mgrid[0:n, 0:n]
    horizontal = np.minimum(yy, n - 1 - yy) < np.minimum(xx, n - 1 - xx)
    img = np.where(horizontal[..., None], frame_x, frame_y)
    edge = np.minimum(np.minimum(xx, n - 1 - xx), np.minimum(yy, n - 1 - yy)) / (FRAME * K)
    img = img * (0.86 + 0.5 * np.exp(-((edge - 0.28) / 0.16) ** 2) * 0.55)[..., None]
    img = img * np.where(edge > 0.9, 0.55, 1.0)[..., None]
    a, b = int(p(0)), int(p(SIZE))
    top = wood(b - a, b - a, (224, 178, 112), (192, 138, 76), True, 1.3)
    powder = 0.5 * noise(b - a, b - a, 7, 7) + 0.3 * noise(b - a, b - a, 19, 19) + 0.2 * noise(b - a, b - a, 300, 300)
    powder = np.clip((powder - 0.42) * 0.8, 0, 0.24)[..., None]
    img[a:b, a:b] = top * (1 - powder) + np.asarray((255, 250, 238), np.float32) * powder
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))
    # the frame's shadow on the wood
    sh = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(sh)
    d.rectangle([0, 0, n, n], fill=150)
    d.rectangle([p(0.9), p(1.5), n - p(-FRAME + FRAME) + 0, n], fill=0)
    sh = sh.filter(ImageFilter.GaussianBlur(0.8 * K))
    mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(mask).rectangle([a, a, b, b], fill=255)
    sh = Image.fromarray((np.asarray(sh, np.float32) * np.asarray(mask, np.float32) / 255).astype(np.uint8))
    im.paste((92, 46, 24), (0, 0), sh)
    d = ImageDraw.Draw(im)
    ink, red = (58, 32, 26), (176, 32, 44)
    w = lambda u: max(1, round(u * K))
    for turn in range(4):
        def q(x, y):
            for _ in range(turn):
                x, y = SIZE - y, x
            return (p(x), p(y))
        gap = COIN + 0.15
        d.line([q(LEFT, BASE + gap), q(RIGHT, BASE + gap)], fill=ink, width=w(0.42))
        d.line([q(LEFT, BASE - gap), q(RIGHT, BASE - gap)], fill=ink, width=w(0.16))
        for x in (LEFT, RIGHT):
            cx, cy = q(x, BASE)
            r = gap * K
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(240, 212, 158), outline=red, width=w(0.34))  # open, so that nobody takes it for the queen
            r *= 0.3
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=red)
        # the arrow towards the corner
        d.line([q(8.2, SIZE - 8.2), q(21.5, SIZE - 21.5)], fill=ink, width=w(0.18))
        cx, cy = q(21.5, SIZE - 21.5)
        r = 2.3 * K
        start = [45, 135, 225, 315][turn] - 130
        d.arc([cx - r, cy - r, cx + r, cy + r], start, start + 260, fill=red, width=w(0.2))
        tip = q(7.0, SIZE - 7.0)
        d.polygon([tip, q(8.0, SIZE - 9.9), q(9.9, SIZE - 8.0)], fill=ink)
    c = p(SIZE / 2)
    for r, col, t in ((11.0, ink, 0.3), (10.2, red, 0.16), (2.45, red, 0.22)):
        d.ellipse([c - r * K, c - r * K, c + r * K, c + r * K], outline=col, width=w(t))
    for k in range(8):
        ang = np.pi * k / 4
        long = 9.6 if k % 2 == 0 else 7.0
        pt = lambda r, t: (c + r * K * np.sin(t), c - r * K * np.cos(t))
        d.polygon([pt(2.7, ang), pt(4.4, ang - 0.24), pt(long, ang)], fill=red if k % 2 == 0 else ink)
        d.polygon([pt(2.7, ang), pt(4.4, ang + 0.24), pt(long, ang)], outline=red if k % 2 == 0 else ink, width=w(0.14))
    for x in (POCKET, SIZE - POCKET):
        for y in (POCKET, SIZE - POCKET):
            for k in range(18):
                r = POCKET * (1.07 - 0.055 * k) * K
                shade = [(110, 64, 34), (40, 20, 16)][min(k, 1)] if k < 2 else tuple(int(v * (1 - k / 24)) for v in (34, 17, 15))
                off = 0 if k < 2 else 0.018 * k * K
                d.ellipse([p(x) - r, p(y) - r + off, p(x) + r, p(y) + r + off], fill=shade)
    im = im.resize((PX, PX), Image.LANCZOS)
    im.save(GAME / "assets" / "board.jpg", quality=90)
    print("assets/board.jpg", im.size, (GAME / "assets" / "board.jpg").stat().st_size // 1024, "KB")


main()
