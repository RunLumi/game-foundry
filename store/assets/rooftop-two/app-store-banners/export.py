"""Brings the two chosen Codex pictures to Apple's banner sizes.

Header: scaled to 3840x1646. Search results: the flat sky is continued upwards by SKY pixels and as much is cut off
at the bottom, so that the three faces come closer to the safe area; then scaled to 3840x2560.
Usage: python3 export.py   (needs Pillow; reads src/, writes the two PNG files beside this script)
"""
from pathlib import Path

from PIL import Image, ImageFilter

HERE = Path(__file__).resolve().parent
SKY = 120


def scaled(im: Image.Image, size: tuple[int, int]) -> Image.Image:
    w, h = im.size
    want = size[0] / size[1]
    if w / h > want:  # cut the surplus evenly
        cut = round(h * want)
        im = im.crop(((w - cut) // 2, 0, (w - cut) // 2 + cut, h))
    else:
        cut = round(w / want)
        im = im.crop((0, (h - cut) // 2, w, (h - cut) // 2 + cut))
    return im.resize(size, Image.LANCZOS).filter(ImageFilter.UnsharpMask(radius=2.2, percent=70, threshold=2))


def main() -> None:
    scaled(Image.open(HERE / "src" / "header-b.png").convert("RGB"), (3840, 1646)).save(HERE / "header-3840x1646.png", optimize=True)
    art = Image.open(HERE / "src" / "search-c.png").convert("RGB")
    w, h = art.size
    tall = Image.new("RGB", (w, h))
    # The sky continues: a clean piece of it from beside the heads, mirrored side by side so that no seam shows.
    piece = art.crop((870, 2, 990, 2 + SKY // 2))
    both = Image.new("RGB", (240, SKY))
    for x, px in ((0, piece), (120, piece.transpose(Image.FLIP_LEFT_RIGHT))):
        both.paste(px.transpose(Image.FLIP_TOP_BOTTOM), (x, SKY // 2))
        both.paste(px, (x, 0))
    for x in range(0, w, 240):
        tall.paste(both, (x, 0))
    tall.paste(art.crop((0, 0, w, h - SKY)), (0, SKY))
    scaled(tall, (3840, 2560)).save(HERE / "search-3840x2560.png", optimize=True)


if __name__ == "__main__":
    main()
