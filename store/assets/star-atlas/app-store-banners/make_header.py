"""The header art with the crown smaller and in the middle, inside Apple's safe area.
Reads ../concepts/header-b.jpg, writes source-header.png. The sky round the smaller picture is made of turned copies of its own.
Usage: python3 make_header.py, then tools/store_catalog/banner_export.py."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
art = Image.open(HERE.parent / "concepts" / "header-b.jpg").convert("RGB")
W, H = art.size
FLOOR = 578  # the board and its small crowns begin below this row
CLEAR = 118  # above this row there are only small stars
CROWN = (970, 296)  # middle of the crown in the art
SCALE = 0.72
sky = art.crop((0, 0, W, FLOOR - 6))
small = np.asarray(sky.resize((round(W * SCALE), round(sky.height * SCALE)), Image.LANCZOS))
left, top = round(W / 2 - CROWN[0] * SCALE), round(H / 2 - CROWN[1] * SCALE)
right, bottom = W - left - small.shape[1], H - top - small.shape[0]
stars = small[: round(CLEAR * SCALE)]
above = np.concatenate([stars[:, ::-1], stars[::-1, ::-1], stars[::-1]])[-top:]  # turned copies of the star-only rows
small = np.concatenate([above, small])
canvas = Image.fromarray(np.pad(small, ((0, bottom), (left, right), (0, 0)), mode="reflect"))
floor = art.crop((0, FLOOR, W, H))
fade = Image.new("L", floor.size, 255)
fade.paste(0, (0, 0, W, 8))
canvas.paste(floor, (0, FLOOR), fade.filter(ImageFilter.GaussianBlur(5)))
canvas.save(HERE / "source-header.png")
