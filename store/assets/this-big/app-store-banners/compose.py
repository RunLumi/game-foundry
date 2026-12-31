"""Builds the two App Store banners from this game's own linocut pictures (concepts/, made with Codex image
generation) and dice drawn in the same three inks. Usage: python3 compose.py
Safe areas: header 1646 x 661 at 1097, 493 of 3840 x 1646; search 2168 x 1030 at 836, 765 of 3840 x 2560."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
ART = HERE.parent / "concepts"
INK, OAT, RED, SEA = (17, 38, 33), (252, 226, 186), (242, 84, 60), (146, 198, 156)
DEEP = (34, 66, 57)  # one step lighter than the ink: strokes in the dark
PIPS = {1: [(.5, .5)], 2: [(.27, .27), (.73, .73)], 3: [(.27, .27), (.5, .5), (.73, .73)], 4: [(.27, .27), (.73, .27), (.27, .73), (.73, .73)],
        5: [(.27, .27), (.73, .27), (.5, .5), (.27, .73), (.73, .73)], 6: [(.27, .25), (.73, .25), (.27, .5), (.73, .5), (.27, .75), (.73, .75)]}


def art(name):
    return Image.open(ART / f"{name}.png").convert("RGB")


def die(value, side, turn, seed):
    """A die with rough, hand-cut edges."""
    s = side * 2
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((0, 0, s - 1, s - 1), s // 6, fill=INK)
    w = round(s * .055)
    d.rounded_rectangle((w, w, s - w, s - w), s // 8, fill=OAT)
    for x, y in PIPS[value]:
        r = s * .088
        d.ellipse((x * s - r, y * s - r, x * s + r, y * s + r), fill=INK)
    rng = np.random.default_rng(seed)
    for _ in range(26):  # gouge marks along two sides
        t, long = rng.uniform(.12, .88) * s, rng.uniform(.03, .12) * s
        d.line((t, s - w * 1.6, t + long, s - w * 1.6 - rng.uniform(0, 5)), fill=INK, width=max(2, s // 170))
        d.line((s - w * 1.6, t, s - w * 1.6 - rng.uniform(0, 5), t + long), fill=INK, width=max(2, s // 170))
    big = Image.new("RGBA", (s * 3 // 2, s * 3 // 2), (0, 0, 0, 0))
    big.paste(im, (s // 4, s // 4), im)
    return big.rotate(turn, Image.BICUBIC).resize((side * 3 // 2, side * 3 // 2), Image.LANCZOS)


def put(canvas, piece, centre):
    canvas.paste(piece, (round(centre[0] - piece.width / 2), round(centre[1] - piece.height / 2)), piece if piece.mode == "RGBA" else None)


def stroke(d, x, y, long, high, wide, fill, rng):
    """One wave as a gouge cuts it: thin at both ends."""
    n = 40
    top, low = [], []
    for i in range(n + 1):
        t = i / n
        yy = y + np.sin(t * np.pi * 2) * high
        half = wide * np.sin(t * np.pi) ** .7 * (1 + rng.uniform(-.10, .10)) / 2
        top.append((x + t * long, yy - half))
        low.append((x + t * long, yy + half))
    d.polygon(top + low[::-1], fill=fill)


def waves(im, box, fill, seed, step=150, long=330, wide=15, high=20, keep=lambda x, y: True):
    d, rng = ImageDraw.Draw(im), np.random.default_rng(seed)
    y, row = box[1], 0
    while y < box[3]:
        x = box[0] - long * (row % 2) * .6 - rng.uniform(0, 90)
        while x < box[2]:
            k = rng.uniform(.65, 1.15)
            if keep(x + long * k / 2, y):
                stroke(d, x, y + rng.uniform(-16, 16), long * k, high * k, wide * k, fill, rng)
            x += long * 1.55
        y += step
        row += 1


def paper(im, seed=3):
    """The same tooth of paper and ink over everything, so that parts of different sizes look like one print."""
    rng = np.random.default_rng(seed)
    a = np.asarray(im, float)
    fine = rng.normal(0, 3.2, (im.height, im.width))
    soft = np.asarray(Image.fromarray(rng.normal(128, 40, (im.height // 5, im.width // 5)).clip(0, 255).astype("uint8")).resize(im.size, Image.BICUBIC), float) - 128
    return Image.fromarray((a + (fine + soft * .05)[..., None]).clip(0, 255).round().astype("uint8"), "RGB")


def search():
    """Three faces round a table of dice: whom do you believe?"""
    w, h = 3840, 2560
    canvas = Image.new("RGB", (w, h), INK)
    edges = (0, 1392, 2448, w)
    size = 1240
    for k, who in enumerate(("olaf", "maud", "rita")):
        face = art(who)
        face = face.crop((16, 0, face.width - 16, face.height - 16))
        rim = np.concatenate([np.asarray(face)[:40].reshape(-1, 3), np.asarray(face)[:300, -40:].reshape(-1, 3)])
        ground = tuple(int(v) for v in np.median(rim, 0))
        panel = Image.new("RGB", (edges[k + 1] - edges[k], h), ground)
        waves(panel, (-100, 90, panel.width, 560), tuple(round(c * .90) for c in ground), 20 + k, step=130, long=300, wide=13)
        centre = 865 if k == 0 else 528
        # The portrait melts into its panel: its own ground goes, only what is drawn stays at the rims.
        a = np.asarray(face, float)
        far = np.abs(a - np.array(ground)).max(2)
        yy, xx = np.mgrid[0:face.height, 0:face.width]
        edge = np.minimum(np.minimum(xx, face.width - 1 - xx) / 150.0, yy / (12.0 if who == "maud" else 60.0))
        far[(yy < 16) & (a.min(2) > 60)] = 0  # the printed rim of the picture itself
        alpha = np.clip(np.maximum(np.clip(edge, 0, 1) ** 1.5, np.clip((far - 75) / 40, 0, 1)), 0, 1)
        mask = Image.fromarray((alpha * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(1.2)).resize((size, size), Image.LANCZOS)
        panel.paste(face.resize((size, size), Image.LANCZOS), (centre - size // 2, 640), mask)
        canvas.paste(panel, (edges[k], 0))
    d = ImageDraw.Draw(canvas)
    for x in edges[1:3]:
        d.rectangle((x - 11, 0, x + 11, h), fill=INK)
    d.rectangle((0, 1560, w, h), fill=INK)
    waves(canvas, (-200, 1900, w, h), DEEP, 9, step=140, long=420, wide=20)
    for k, (v, x, y, t) in enumerate(((5, 1180, 1660, 9), (5, 1550, 1700, -7), (1, 1925, 1655, 5), (5, 2290, 1700, 12), (3, 2660, 1660, -10))):
        put(canvas, die(v, 270, t, k), (x, y))
    return canvas


def fish():
    """The fish with the die, cut out of concepts/icon-b.png with a dark outline round it."""
    im = art("icon-b")
    a = np.asarray(im).astype(int)
    lit = (a[..., 0] > 140) & (a[..., 0] - a[..., 2] > 45)  # red and oat; the waves are green, the ground is dark
    paint = Image.fromarray((lit * 255).astype("uint8")).filter(ImageFilter.MaxFilter(7))
    outside = paint.copy()
    ImageDraw.floodfill(outside, (2, 2), 128)
    solid = outside.point(lambda v: 0 if v == 128 else 255)
    solid = solid.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(1.6))
    out = im.convert("RGBA")
    b = np.asarray(out).copy()
    b[~lit & (a.max(2) < 120)] = (*INK, 255)
    out = Image.fromarray(b, "RGBA")
    out.putalpha(solid)
    return out.crop(solid.getbbox())


def header():
    """One boastful fish in front of a green moon, on a wide night sea."""
    w, h = 3840, 1646
    canvas = Image.new("RGB", (w, h), INK)
    cx, cy, r = 1920, 790, 640
    waves(canvas, (-300, 120, w, 900), DEEP, 4, step=150, long=460, wide=20)
    d = ImageDraw.Draw(canvas)
    big = Image.new("L", (r * 4, r * 4), 0)
    ImageDraw.Draw(big).ellipse((4, 4, r * 4 - 4, r * 4 - 4), fill=255)
    canvas.paste(Image.new("RGB", (r * 2, r * 2), SEA), (cx - r, cy - r), big.resize((r * 2, r * 2), Image.LANCZOS))
    # The sea lies in front of the moon, row by row, lighter towards the viewer.
    rng = np.random.default_rng(12)
    for row, (y, fill) in enumerate(((1130, DEEP), (1270, SEA), (1420, OAT), (1560, SEA))):
        line = [(x, y + 34 * np.sin(x / 210 + row * 1.7) + 12 * np.sin(x / 67 + row)) for x in range(-20, w + 40, 20)]
        d.polygon(line + [(w + 40, h), (-20, h)], fill=INK)
        d.line(line, fill=fill, width=18, joint="curve")
        x = rng.uniform(-200, 100)
        while x < w:  # one short cut under every wave, never across another
            long = rng.uniform(150, 260)
            stroke(d, x, y + 74 + 34 * np.sin((x + long / 2) / 210 + row * 1.7), long, 7, 11, fill, rng)
            x += long + rng.uniform(140, 420)
    f = fish()
    f = f.resize((round(f.width * 960 / f.height), 960), Image.LANCZOS)
    canvas.paste(f, (cx - f.width // 2, 300), f)
    return canvas


if __name__ == "__main__":
    paper(search()).save(HERE / "search-3840x2560.png")
    paper(header()).save(HERE / "header-3840x1646.png")
