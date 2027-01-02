"""Draws the Erne Spotter icon: a sea eagle's head over a row of crossword squares.

Original art made from simple shapes; no picture is copied or downloaded.
Writes icon.png (1024, no transparency), icon_fg.png and icon_bg.png (432, the Android
adaptive layers). The one-colour layer comes from tools/store_catalog/mono_icons.py.

Usage: python3 games/erne-spotter/tools/make_icons.py
"""
from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[1]
SS = 3  # supersampling
SEA = (24, 66, 88)
SKY = (44, 104, 128)
BUFF = (222, 203, 166)
BUFF_DARK = (176, 150, 108)
BROWN = (96, 70, 48)
BEAK = (245, 186, 56)
BEAK_DARK = (196, 136, 20)
INK = (16, 32, 40)
WHITE = (255, 255, 255)
FOG = (232, 240, 242)


def bezier(points, steps=24):
    out = []
    for i in range(steps + 1):
        t = i / steps
        pts = list(points)
        while len(pts) > 1:
            pts = [((1 - t) * a[0] + t * b[0], (1 - t) * a[1] + t * b[1]) for a, b in zip(pts, pts[1:])]
        out.append(pts[0])
    return out


def shape(*curves):
    out = []
    for c in curves:
        out.extend(bezier(c))
    return out


def eagle(draw: ImageDraw.ImageDraw, s: float, dx: float, dy: float) -> None:
    """The head, drawn on a 1024 canvas, scaled by s and moved by (dx, dy)."""
    def p(points):
        return [((x * s + dx) * SS, (y * s + dy) * SS) for x, y in points]

    # Neck and shoulders in dark brown, ragged lower edge.
    draw.polygon(p(shape([(300, 470), (250, 600), (190, 700), (170, 800)]) + [(245, 770), (268, 832), (345, 778),
        (392, 842), (468, 782), (532, 836), (592, 770), (668, 806)] + shape([(668, 806), (660, 690), (640, 600), (668, 520)])), fill=BROWN)
    # Pale head.
    head = shape([(300, 490), (250, 300), (360, 150), (530, 150)], [(530, 150), (660, 150), (728, 230), (732, 318)],
        [(732, 318), (720, 420), (700, 470), (668, 520)], [(668, 520), (600, 560), (560, 620), (540, 700)],
        [(540, 700), (490, 640), (470, 660), (432, 706)], [(432, 706), (410, 640), (380, 640), (330, 674)], [(330, 674), (330, 600), (320, 540), (300, 490)])
    draw.polygon(p(head), fill=BUFF)
    # Feather strokes at the back of the head.
    for stroke in ([(330, 320), (350, 420), (390, 500)], [(380, 250), (385, 380), (440, 500)], [(450, 210), (430, 300), (470, 420)]):
        draw.line(p(bezier(stroke)), fill=BUFF_DARK, width=int(14 * s * SS), joint="curve")
    # The heavy hooked beak.
    upper = shape([(668, 262), (760, 240), (868, 290), (884, 398)], [(884, 398), (896, 470), (866, 520), (836, 536)],
        [(836, 536), (842, 486), (826, 440), (790, 424)], [(790, 424), (740, 408), (700, 416), (656, 428)])
    draw.polygon(p(upper), fill=BEAK)
    lower = shape([(656, 428), (720, 428), (770, 436), (800, 462)], [(800, 462), (770, 492), (720, 500), (668, 520)])
    draw.polygon(p(lower), fill=BEAK_DARK)
    draw.line(p(shape([(656, 428), (700, 414), (744, 408), (792, 425)], [(792, 425), (824, 440), (842, 478), (838, 528)])), fill=INK, width=int(10 * s * SS), joint="curve")
    # Nostril.
    draw.ellipse(p([(742, 312), (786, 338)]), fill=BEAK_DARK)
    # Eye with its brow.
    draw.ellipse(p([(556, 262), (640, 346)]), fill=BEAK)
    draw.ellipse(p([(578, 282), (624, 328)]), fill=INK)
    draw.ellipse(p([(600, 288), (616, 304)]), fill=WHITE)
    draw.line(p(bezier([(528, 262), (590, 214), (652, 236), (678, 282)])), fill=BROWN, width=int(26 * s * SS), joint="curve")


def letters(draw: ImageDraw.ImageDraw, s: float, dx: float, dy: float) -> None:
    """Four squares along the foot: E R N E."""
    font = ImageFont.truetype(str(GAME / "fonts" / "Bitter-Variable.ttf"), int(118 * s * SS))
    try:
        font.set_variation_by_axes([800])
    except OSError:
        pass
    size, gap, top, left = 170, 14, 800, 151
    for i, ch in enumerate("ERNE"):
        x0, y0 = left + i * (size + gap), top
        box = [((x0 * s + dx) * SS, (y0 * s + dy) * SS), (((x0 + size) * s + dx) * SS, ((y0 + size) * s + dy) * SS)]
        draw.rounded_rectangle(box, radius=int(22 * s * SS), fill=WHITE if i < 3 else BEAK, outline=INK, width=int(8 * s * SS))
        cx, cy = (box[0][0] + box[1][0]) / 2, (box[0][1] + box[1][1]) / 2
        draw.text((cx, cy), ch, font=font, fill=INK, anchor="mm")


def background(size: int) -> Image.Image:
    img = Image.new("RGB", (size * SS, size * SS), SKY)
    d = ImageDraw.Draw(img)
    k = size * SS / 1024
    d.polygon([(0, 640 * k), (300 * k, 610 * k), (620 * k, 650 * k), (1024 * k, 600 * k), (1024 * k, 1024 * k), (0, 1024 * k)], fill=SEA)
    d.ellipse([740 * k, 80 * k, 930 * k, 270 * k], fill=(112, 164, 180))
    return img


def main() -> None:
    icon = background(1024)
    d = ImageDraw.Draw(icon)
    eagle(d, 0.98, -10, -40)
    letters(d, 1.0, 0, 0)
    icon.resize((1024, 1024), Image.LANCZOS).save(GAME / "icon.png", optimize=True)

    bg = background(432)
    bg.resize((432, 432), Image.LANCZOS).save(GAME / "icon_bg.png", optimize=True)

    # Android shows only the middle 288 of 432: the art sits inside it.
    fg = Image.new("RGBA", (432 * SS, 432 * SS), (0, 0, 0, 0))
    d = ImageDraw.Draw(fg)
    s = 0.262
    eagle(d, s, 82, 66)
    letters(d, s * 0.92, 92, 70)
    fg.resize((432, 432), Image.LANCZOS).save(GAME / "icon_fg.png", optimize=True)
    print("icons written")


if __name__ == "__main__":
    main()
