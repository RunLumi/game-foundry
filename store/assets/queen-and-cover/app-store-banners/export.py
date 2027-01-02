"""Brings the two chosen Codex pictures to Apple's banner sizes.
Usage: python3 export.py   (needs Pillow; reads src/, writes the two PNG files beside this script)
"""
from pathlib import Path

from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent


def scaled(name: str, size: tuple[int, int]) -> None:
    im = Image.open(HERE / "src" / f"{name}.png").convert("RGB")
    w, h = im.size
    want = size[0] / size[1]
    cw, ch = (round(h * want), h) if w / h > want else (w, round(w / want))
    im = im.crop(((w - cw) // 2, (h - ch) // 2, (w - cw) // 2 + cw, (h - ch) // 2 + ch))
    im = im.resize(size, Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=2.2, percent=70, threshold=2))
    im.save(HERE / f"{name.split('-')[0]}-{size[0]}x{size[1]}.png", optimize=True)


scaled("header-b", (3840, 1646))
scaled("search-a", (3840, 2560))
