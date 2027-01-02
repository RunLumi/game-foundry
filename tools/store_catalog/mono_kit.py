"""Drawing kit for the one-color icons of Android 13+ themed home screens.

A launcher throws the colors away and tints the alpha channel, so a design is ink (white)
and holes (nothing), never shades. Coordinates: the middle of the layer is (0, 0) and the
circle every launcher mask keeps (66 of 108 dp) has radius 50. At 48 px on the phone one
unit is about 0.45 px: keep strokes at 5 or more, gaps at 3 or more and digits at 18 or more.
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
LAYER = 432  # px, the size Godot asks for
MASK = 288  # px, the middle a launcher can show
SAFE = 50.0  # design units, the radius that is never clipped
EDGE = 51.0  # design units, as far as a corner may reach
UNIT = LAYER * 66 / 108 / 2 / SAFE  # px of the layer per design unit
OVERSAMPLE = 4
FONT = ROOT / "games/backgammon-table/fonts/AtkinsonHyperlegible-Bold.ttf"  # SIL OFL

Point = tuple[float, float]


class Mono:
    """A canvas of ink and holes. `ink=0` cuts; `halo` first clears a rim so a shape stands off what is under it."""

    def __init__(self) -> None:
        side = LAYER * OVERSAMPLE
        self.img = Image.new("L", (side, side), 0)
        self.draw = ImageDraw.Draw(self.img)
        self.angle, self.pivot = 0.0, (0.0, 0.0)

    def turn(self, degrees: float = 0.0, x: float = 0.0, y: float = 0.0) -> None:
        """Turn everything drawn from now on clockwise about (x, y); no arguments: upright again."""
        self.angle, self.pivot = math.radians(degrees), (x, y)

    def _px(self, x: float, y: float) -> Point:
        px, py = self.pivot
        c, s = math.cos(self.angle), math.sin(self.angle)
        dx, dy = x - px, y - py
        k, mid = UNIT * OVERSAMPLE, LAYER * OVERSAMPLE / 2
        return mid + (px + dx * c - dy * s) * k, mid + (py + dx * s + dy * c) * k

    def poly(self, pts: list[Point], ink: int = 1, halo: float = 0) -> None:
        if halo:
            self.line([*pts, pts[0]], halo * 2, ink=1 - ink)
        self.draw.polygon([self._px(*p) for p in pts], fill=255 * ink)

    def line(self, pts: list[Point], w: float = 6, ink: int = 1, halo: float = 0) -> None:
        """A stroke with round ends and corners."""
        if halo:
            self.line(pts, w + halo * 2, ink=1 - ink)
        r = w / 2 * UNIT * OVERSAMPLE
        px = [self._px(*p) for p in pts]
        for (x0, y0), (x1, y1) in zip(px, px[1:]):
            d = math.hypot(x1 - x0, y1 - y0) or 1
            nx, ny = (y1 - y0) / d * r, (x0 - x1) / d * r
            self.draw.polygon([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], fill=255 * ink)
        for x, y in px:
            self.draw.ellipse((x - r, y - r, x + r, y + r), fill=255 * ink)

    def disc(self, x: float, y: float, r: float, ink: int = 1, halo: float = 0) -> None:
        self.oval(x, y, r, r, ink, halo)

    def oval(self, x: float, y: float, rx: float, ry: float, ink: int = 1, halo: float = 0) -> None:
        self.poly(arc(x, y, rx, 0, 360, ry)[:-1], ink, halo)

    def ring(self, x: float, y: float, r: float, w: float = 6, ink: int = 1, halo: float = 0) -> None:
        """A circle line whose outer edge has radius r."""
        self.line(arc(x, y, r - w / 2, 0, 360), w, ink, halo)

    def box(self, x0: float, y0: float, x1: float, y1: float, r: float = 4, ink: int = 1, halo: float = 0) -> None:
        self.poly(rounded(x0, y0, x1, y1, r), ink, halo)

    def frame(self, x0: float, y0: float, x1: float, y1: float, w: float = 6, r: float = 4, halo: float = 0) -> None:
        """The outline of a box; (x0, y0, x1, y1) is its outer edge."""
        h = w / 2
        pts = rounded(x0 + h, y0 + h, x1 - h, y1 - h, max(0.5, r - h))
        self.line([*pts, pts[0]], w, halo=halo)

    def text(self, x: float, y: float, s: str, h: float, ink: int = 0) -> None:
        """A letter or digit whose capital height is h, centered on (x, y)."""
        k = UNIT * OVERSAMPLE
        font = ImageFont.truetype(str(FONT), round(h * k / 0.668))  # 0.668: capital height of the font
        side = round(h * k * 4)
        stamp = Image.new("L", (side, side), 0)
        draw = ImageDraw.Draw(stamp)
        left, top, right, bottom = draw.textbbox((0, 0), s, font=font)
        draw.text((side / 2 - (left + right) / 2, side / 2 - (top + bottom) / 2), s, font=font, fill=255)
        stamp = stamp.rotate(-math.degrees(self.angle), Image.BICUBIC)
        cx, cy = self._px(x, y)
        self.img.paste(255 * ink, (round(cx - side / 2), round(cy - side / 2)), stamp)

    # -- small pictures several games share ---------------------------------
    def heart(self, x: float, y: float, r: float, ink: int = 1) -> None:
        self.disc(x - r * 0.48, y - r * 0.3, r * 0.54, ink)
        self.disc(x + r * 0.48, y - r * 0.3, r * 0.54, ink)
        self.poly([(x - r * 0.93, y), (x, y - r * 0.5), (x + r * 0.93, y), (x, y + r)], ink)

    def spade(self, x: float, y: float, r: float, ink: int = 1) -> None:
        self.disc(x - r * 0.46, y + r * 0.2, r * 0.5, ink)
        self.disc(x + r * 0.46, y + r * 0.2, r * 0.5, ink)
        self.poly([(x - r * 0.88, y - r * 0.05), (x, y - r), (x + r * 0.88, y - r * 0.05), (x, y + r * 0.5)], ink)
        self.poly([(x, y), (x + r * 0.4, y + r), (x - r * 0.4, y + r)], ink)

    def star(self, x: float, y: float, r: float, points: int = 5, inner: float = 0.45, ink: int = 1, halo: float = 0) -> None:
        pts = []
        for i in range(points * 2):
            a, d = math.pi * i / points - math.pi / 2, r if i % 2 == 0 else r * inner
            pts.append((x + math.cos(a) * d, y + math.sin(a) * d))
        self.poly(pts, ink, halo)

    def leaf(self, x0: float, y0: float, x1: float, y1: float, fat: float = 0.5, ink: int = 1, halo: float = 0) -> None:
        """A pointed leaf from (x0, y0) to (x1, y1)."""
        dx, dy = x1 - x0, y1 - y0
        side = lambda t, k: (x0 + dx * t - dy * k * math.sin(math.pi * t) * fat / 2, y0 + dy * t + dx * k * math.sin(math.pi * t) * fat / 2)
        steps = [i / 16 for i in range(17)]
        self.poly([side(t, 1) for t in steps] + [side(t, -1) for t in reversed(steps)], ink, halo)

    def flower(self, x: float, y: float, r: float, petals: int = 5, ink: int = 1, heart: bool = True) -> None:
        for i in range(petals):
            a = 2 * math.pi * i / petals - math.pi / 2
            self.disc(x + math.cos(a) * r * 0.58, y + math.sin(a) * r * 0.58, r * 0.42, ink)
        self.disc(x, y, r * 0.5, ink)
        if heart:
            self.disc(x, y, r * 0.26, 1 - ink)

    def die(self, x: float, y: float, half: float, pips: int, degrees: float = 0, halo: float = 0) -> None:
        self.turn(degrees, x, y)
        self.box(x - half, y - half, x + half, y + half, half * 0.3, halo=halo)
        s = half * 0.52
        spots = {1: [(0, 0)], 5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)],
                 6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)]}[pips]
        for dx, dy in spots:
            self.disc(x + dx * s, y + dy * s, half * 0.19, 0)
        self.turn()

    def reach(self) -> float:
        """How far the ink gets from the middle, in design units."""
        side, far = LAYER * OVERSAMPLE, 0.0
        for y in range(0, side, 2):
            box = self.img.crop((0, y, side, y + 1)).getbbox()
            if box:
                far = max(far, math.hypot(max(side / 2 - box[0], box[2] - side / 2), y - side / 2))
        return far / (UNIT * OVERSAMPLE)

    def layer(self) -> Image.Image:
        """The finished adaptive layer: white, with the design as its alpha channel.
        A design that reaches past EDGE is made smaller, so no launcher cuts its corners."""
        size = round(LAYER * min(1.0, EDGE / self.reach()))
        alpha = Image.new("L", (LAYER, LAYER), 0)
        alpha.paste(self.img.resize((size, size), Image.LANCZOS), ((LAYER - size) // 2, (LAYER - size) // 2))
        out = Image.new("RGBA", (LAYER, LAYER), (255, 255, 255, 0))
        out.putalpha(alpha)
        return out


def arc(x: float, y: float, r: float, start: float, end: float, ry: float | None = None) -> list[Point]:
    """Points along an arc in degrees: 0 is right, 90 is down."""
    n = max(2, round(abs(end - start) / 4))
    at = [math.radians(start + (end - start) * i / n) for i in range(n + 1)]
    return [(x + math.cos(a) * r, y + math.sin(a) * (r if ry is None else ry)) for a in at]


def rounded(x0: float, y0: float, x1: float, y1: float, r: float) -> list[Point]:
    r = min(r, (x1 - x0) / 2, (y1 - y0) / 2)
    return [*arc(x1 - r, y1 - r, r, 0, 90), *arc(x0 + r, y1 - r, r, 90, 180),
            *arc(x0 + r, y0 + r, r, 180, 270), *arc(x1 - r, y0 + r, r, 270, 360)]


def smooth(pts: list[Point], closed: bool = True) -> list[Point]:
    """A soft curve through the points (Catmull-Rom)."""
    n, out = len(pts), []
    for i in range(n if closed else n - 1):
        at = (lambda k: pts[k % n]) if closed else (lambda k: pts[max(0, min(n - 1, k))])
        p0, p1, p2, p3 = at(i - 1), at(i), at(i + 1), at(i + 2)
        for s in range(12):
            t = s / 12
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)
                             for a, b, c, d in zip(p0, p1, p2, p3)))
    return out if closed else [*out, pts[-1]]


def grid(rows: int, cols: int, size: float, gap: float) -> dict[tuple[int, int], tuple[float, float, float, float]]:
    """Boxes of a centered grid, by (row, column)."""
    x0, y0 = -(cols * size + (cols - 1) * gap) / 2, -(rows * size + (rows - 1) * gap) / 2
    step = size + gap
    return {(r, c): (x0 + c * step, y0 + r * step, x0 + c * step + size, y0 + r * step + size) for r in range(rows) for c in range(cols)}


def mid(box: tuple[float, float, float, float]) -> Point:
    return (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
