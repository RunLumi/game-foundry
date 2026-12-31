"""The header art a little smaller, so that the whole sailboat lies inside Apple's safe area.
Reads ../concepts/header-a.png, writes source-header.png. The dark wall and the wet floor go on as
mirrored copies of the picture's own edges.
Usage: python3 make_header.py, then tools/store_catalog/banner_export.py."""
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
art = Image.open(HERE.parent / "concepts" / "header-a.png").convert("RGB")
W, H = art.size
SCALE = 0.86
MIDDLE = 0.472  # height of the sailboat's middle in the art
small = np.asarray(art.resize((round(W * SCALE), round(H * SCALE)), Image.LANCZOS))
left = (W - small.shape[1]) // 2
top = round(H * 0.5 - H * MIDDLE * SCALE)
pads = ((top, H - top - small.shape[0]), (left, W - left - small.shape[1]), (0, 0))
Image.fromarray(np.pad(small, pads, mode="reflect")).save(HERE / "source-header.png")
