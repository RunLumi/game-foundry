"""Exports the two App Store banners from the generated sources. Needs Pillow and NumPy.
Header: the source is set at 90 % inside the frame with mirrored edges, so that the yard, the
gate, the pawn and the die all lie inside Apple's safe area (1646 x 661 at 1097, 493), then
enlarged to 3840 x 1646 and sharpened. Search: enlarged to 1920 x 1280 and sharpened.
Usage: python3 export.py"""
from PIL import Image, ImageFilter
import numpy as np

def finish(im, size):
    im = im.resize(size, Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=2.2, percent=70, threshold=2))
    a = np.asarray(im).astype(np.int16)
    rng = np.random.default_rng(7)
    a += rng.integers(-3, 4, a.shape[:2] + (1,), dtype=np.int16)  # fine grain hides the enlargement
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), "RGB")

src = Image.open("source-header.png").convert("RGB")
w, h = src.size
k = 0.9
px, py = int(w * (1 - k) / 2 / k), int(h * (1 - k) / 2 / k)
a = np.asarray(src)
a = np.pad(a, ((py, py), (px, px), (0, 0)), mode="reflect")
finish(Image.fromarray(a), (3840, 1646)).save("header-3840x1646.png")
finish(Image.open("source-search.png").convert("RGB"), (1920, 1280)).save("search-1920x1280.png")
for f in ("header-3840x1646.png", "search-1920x1280.png"):
    im = Image.open(f); print(f, im.size, im.mode)
