"""Compose the two App Store banners: Codex-painted table backgrounds (src/*-bg.png) with the
game's own cards and peg (rendered by games/kitchen-cassino/art/render_banner_parts.gd).

Usage: python src/compose.py <parts dir>
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
PARTS = Path(sys.argv[1])
PAPER, INK = (0xFA, 0xF4, 0xE6, 255), (0x1F, 0x2A, 0x2B, 255)


def part(name: str, height: int) -> Image.Image:
    img = Image.open(PARTS / f"{name}.png").convert("RGBA")
    return img.resize((round(img.width * height / img.height), height), Image.LANCZOS)


def paste(base: Image.Image, item: Image.Image, cx: float, cy: float, angle: float = 0.0) -> None:
    turned = item.rotate(angle, expand=True, resample=Image.BICUBIC)
    at = (round(cx - turned.width / 2), round(cy - turned.height / 2))
    soft = Image.new("RGBA", base.size, (0, 0, 0, 0))
    soft.paste((0, 0, 0, 120), (at[0] + 26, at[1] + 36), turned.getchannel("A"))
    base.alpha_composite(soft.filter(ImageFilter.GaussianBlur(24)))
    layer = Image.new("RGBA", base.size, (0, 0, 0, 0))
    layer.paste(turned, at)
    base.alpha_composite(layer)


def sign(kind: str, side: int) -> Image.Image:
    """A cream paper tag with a drawn = or +."""
    k = 4
    s = side * k
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([0, 0, s - 1, s - 1], fill=PAPER)
    bar, half = s * 0.1, s * 0.26
    mid = s / 2
    rows = (mid - s * 0.12, mid + s * 0.12) if kind == "=" else (mid,)
    for y in rows:
        d.rounded_rectangle([mid - half, y - bar / 2, mid + half, y + bar / 2], radius=bar / 2, fill=INK)
    if kind == "+":
        d.rounded_rectangle([mid - bar / 2, mid - half, mid + bar / 2, mid + half], radius=bar / 2, fill=INK)
    return img.resize((side, side), Image.LANCZOS)


def narrow(bg: Image.Image, width: int, seam: int = 160) -> Image.Image:
    """Take a slab out of the empty, repeating middle, so both ends of the table stay whole."""
    half = width // 2
    left = bg.crop((0, 0, half + seam, bg.height))
    want = left.crop((half, 0, half + seam, bg.height)).convert("L").resize((seam, 64))
    target = bg.width - half

    def cost(start: int) -> int:
        have = bg.crop((start, 0, start + seam, bg.height)).convert("L").resize((seam, 64))
        return sum(ImageChops.difference(want, have).tobytes())

    start = min(range(target - 70, target + 70), key=cost)
    out = Image.new("RGB", (width, bg.height))
    out.paste(left, (0, 0))
    right = bg.crop((start, 0, bg.width, bg.height))
    if right.width != width - half:
        right = right.resize((width - half, bg.height), Image.LANCZOS)
    mask = Image.new("L", right.size, 255)
    ramp = Image.linear_gradient("L").rotate(90).resize((seam, bg.height))
    mask.paste(ramp, (0, 0))
    out.paste(right, (half, 0), mask)
    return out


def header() -> None:
    bg = Image.open(HERE / "header-bg.png").convert("RGB")
    bg = bg.resize((round(bg.width * 1646 / bg.height), 1646), Image.LANCZOS)
    img = narrow(bg, 3840).convert("RGBA")
    # The build: a five and a three held by the peg, and the eight that will take them.
    paste(img, part("card-5d", 560), 1625, 885, 9)
    paste(img, part("card-3c", 560), 1840, 885, -5)
    paste(img, part("peg", 390), 1742, 708, -4)
    paste(img, part("card-8s", 560), 2310, 865, -10)
    img.convert("RGB").save(HERE.parent / "header-3840x1646.png", optimize=True)


def search() -> None:
    img = Image.open(HERE / "search-bg.png").convert("RGB").resize((3840, 2560), Image.LANCZOS)
    img = img.filter(ImageFilter.UnsharpMask(radius=2.5, percent=70)).convert("RGBA")
    y, h = 1310, 790
    for x, name, angle in ((1165, "card-8s", 4), (1920, "card-5d", -3), (2675, "card-3c", 3)):
        paste(img, part(name, h), x, y, angle)
    paste(img, sign("=", 230), 1542, y)
    paste(img, sign("+", 230), 2297, y)
    img.convert("RGB").resize((1920, 1280), Image.LANCZOS).save(HERE.parent / "search-1920x1280.png", optimize=True)


header()
search()
