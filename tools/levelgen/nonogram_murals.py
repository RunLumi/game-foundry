"""Six large paintings for Nonogram Canvas, 30 squares wide and 40 high, drawn as shapes.

Each is cut into twelve panels of 10x10; a panel is a puzzle of its own. `painted` names the paints that
start as painted squares; nonogram_build.fair() then moves single squares where a guess would be needed.
"""
from __future__ import annotations

from collections import Counter
from math import cos, pi, sin

from PIL import Image, ImageDraw

W, H, Q = 30, 40, 12


class Scene:
    def __init__(self, paints: dict[str, str], ground: str) -> None:
        self.rgb = {k: tuple(int(v[i:i + 2], 16) for i in (1, 3, 5)) for k, v in paints.items()}
        self.back = {v: k for k, v in self.rgb.items()}
        self.img = Image.new("RGB", (W * Q, H * Q), self.rgb[ground])
        self.d = ImageDraw.Draw(self.img)

    def _p(self, pts):
        return [(x * Q, y * Q) for x, y in pts]

    def poly(self, paint, *pts):
        self.d.polygon(self._p(pts), fill=self.rgb[paint])

    def box(self, paint, x0, y0, x1, y1):
        self.d.rectangle([x0 * Q, y0 * Q, x1 * Q - 1, y1 * Q - 1], fill=self.rgb[paint])

    def oval(self, paint, cx, cy, rx, ry=None):
        ry = ry or rx
        self.d.ellipse([(cx - rx) * Q, (cy - ry) * Q, (cx + rx) * Q, (cy + ry) * Q], fill=self.rgb[paint])

    def line(self, paint, width, *pts):
        self.d.line(self._p(pts), fill=self.rgb[paint], width=round(width * Q), joint="curve")

    def dots(self, paint, text, *cells):
        for x, y in cells:
            self.box(paint, x, y, x + 1, y + 1)

    def cells(self) -> list[str]:
        rows = []
        for y in range(H):
            row = ""
            for x in range(W):
                seen = Counter(self.img.crop((x * Q + 2, y * Q + 2, x * Q + Q - 2, y * Q + Q - 2)).getdata())
                row += self.back[seen.most_common(1)[0][0]]
            rows.append(row)
        return rows


def lighthouse(paints):
    s = Scene(paints, "V")
    s.box("A", 0, 11, 30, 19)
    s.box("Z", 0, 16, 30, 23)
    s.oval("Y", 7, 19, 4)
    for x, y, w in [(1, 4, 7), (19, 7, 9), (3, 9, 5), (22, 13, 7)]:
        s.box("K", x, y, x + w, y + 1)
        s.box("W", x + 1, y - 1, x + w - 2, y)
    for x, y, w in [(8, 1, 6), (0, 7, 4), (13, 9, 4), (26, 2, 4), (11, 15, 6)]:
        s.box("K" if y < 9 else "W", x, y, x + w, y + 1)
        s.box("W", x + 2, y + 1, x + w + 1, y + 2)
    s.box("W", 11, 4, 18, 6)
    s.box("W", 12, 3, 16, 4)
    s.box("K", 10, 6, 17, 7)
    for x, y in [(1, 1), (5, 6), (12, 4), (17, 7), (7, 9), (28, 5)]:
        s.box("Y", x, y, x + 1, y + 1)
    for x, y in [(10, 6), (5, 13), (12, 12), (3, 2), (14, 1.6)]:
        s.line("N", 0.9, (x - 1.5, y - 0.6), (x, y + 0.5), (x + 1.5, y - 0.6))
    s.box("B", 0, 23, 30, 40)
    for y in range(24, 40, 2):
        for x in range(-4 + y % 7, 30, 8):
            s.box("N" if y % 4 else "L", x, y, x + 4, y + 1)
    s.box("Y", 5, 24, 9, 25)
    s.box("O", 6, 26, 10, 27)
    s.poly("U", (11, 40), (14, 34), (17, 31), (26, 30), (30, 32), (30, 40))
    s.poly("S", (15, 36), (18, 32), (25, 31), (28, 34), (24, 36), (20, 35))
    s.poly("W", (18, 31), (19, 13), (25, 13), (26, 31))
    for y in (15, 21, 27):
        s.box("R", 18 if y > 20 else 19, y, 26 if y > 20 else 25, y + 3)
    s.box("X", 17, 12, 27, 13)
    s.box("Y", 19, 8, 25, 12)
    s.box("X", 21.5, 8, 22.5, 12)
    s.poly("M", (18, 8), (22, 4), (26, 8))
    s.box("X", 21, 2, 23, 5)
    s.box("X", 21, 29, 23, 31)
    s.box("N", 21, 24, 23, 26)
    s.poly("W", (4, 28), (4, 33), (0.5, 33))
    s.poly("R", (5, 29), (5, 33), (8.5, 33))
    s.poly("T", (0, 34), (9, 34), (7.5, 37), (1.5, 37))
    return s, "NRUXSMTBE"


