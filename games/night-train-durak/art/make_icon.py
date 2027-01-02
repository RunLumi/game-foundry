"""Night Train Durak icon (DESIGN.md, Icon): a tea glass in its metal holder on the folding
table, the six of hearts leaning against it, the night in the window behind. No text.

Writes icon.png (1024 x 1024), icon_fg.png and icon_bg.png (432 x 432, Android adaptive
layers) into the game folder. Original art drawn with Pillow; the only font used is the
game's own Oswald (OFL) for the card's index.

    python art/make_icon.py
"""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

GAME = Path(__file__).resolve().parents[1]
S = 2048          # drawn at twice the size, then reduced
NIGHT = (16, 24, 43)
NIGHT_FAR = (30, 44, 76)
HORIZON = (52, 72, 118)
NIGHT_NEAR = (9, 14, 26)
LAMP = (242, 180, 90)
TABLE = (233, 223, 200)
TABLE_SHADE = (205, 192, 162)
RIM = (140, 148, 156)
RIM_LIGHT = (214, 220, 226)
RIM_DARK = (84, 92, 100)
INK = (30, 36, 48)
TEA = (190, 98, 34)
TEA_DEEP = (150, 68, 22)
CARD = (252, 249, 240)
RED = (190, 40, 32)


def k(v: float) -> int:
    return int(round(v * S / 1024))


def pts(points):
    return [(k(x), k(y)) for x, y in points]


def background() -> Image.Image:
    img = Image.new("RGB", (S, S), NIGHT)
    d = ImageDraw.Draw(img)
    for y in range(k(720)):
        t = y / k(720)
        d.line([(0, y), (S, y)], fill=tuple(int(NIGHT[i] + (HORIZON[i] - NIGHT[i]) * t ** 2.2) for i in range(3)))
    rng = random.Random(7)
    for _ in range(46):
        x, y, r = rng.uniform(0, 1024), rng.uniform(20, 430), rng.choice([2.0, 2.5, 3.5])
        d.ellipse([k(x - r), k(y - r), k(x + r), k(y + r)], fill=(225, 230, 240))
    # far hills
    hill = [(0, 720)] + [(x, 560 - 46 * math.sin(x * 0.006 + 0.6) - 26 * math.sin(x * 0.015)) for x in range(0, 1025, 16)] + [(1024, 720)]
    d.polygon(pts(hill), fill=(13, 20, 38))
    # a far village: a few lit windows
    for x, y in [(842, 604), (872, 612), (906, 600), (948, 608), (970, 598)]:
        d.rectangle([k(x), k(y), k(x + 11), k(y + 8)], fill=LAMP)
    # the telegraph line
    d.rectangle([k(86), k(250), k(100), k(720)], fill=NIGHT_NEAR)
    d.rectangle([k(56), k(282), k(130), k(294)], fill=NIGHT_NEAR)
    wire = [(x, 290 + 90 * 4 * ((x - 93) / 1100) * (1 - (x - 93) / 1100)) for x in range(93, 1025, 12)]
    d.line(pts(wire), fill=(70, 82, 110), width=k(4))
    # the table: laminate, and the metal rim along its far edge
    d.rectangle([0, k(700), S, S], fill=TABLE)
    for y in range(k(740), S):
        t = (y - k(740)) / (S - k(740))
        d.line([(0, y), (S, y)], fill=tuple(int(TABLE[i] + (TABLE_SHADE[i] - TABLE[i]) * t * 0.7) for i in range(3)))
    d.rectangle([0, k(690), S, k(728)], fill=RIM)
    d.rectangle([0, k(690), S, k(700)], fill=RIM_LIGHT)
    d.rectangle([0, k(722), S, k(730)], fill=RIM_DARK)
    return img


def heart(d: ImageDraw.ImageDraw, cx: float, cy: float, size: float, turned: bool = False) -> None:
    p = []
    for i in range(72):
        t = math.tau * i / 72
        x = 16 * math.sin(t) ** 3
        y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
        yy = -(y + 2.55) / 29 * (-1 if turned else 1)
        p.append((cx + x / 33 * size, cy + yy * size))
    d.polygon(p, fill=RED)


def card() -> Image.Image:
    """The six of hearts, upright, on its own layer (600 x 840 at full size)."""
    w, h = k(300), k(420)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=k(26), fill=CARD, outline=(150, 140, 120), width=k(3))
    font = ImageFont.truetype(str(GAME / "fonts" / "Oswald-Variable.ttf"), k(74))
    try:
        font.set_variation_by_axes([650])
    except OSError:
        pass
    for turned in (False, True):
        layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        ld.text((k(19), k(0)), "6", font=font, fill=RED)
        heart(ld, k(38), k(124), k(38))
        if turned:
            layer = layer.rotate(180)
        img.alpha_composite(layer)
    d = ImageDraw.Draw(img)
    for col in (0.38, 0.62):
        for row, turned in ((0.23, False), (0.5, False), (0.77, True)):
            heart(d, w * col, h * row, k(62), turned)
    return img


