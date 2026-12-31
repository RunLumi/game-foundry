"""Turn chosen imagegen pictures into the two App Store banner files.

Usage: python3 tools/store_catalog/banner_export.py store/assets/<slug>/app-store-banners
Reads source-header.png and source-search.png in that folder; writes header-3840x1646.png and search-1920x1280.png.
Needs Pillow and NumPy. It centre-crops to Apple's shape, enlarges, sharpens and adds fine grain.
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

BANNERS = {"header": ((3840, 1646), 1.6), "search": ((1920, 1280), 1.0)}  # size, grain


def fit(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    w, h = im.size
    ratio = size[0] / size[1]
    cw, ch = (w, round(w / ratio)) if w / h < ratio else (round(h * ratio), h)
    x, y = (w - cw) // 2, (h - ch) // 2
    return im.crop((x, y, x + cw, y + ch)).resize(size, Image.LANCZOS)


def finish(im: Image.Image, grain: float) -> Image.Image:
    """Sharpen edges only. Enlarged cloth and wood texture turns wormy, so plain areas are smoothed and get even grain."""
    scale = im.width / 1920
    smooth = im.filter(ImageFilter.GaussianBlur(1.7 * scale))
    sharp = im.filter(ImageFilter.UnsharpMask(radius=1.6, percent=70, threshold=2))
    soft = np.asarray(im.convert("L").filter(ImageFilter.GaussianBlur(1.2 * scale)), float)
    gy, gx = np.gradient(soft)
    edge = Image.fromarray((np.hypot(gx, gy) * scale * 14).clip(0, 255).astype("uint8"))
    edge = edge.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2 * scale))
    k = ((np.asarray(edge, float) - 40) / 90).clip(0.12, 1)[..., None]
    noise = np.random.default_rng(7).normal(0, 1, (im.height, im.width, 1)) * grain * (2.2 - 1.2 * k)
    mixed = np.asarray(sharp, float) * k + np.asarray(smooth, float) * (1 - k) + noise
    return Image.fromarray(mixed.clip(0, 255).round().astype("uint8"), "RGB")


def main(argv: list[str]) -> None:
    if len(argv) != 1:
        raise SystemExit(__doc__)
    root = Path(argv[0])
    for name, (size, grain) in BANNERS.items():
        source = root / f"source-{name}.png"
        if not source.is_file():
            raise SystemExit(f"missing {source}")
        with Image.open(source) as im:
            finish(fit(im.convert("RGB"), size), grain).save(root / f"{name}-{size[0]}x{size[1]}.png")


if __name__ == "__main__":
    main(sys.argv[1:])
