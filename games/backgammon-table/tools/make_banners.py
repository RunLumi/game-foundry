#!/usr/bin/env python3
"""Store banners for Backgammon Table from the art in store/assets/backgammon-table/concepts:
the App Store product page header (3840 x 1646) and search results image (3840 x 2560), both
without words, and the Google Play header (1024 x 500) with the name in the game's own fonts.

Usage: python3 games/backgammon-table/tools/make_banners.py   (needs Pillow)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "store/assets/backgammon-table/concepts"
OUT = ROOT / "store/assets/backgammon-table/v1"
BANNERS = ROOT / "store/assets/backgammon-table/app-store-banners"
FONTS = ROOT / "games/backgammon-table/fonts"


def cover(img: Image.Image, w: int, h: int, x: float = 0.5) -> Image.Image:
    """The largest crop with the shape w:h (x: where it sits from left to right), enlarged."""
    cw = min(img.width, round(img.height * w / h))
    ch = min(img.height, round(cw * h / w))
    left, top = round((img.width - cw) * x), (img.height - ch) // 2
    out = img.crop((left, top, left + cw, top + ch)).resize((w, h), Image.LANCZOS)
    return out.filter(ImageFilter.UnsharpMask(2.2, 70, 2)) if w > img.width else out


def main() -> None:
    BANNERS.mkdir(parents=True, exist_ok=True)
    header = Image.open(ART / "header-c.png").convert("RGB")
    search = Image.open(ART / "search-c.png").convert("RGB")
    cover(header, 3840, 1646).save(BANNERS / "header-3840x1646.png", optimize=True)
    cover(search, 3840, 2560).save(BANNERS / "search-3840x2560.png", optimize=True)
    k = 2
    play = cover(header, 1024 * k, 500 * k, 1.0)
    d = ImageDraw.Draw(play)
    title = ImageFont.truetype(str(FONTS / "Alegreya-Variable.ttf"), 74 * k)
    title.set_variation_by_axes([700])
    sub = ImageFont.truetype(str(FONTS / "AtkinsonHyperlegible-Bold.ttf"), 27 * k)
    d.text((984 * k, 62 * k), "Backgammon Table", font=title, fill="#F4E8D2", anchor="rm")
    d.text((982 * k, 118 * k), "Dice you can check. Offline.", font=sub, fill="#E3B04B", anchor="rm")
    play.resize((1024, 500), Image.LANCZOS).save(OUT / "play-feature-1024x500.png", optimize=True)
    for f in (BANNERS / "header-3840x1646.png", BANNERS / "search-3840x2560.png", OUT / "play-feature-1024x500.png"):
        print(f.name, Image.open(f).size, f.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
