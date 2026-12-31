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


def finish(im, grain):
    im = im.filter(ImageFilter.UnsharpMask(radius=2.0, percent=75, threshold=2))
    rng = np.random.default_rng(7)
    a = np.asarray(im, float) + rng.normal(0, grain, (im.height, im.width, 1))
    return Image.fromarray(a.clip(0, 255).round().astype("uint8"), "RGB")


if __name__ == "__main__":
    root = Path(sys.argv[1])
    finish(fit(Image.open(root / "source-header.png").convert("RGB"), HEADER), 1.6).save(root / "header-3840x1646.png")
    # A little closer, so that the faces can be read at the size of a search result.
    search = Image.open(root / "source-search.png").convert("RGB").crop((106, 92, 106 + 1335, 92 + 890))
    finish(fit(search, SEARCH), 1.2).save(root / "search-3840x2560.png")
