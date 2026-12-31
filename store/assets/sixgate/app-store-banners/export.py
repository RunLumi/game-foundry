"""Exports the two App Store banners and the Google Play header art from the generated sources.
Header 3840 x 1646, search results 3840 x 2560: cropped to the exact shape, enlarged in two
steps, sharpened, with fine grain. Play header 1024 x 500: the same art with the name set in the
game's own font. Needs Pillow and NumPy. Usage: python3 export.py (from this folder)"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS = Path(__file__).resolve().parents[4] / "games/sixgate/fonts"


def fill(im: Image.Image, size: tuple[int, int], x: float = 0.5, y: float = 0.5) -> Image.Image:
    w, h = im.size
    k = max(size[0] / w, size[1] / h)
    cw, ch = size[0] / k, size[1] / k
    left, top = (w - cw) * x, (h - ch) * y
    return im.resize(size, Image.LANCZOS, box=(left, top, left + cw, top + ch))


def finish(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    half = fill(im, (size[0] * 3 // 4, size[1] * 3 // 4)).filter(ImageFilter.UnsharpMask(1.6, 80, 2))
    out = half.resize(size, Image.LANCZOS).filter(ImageFilter.UnsharpMask(2.4, 60, 2))
    a = np.asarray(out).astype(np.int16)
    a = a + np.random.default_rng(7).integers(-3, 4, a.shape[:2] + (1,), dtype=np.int16)
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")


def font(name: str, px: int, weight: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FONTS / name), px)
    axes = f.get_variation_axes()
    f.set_variation_by_axes([weight if a["maximum"] >= 700 else a["default"] for a in axes])
    return f


def play(im: Image.Image) -> Image.Image:
    art = fill(im, (1024, 500), x=1.0).convert("RGBA")
    shade = Image.new("L", art.size, 0)
    ImageDraw.Draw(shade).ellipse((520, 300, 1120, 560), fill=205)
    shade = shade.filter(ImageFilter.GaussianBlur(70))
    art = Image.composite(Image.new("RGBA", art.size, (27, 58, 38, 255)), art, shade)
    d = ImageDraw.Draw(art)
    d.text((990, 398), "Sixgate", font=font("Piazzolla-Variable.ttf", 104, 700), fill="#FBF6E8", anchor="rs")
    d.text((988, 446), "Ludo in a walled garden", font=font("SofiaSans-Variable.ttf", 36, 600), fill="#FBF6E8", anchor="rs")
    return art.convert("RGB")


header = Image.open("source-header.png").convert("RGB")
finish(header, (3840, 1646)).save("header-3840x1646.png", optimize=True)
finish(Image.open("source-search.png").convert("RGB"), (3840, 2560)).save("search-3840x2560.png", optimize=True)
play(header).save("play-header-1024x500.png", optimize=True)
for f in ("header-3840x1646.png", "search-3840x2560.png", "play-header-1024x500.png"):
    with Image.open(f) as im:
        print(f, im.size, im.mode)
