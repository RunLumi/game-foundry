"""Turn the chosen image_gen sources into App Store banner files.

Usage: python3 tools/brand/export_banners.py <store/assets/<slug>/app-store-banners> ...
Crops to Apple's shape, enlarges, sharpens lightly and adds fine grain. Needs Pillow and NumPy.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

SIZES = {"header": (3840, 1646), "search": (1920, 1280)}


def fit(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    w, h = im.size
    ratio = size[0] / size[1]
    cw, ch = (w, round(w / ratio)) if w / h < ratio else (round(h * ratio), h)
    x, y = (w - cw) // 2, (h - ch) // 2
    return im.crop((x, y, x + cw, y + ch)).resize(size, Image.LANCZOS)


def finish(im: Image.Image, grain: float) -> Image.Image:
    im = im.filter(ImageFilter.UnsharpMask(radius=1.6, percent=70, threshold=2))
    noise = np.random.default_rng(7).normal(0, grain, (im.height, im.width, 1))
    return Image.fromarray((np.asarray(im, float) + noise).clip(0, 255).round().astype("uint8"), "RGB")


def main(folders: list[str]) -> None:
    for folder in map(Path, folders):
        for kind, size in SIZES.items():
            source = Image.open(folder / f"source-{kind}.png").convert("RGB")
            out = folder / f"{kind}-{size[0]}x{size[1]}.png"
            finish(fit(source, size), 1.6 if kind == "header" else 1.0).save(out)
            print(out)


if __name__ == "__main__":
    main(sys.argv[1:])