def lake(paints):
    s = Scene(paints, "I")
    for k in range(12):
        s.line("Z", 1, (22 + cos(k * pi / 6) * 4.2, 6 + sin(k * pi / 6) * 4.2), (22 + cos(k * pi / 6) * 7.5, 6 + sin(k * pi / 6) * 7.5))
    s.oval("Y", 22, 6, 3)
    for x, y, w in [(0, 2, 7), (10, 3, 6), (12, 11, 5), (24, 1, 6), (1, 7, 3)]:
        s.box("W", x, y, x + w, y + 1)
        s.box("J", x + 1, y + 1, x + w + 1, y + 2)
    for x, y in [(9, 1), (13, 8), (17, 3), (4, 5.5), (15.5, 1), (11, 6)]:
        s.line("N", 0.9, (x - 1.5, y - 0.6), (x, y + 0.5), (x + 1.5, y - 0.6))
    s.poly("S", (-3, 20), (7, 5), (16, 20))
    s.poly("J", (9, 20), (20, 9), (33, 20))
    s.poly("W", (7, 5), (3.6, 10), (5.5, 11), (7, 9.5), (9, 11.5), (10.4, 10))
    s.poly("W", (20, 9), (16, 12.6), (18.5, 13), (20, 12), (22, 13.5), (24, 12.4))
    s.poly("V", (7, 5), (16, 20), (10, 20), (8, 13))
    s.box("F", 0, 19, 30, 22)
    for x, base, h in [(1.5, 22, 9), (5, 23, 7), (9, 22, 6), (26, 23, 11), (22, 22, 7), (29, 23, 8), (18, 22, 5)]:
        for k in range(3):
            y = base - h + k * h * 0.28
            s.poly("D", (x, y), (x + h * (0.16 + 0.09 * k), y + h * 0.42), (x - h * (0.16 + 0.09 * k), y + h * 0.42))
        s.box("U", x - 0.5, base - 1, x + 0.5, base)
    s.box("T", 11.5, 18, 16.5, 22)
    s.poly("M", (10.5, 18), (14, 15), (17.5, 18))
    s.box("Y", 12, 19, 14, 21)
    s.box("U", 15, 19, 16, 22)
    s.box("E", 0, 22, 30, 40)
    for y in range(23, 40, 3):
        for x in range(-5 + y * 5 % 11, 30, 10):
            s.box("L", x, y, x + 5, y + 1)
    for x, y in [(1, 24), (5, 25), (26, 25), (22, 24), (29, 24)]:
        s.box("D", x - 1, 22, x + 1, y + 2)
    s.poly("R", (7, 31), (24, 31), (21.5, 34.5), (9.5, 34.5))
    s.box("M", 9, 33, 22, 35)
    s.box("X", 15, 25, 18, 28)
    s.box("A", 15, 27, 18, 29)
    s.box("B", 14, 29, 19, 32)
    s.line("H", 0.9, (12, 27), (21, 37))
    for x in (1, 3, 27, 29):
        s.box("G", x, 33 + x % 4, x + 1, 40)
    s.box("T", 3, 31, 4, 35)
    return s, "DSEMXUTBR"


