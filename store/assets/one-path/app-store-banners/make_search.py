"""The search art with a smaller boat, nearer to Apple's safe area. The wall goes on as mirrored
copies of its own edge, which may not be higher than the dark margin above the mast: that sets SCALE.
Usage: python3 make_search.py, then tools/store_catalog/banner_export.py."""
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
art = Image.open(HERE.parent / "concepts" / "search-a.png").convert("RGB")
W, H = art.size
SCALE = 0.87
MIDDLE = 0.478  # height of the boat's middle in the art
small = np.asarray(art.resize((round(W * SCALE), round(H * SCALE)), Image.LANCZOS))
left = (W - small.shape[1]) // 2
top = round(H * 0.5 - H * MIDDLE * SCALE)
pads = ((top, H - top - small.shape[0]), (left, W - left - small.shape[1]), (0, 0))
Image.fromarray(np.pad(small, pads, mode="reflect")).save(HERE / "source-search.png")