def glass() -> Image.Image:
    """The glass in its holder, with tea and steam, on its own layer (full canvas)."""
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    left, right, top, bottom = 250, 560, 262, 800
    # the handle of the holder
    d.arc([k(118), k(500), k(330), k(730)], 70, 290, fill=INK, width=k(46))
    d.arc([k(130), k(512), k(318), k(718)], 70, 290, fill=RIM_LIGHT, width=k(22))
    # the glass
    body = [(left - 16, top), (right + 16, top), (right, bottom), (left, bottom)]
    d.polygon(pts(body), fill=(226, 236, 242, 235))
    tea = [(left - 13, 330), (right + 13, 330), (right, bottom), (left, bottom)]
    d.polygon(pts(tea), fill=TEA)
    d.polygon(pts([(left - 13, 330), (right + 13, 330), (right + 12, 352), (left - 12, 352)]), fill=(224, 140, 66))
    d.polygon(pts([(left + 150, 352), (right + 12, 352), (right, bottom), (left + 170, bottom)]), fill=TEA_DEEP)
    d.line(pts([(left + 34, top + 30), (left + 40, 470)]), fill=(255, 255, 255, 230), width=k(16))
    d.line(pts(body + [body[0]]), fill=INK, width=k(12), joint="curve")
    # the holder: metal around the lower half, pierced with a row of diamonds
    hold = [(left - 30, 470), (right + 30, 470), (right + 14, bottom + 6), (left - 14, bottom + 6)]
    d.polygon(pts(hold), fill=RIM_LIGHT)
    d.polygon(pts([(left + 120, 470), (right + 30, 470), (right + 14, bottom + 6), (left + 150, bottom + 6)]), fill=(178, 186, 194))
    d.rectangle([k(left - 30), k(470), k(right + 30), k(506)], fill=RIM)
    d.rectangle([k(left - 18), k(744), k(right + 18), k(776)], fill=RIM)
    for i in range(4):
        cx = left + 26 + i * 86
        d.polygon(pts([(cx, 560), (cx + 30, 625), (cx, 690), (cx - 30, 625)]), fill=TEA_DEEP)
        d.line(pts([(cx, 560), (cx + 30, 625), (cx, 690), (cx - 30, 625), (cx, 560)]), fill=INK, width=k(7))
    d.line(pts(hold + [hold[0]]), fill=INK, width=k(12), joint="curve")
    d.line(pts([(left - 30, 506), (right + 30, 506)]), fill=INK, width=k(7))
    d.line(pts([(left - 18, 744), (right + 18, 744)]), fill=INK, width=k(7))
    # steam
    steam = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(steam)
    for x0 in (340, 450):
        path = [(x0 + 26 * math.sin(t * 0.055), 238 - t) for t in range(0, 150, 6)]
        sd.line(pts(path), fill=(235, 240, 248, 200), width=k(16), joint="curve")
    img.alpha_composite(steam.filter(ImageFilter.GaussianBlur(k(5))))
    return img


def things() -> Image.Image:
    """Glass and card together, with their shadows, on a clear layer."""
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.ellipse([k(200), k(770), k(900), k(850)], fill=(40, 30, 20, 120))
    layer.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(k(16))))
    layer.alpha_composite(glass())
    c = card().rotate(-16, resample=Image.BICUBIC, expand=True)
    edge = Image.new("RGBA", c.size, (0, 0, 0, 0))
    edge.paste((20, 24, 40, 110), mask=c.split()[3])
    at = (k(478), k(330))
    layer.alpha_composite(edge.filter(ImageFilter.GaussianBlur(k(10))), (at[0] - k(14), at[1] + k(10)))
    layer.alpha_composite(c, at)
    return layer


def main() -> None:
    bg = background()
    fg = things()
    icon = bg.convert("RGBA")
    # the lamp's warm pool on the table and the glass
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([k(120), k(560), k(960), k(1060)], fill=(242, 180, 90, 60))
    icon.alpha_composite(glow.filter(ImageFilter.GaussianBlur(k(70))))
    # the things fill the square a little more than they were drawn
    big = fg.resize((int(S * 1.1), int(S * 1.1)), Image.LANCZOS)
    icon.alpha_composite(big, (-k(70), -k(96)))
    icon.convert("RGB").resize((1024, 1024), Image.LANCZOS).save(GAME / "icon.png")
    bg.resize((432, 432), Image.LANCZOS).save(GAME / "icon_bg.png")
    # Adaptive foreground: the launcher shows only the middle 66%, so the things are drawn smaller.
    small = fg.resize((int(S * 0.62), int(S * 0.62)), Image.LANCZOS)
    canvas = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    canvas.alpha_composite(small, ((S - small.width) // 2 - k(14), (S - small.height) // 2 - k(30)))
    canvas.resize((432, 432), Image.LANCZOS).save(GAME / "icon_fg.png")
    print("wrote icon.png, icon_fg.png, icon_bg.png")


if __name__ == "__main__":
    main()