def window_cat(paints):
    s = Scene(paints, "N")
    s.oval("Z", 20, 7, 3.4)
    s.oval("N", 21.6, 6, 2.8)
    for x, y in [(8, 4), (11, 8), (15, 3), (8, 12), (23, 13), (17, 12)]:
        s.box("W", x, y, x + 1, y + 1)
    for x, top, w, c in [(5, 19, 5, "P"), (10, 16, 5, "S"), (15, 20, 4, "M"), (19, 15, 6, "E")]:
        s.box(c, x, top, x + w, 29)
        for yy in range(top + 2, 28, 3):
            for xx in range(x + 1, x + w - 1, 2):
                if (xx * 7 + yy * 3) % 5:
                    s.box("Y", xx, yy, xx + 1, yy + 1)
    s.poly("M", (4, 19), (7.5, 15), (11, 19))
    s.poly("X", (14, 20), (17, 17), (20, 20))
    s.box("H", 14.5, 0, 15.5, 29)
    s.box("H", 4, 10, 26, 11)
    s.poly("R", (0, 0), (9, 0), (7, 10), (4, 20), (5, 30), (0, 30))
    s.poly("R", (30, 0), (21, 0), (23, 10), (26, 20), (25, 30), (30, 30))
    for x0, x1 in [(2, 1), (5, 3), (28, 29), (25, 27)]:
        s.line("M", 1, (x0, 2), (x1, 30))
    s.box("O", 0, 0, 30, 2)
    s.box("W", 0, 30, 30, 32)
    s.box("J", 0, 32, 30, 33)
    s.box("C", 0, 33, 30, 40)
    for x in range(1, 30, 4):
        s.box("H", x, 33, x + 1, 40)
    s.oval("O", 12, 25.5, 4.2, 5)
    s.oval("O", 12, 18.5, 3.4, 3)
    s.oval("O", 12, 18, 4.5, 3.5)
    for x in (8, 14):  # ears
        s.box("O", x, 13, x + 2, 17)
        s.box("K", x + (1 if x == 8 else 0), 14, x + (2 if x == 8 else 1), 16)
        s.box("O", x, 12, x + 1, 13) if x == 8 else s.box("O", x + 1, 12, x + 2, 13)
    for x in (9, 14):  # eyes
        s.box("F", x, 17, x + 1, 19)
    s.box("X", 9, 18, 10, 19)
    s.box("X", 14, 18, 15, 19)
    s.box("T", 11, 14.6, 13, 16)
    s.box("W", 10, 19, 14, 21)
    s.box("K", 11, 19, 13, 20)
    s.box("W", 11, 23, 13, 28)
    for y in (22, 25, 28):
        s.box("T", 8, y, 10, y + 1)
        s.box("T", 14, y, 16, y + 1)
    s.line("O", 1.4, (15, 29), (18, 31), (18, 36))
    s.box("T", 17, 35, 19, 37)
    s.poly("H", (20, 26), (26, 26), (25, 31), (21, 31))
    for x, y in [(21, 23), (25, 22), (23, 20), (22, 24), (24, 24)]:
        s.oval("G", x, y, 1.5)
    for x, y in [(23, 19), (20, 22), (26, 21)]:
        s.box("K", x - 1, y - 1, x + 1, y + 1)
    return s, "NRMOTXPEGS"


