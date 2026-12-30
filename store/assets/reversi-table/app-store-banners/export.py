"""Turn the chosen imagegen sources into the App Store banner files. Usage: export.py <folder>"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

HEADER, SEARCH = (3840, 1646), (1920, 1280)

def fit(im, size):
    w, h = im.size
    ratio = size[0] / size[1]
    cw, ch = (w, round(w / ratio)) if w / h < ratio else (round(h * ratio), h)
    x, y = (w - cw) // 2, (h - ch) // 2
    return im.crop((x, y, x + cw, y + ch)).resize(size, Image.LANCZOS)

def finish(im, grain):
    im = im.filter(ImageFilter.UnsharpMask(radius=1.6, percent=70, threshold=2))
    rng = np.random.default_rng(7)
    a = np.asarray(im, float) + rng.normal(0, grain, (im.height, im.width, 1))
    return Image.fromarray(a.clip(0, 255).round().astype("uint8"), "RGB")

def shade(im):
    """Let the felt beyond an 8 by 8 board fall into shadow; keep the lamp beam at the upper left."""
    w, h = im.size
    x, y = np.meshgrid(np.linspace(-1, 1, w), np.linspace(-1, 1, h))
    r = np.sqrt((x / 0.98) ** 2 + (y / 1.25) ** 2)
    t = ((r - 0.5) / 0.55).clip(0, 1)
    dark = 1 - 0.72 * t * t * (3 - 2 * t)
    a = np.asarray(im, float)
    warm = ((a[..., 0] - a[..., 1]) / 45).clip(0, 1)
    warm = np.asarray(Image.fromarray((warm * 255).astype("uint8")).filter(ImageFilter.GaussianBlur(w / 160)), float) / 255
    k = (dark + (1 - dark) * 0.75 * warm)[..., None]
    return Image.fromarray((a * k).clip(0, 255).astype("uint8"), "RGB")

root = Path(sys.argv[1])
header = fit(Image.open(root / "source-header.png").convert("RGB"), HEADER)
finish(shade(header), 1.6).save(root / "header-3840x1646.png")
search = fit(Image.open(root / "source-search.png").convert("RGB"), SEARCH)
finish(search, 1.0).save(root / "search-1920x1280.png")
