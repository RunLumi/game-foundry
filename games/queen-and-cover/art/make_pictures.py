"""Cuts the generated pictures to what the game and the stores use: the three portraits, the cafe strip and the icons.
Usage: uv run --with pillow python3 art/make_pictures.py
"""
from pathlib import Path

from PIL import Image

GAME = Path(__file__).resolve().parents[1]
SRC = GAME / "art" / "src"


def portraits():
    im = Image.open(SRC / "regulars.png").convert("RGB")
    third, out = im.width / 3, Image.new("RGB", (3 * 288, 288))
    side = min(third, im.height) * 0.98
    for k in range(3):
        cx, top = third * (k + 0.5), im.height * 0.5 - side * 0.5
        out.paste(im.crop((int(cx - side / 2), int(top), int(cx + side / 2), int(top + side))).resize((288, 288), Image.LANCZOS), (k * 288, 0))
    out.save(GAME / "assets" / "regulars.jpg", quality=90)


def cafe():
    im = Image.open(SRC / "cafe.png").convert("RGB")
    im.resize((1100, round(1100 * im.height / im.width)), Image.LANCZOS).save(GAME / "assets" / "cafe.jpg", quality=86)


def icons():
    im = Image.open(GAME.parents[1] / "store/assets/queen-and-cover/concepts/icon-c.png").convert("RGB").resize((1024, 1024), Image.LANCZOS)
    im.save(GAME / "icon.png")
    im.resize((432, 432), Image.LANCZOS).save(GAME / "icon_bg.png")
    Image.new("RGBA", (432, 432), (0, 0, 0, 0)).save(GAME / "icon_fg.png")


for job in (portraits, cafe, icons):
    try:
        job()
        print("made", job.__name__)
    except FileNotFoundError as e:
        print("waiting for", e.filename)