def harbor(paints):
    s = Scene(paints, "I")
    for x, y, w in [(2, 3, 8), (17, 2, 9), (11, 6, 6)]:
        s.box("W", x, y, x + w, y + 2)
        s.box("W", x + 2, y - 1, x + w - 2, y)
    for i, (x, w, top, wall, roof) in enumerate([(0, 6, 13, "Y", "M"), (6, 5, 10, "R", "X"), (11, 6, 14, "W", "B"), (17, 6, 9, "A", "M"), (23, 7, 12, "L", "X")]):
        s.box(wall, x, top, x + w, 25)
        s.poly(roof, (x - 0.4, top), (x + w / 2, top - 4), (x + w + 0.4, top))
        for yy in range(top + 2, 21, 4):
            for xx in (x + 1, x + w - 2):
                s.box("N", xx, yy, xx + 1, yy + 2)
        s.box("U" if i % 2 else "E", x + w // 2 - 1, 22, x + w // 2 + 1, 25)
    s.box("S", 0, 25, 30, 27)
    for x in range(0, 30, 5):
        s.box("X", x, 26, x + 1, 30)
    s.box("B", 0, 27, 30, 40)
    for x in range(0, 30, 5):
        s.box("X", x, 27, x + 1, 29)
    for y in range(29, 40, 2):
        for x in range(-3 + y * 3 % 8, 30, 9):
            s.box("L" if y % 4 == 1 else "N", x, y, x + 4, y + 1)
    s.box("U", 7, 17, 8, 32)
    s.poly("W", (8.3, 18), (8.3, 31), (14.5, 31))
    s.poly("O", (6.7, 20), (6.7, 31), (1.5, 31))
    s.poly("R", (1, 32), (15, 32), (13, 36), (3.5, 36))
    s.box("W", 2, 33, 14, 34)
    s.poly("D", (17, 34), (29, 34), (27, 38), (19, 38))
    s.box("W", 20, 30, 25, 34)
    s.box("X", 21, 31, 22, 33)
    s.box("X", 23, 31, 24, 33)
    s.box("R", 25.5, 29, 27, 34)
    s.box("U", 22, 25, 23, 30)
    return s, "MXBNSUEDR"


def balloons(paints):
    s = Scene(paints, "I")
    for x, y, w in [(0, 12, 7), (21, 3, 8), (22, 19, 8)]:
        s.oval("W", x + w * 0.3, y, w * 0.3, 1.6)
        s.oval("W", x + w * 0.65, y - 0.4, w * 0.32, 2)
        s.box("W", x, y, x + w, y + 1.5)

    def balloon(cx, cy, r, a, b, basket=True):
        s.oval(a, cx, cy, r, r * 1.08)
        s.oval(b, cx, cy, r * 0.62, r * 1.08)
        s.oval(a, cx, cy, r * 0.24, r * 1.08)
        s.poly(a, (cx - r * 0.72, cy + r * 0.7), (cx + r * 0.72, cy + r * 0.7), (cx + 1.2, cy + r * 1.45), (cx - 1.2, cy + r * 1.45))
        s.poly(b, (cx - r * 0.4, cy + r * 0.7), (cx + r * 0.4, cy + r * 0.7), (cx + 0.6, cy + r * 1.45), (cx - 0.6, cy + r * 1.45))
        if basket:
            s.box("U", cx - 1.5, cy + r * 1.45 + 1, cx + 1.5, cy + r * 1.45 + 3)
    for x, y, w in [(0, 2, 3), (15, 15, 4), (26, 7, 4), (9, 21, 5), (16, 1, 3)]:
        s.box("W", x, y, x + w, y + 1)
        s.box("J", x + 1, y + 1, x + w + 1, y + 2)
    for x, y in [(2, 8), (18, 5), (20, 20), (28, 15), (12, 19), (1.6, 5), (19, 9)]:
        s.line("N", 0.9, (x - 1.5, y - 0.6), (x, y + 0.5), (x + 1.5, y - 0.6))
    balloon(10.5, 8.5, 6.5, "R", "Y")
    s.box("N", 4.5, 8, 16.5, 9)
    for x in range(5, 16, 2):
        s.box("W", x, 9, x + 1, 10)
    balloon(23.5, 12, 3.6, "P", "K")
    balloon(4, 20, 2.8, "B", "W")
    s.poly("F", (0, 29), (8, 25), (18, 27), (30, 23), (30, 40), (0, 40))
    s.poly("D", (16, 27), (30, 23), (30, 27), (20, 29))
    s.poly("G", (0, 33), (12, 29), (30, 31), (30, 40), (0, 40))
    for k in range(-2, 9):
        s.line("D" if k % 2 else "Y", 1.1, (4 + k * 2.1, 30), (-6 + k * 5, 41))
    s.poly("G", (12, 29), (30, 29), (30, 40), (21, 40))
    s.box("W", 21, 29, 27, 33)
    s.poly("M", (20, 29), (24, 25.5), (28, 29))
    s.box("N", 22, 30, 23, 32)
    s.box("U", 25, 30, 26, 33)
    for x, y, r in [(18, 31, 1.7), (29, 32, 1.8), (19, 37, 1.6)]:
        s.oval("D", x, y - 1, r, r * 1.2)
        s.box("U", x - 0.5, y, x + 0.5, y + 2)
    for x in range(22, 30, 2):
        s.box("W", x, 36, x + 1, 39)
    s.box("W", 22, 37, 30, 38)
    return s, "RPBDUMNG"


def stilllife(paints):
    s = Scene(paints, "Z")
    for x in range(0, 30, 6):
        s.box("A", x, 0, x + 2, 27)
    s.box("T", 0, 27, 30, 29)
    for y in range(29, 40):
        for x in range(30):
            if (x // 3 + (y - 29) // 3) % 2:
                s.box("B", x, y, x + 1, y + 1)
            else:
                s.box("W", x, y, x + 1, y + 1)
    s.box("H", 20, 1, 30, 14)
    s.box("I", 21, 2, 29, 13)
    s.oval("Y", 26.5, 4.5, 1.3)
    s.poly("S", (20.9, 10), (24, 4.5), (27, 10))
    s.poly("W", (24, 4.5), (22.8, 6.8), (25.2, 6.8))
    s.box("G", 21, 9, 29, 13)
    for x, y in [(22, 10), (24, 11), (26, 10), (28, 12), (22, 12)]:
        s.box("D", x, y, x + 1, y + 1)
    s.box("R", 26, 8, 28, 9)
    s.box("W", 26, 9, 28, 11)
    for x, y in [(21, 17), (27, 16), (28, 20), (19, 19)]:
        s.box("R", x, y, x + 1, y + 1)
        s.box("D", x, y + 1, x + 1, y + 2)
    for a, b in [((10, 20), (5, 8)), ((10, 20), (10, 5)), ((10, 20), (16, 8)), ((10, 20), (3, 14)), ((10, 20), (17, 14))]:
        s.line("D", 0.9, a, b)
    for x, y in [(6, 15), (14, 15), (8, 11), (13, 11)]:
        s.oval("G", x, y, 1.8, 1)

    def flower(cx, cy, r, petal, heart):
        for k in range(6):
            s.oval(petal, cx + cos(k * pi / 3) * r * 0.6, cy + sin(k * pi / 3) * r * 0.6, r * 0.5)
        s.oval(heart, cx, cy, r * 0.42)
    flower(10, 4.5, 3.6, "R", "Y")
    flower(4.5, 8, 3, "P", "Y")
    flower(16, 8.5, 3.2, "O", "U")
    flower(3, 14.5, 2.5, "K", "M")
    flower(17.5, 15, 2.5, "K", "M")
    s.poly("E", (7.5, 17.5), (12.5, 17.5), (12, 20), (15, 25), (14, 31), (6, 31), (5, 25), (8, 20))
    s.box("L", 7, 23, 8, 28)
    s.box("L", 6, 26, 14, 27)
    s.oval("R", 21, 24, 2.6)
    s.oval("Y", 25, 24.5, 2.4)
    s.oval("G", 23, 21, 2.3)
    s.box("U", 22.6, 17.6, 23.4, 19.6)
    s.box("W", 20, 23, 21, 24)
    s.poly("H", (17, 26), (29, 26), (27, 31), (19, 31))
    s.box("U", 17, 26, 29, 27)
    s.box("U", 20, 31, 26, 32)
    s.oval("O", 6, 35, 2.6, 2.4)
    s.box("D", 6, 32, 7, 33)
    s.poly("J", (13, 36), (23, 33.5), (23.5, 34.6), (14, 37))
    s.poly("U", (21, 33.6), (28, 32), (28.4, 33.4), (21.6, 35))
    return s, "BDREPUOGM"


ALL = [("lighthouse", lighthouse), ("lake", lake), ("window", window_cat), ("harbor", harbor), ("balloons", balloons), ("stilllife", stilllife)]


def panels(name, draw, paints) -> list[dict]:
    scene, painted = draw(paints)
    rows = ["".join(ch if ch in painted else ch.lower() for ch in row) for row in scene.cells()]
    return [{"name": f"{name}{y * 3 + x + 1}", "ground": "cream", "rows": [r[x * 10:x * 10 + 10] for r in rows[y * 10:y * 10 + 10]]}
            for y in range(4) for x in range(3)]
