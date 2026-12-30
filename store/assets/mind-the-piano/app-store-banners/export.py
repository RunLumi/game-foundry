"""Turn the chosen imagegen sources into the App Store banner files. Usage: export.py <folder>
Safe areas: header 1646 x 661 at 1097, 493 of 3840 x 1646; search 2168 x 1030 at 836, 765 of 3840 x 2560."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HEADER, SEARCH = (3840, 1646), (3840, 2560)


def fit(im, size):
    w, h = im.size
    ratio = size[0] / size[1]
    cw, ch = (w, round(w / ratio)) if w / h < ratio else (round(h * ratio), h)
    x, y = (w - cw) // 2, (h - ch) // 2
    return im.crop((x, y, x + cw, y + ch)).resize(size, Image.LANCZOS)


def on_wall(im, size, scale, down):
    """The room stands on a plain wall: shrink the picture and carry its edge colour on to the new rim."""
    w, h = round(size[0] * scale), round(size[1] * scale)
    art = np.asarray(fit(im, size).resize((w, h), Image.LANCZOS))
    left = (size[0] - w) // 2
    top = (size[1] - h) // 2 + down
    pad = ((top, size[1] - h - top), (left, size[0] - w - left), (0, 0))
    wide = Image.fromarray(np.pad(art, pad, mode="edge"))
    soft = wide.filter(ImageFilter.GaussianBlur(70))
    keep = Image.new("L", size, 0)
    keep.paste(255, (left + 60, top + 12, left + w - 60, top + h - 12))
    return Image.composite(wide, soft, keep.filter(ImageFilter.GaussianBlur(5)))


def finish(im, grain):
    im = im.filter(ImageFilter.UnsharpMask(radius=2.0, percent=75, threshold=2))
    rng = np.random.default_rng(7)
    a = np.asarray(im, float) + rng.normal(0, grain, (im.height, im.width, 1))
    return Image.fromarray(a.clip(0, 255).round().astype("uint8"), "RGB")


if __name__ == "__main__":
    root = Path(sys.argv[1])
    finish(fit(Image.open(root / "source-header.png").convert("RGB"), HEADER), 1.6).save(root / "header-3840x1646.png")
    finish(on_wall(Image.open(root / "source-search.png").convert("RGB"), SEARCH, 0.86, 130), 1.2).save(root / "search-3840x2560.png")
