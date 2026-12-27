#!/usr/bin/env python3
"""Google Play header, 1024 x 500: a real puzzle board from the store captures, and the game's name in its own font.

Usage: python3 games/four-in-a-row-table/tools/make_header.py   (needs Pillow; run tools/brand/store_shots.py first)
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[3]
V1 = ROOT / "store/assets/four-in-a-row-table/v1"
FONTS = ROOT / "games/four-in-a-row-table/fonts"
K = 2


def main() -> None:
    raw = Image.open(next((V1 / "screenshots/raw").glob("*-puzzle_done.png"))).convert("RGB")
    w, h = raw.size
    # The board is the only wide block of its own color: find its rows by the rim at the left edge.
    page = raw.getpixel((w // 2, h - 20))
    rows = [y for y in range(h // 6, h) if sum(abs(a - b) for a, b in zip(raw.getpixel((w // 40, y)), page)) > 24]
    board = raw.crop((0, rows[0] - 40, w, rows[-1] + 40))
    img = Image.new("RGB", (1024 * K, 500 * K), page)
    bw = 560 * K
    board = board.resize((bw, board.height * bw // board.width), Image.LANCZOS)
    img.paste(board, (1024 * K - bw - 8 * K, (500 * K - board.height) // 2))
    d = ImageDraw.Draw(img)
    title = ImageFont.truetype(str(FONTS / "Arvo-Bold.ttf"), 64 * K)
    small = ImageFont.truetype(str(FONTS / "Lato-Bold.ttf"), 28 * K)
    for i, line in enumerate(("Four in", "a Row", "Table")):
        d.text((48 * K, (118 + i * 74) * K), line, font=title, fill="#F6EBD3", anchor="lm")
    d.rounded_rectangle([50 * K, 316 * K, 120 * K, 322 * K], 3 * K, fill="#F26B5B")
    d.text((48 * K, 356 * K), "2 players or 6 levels", font=small, fill="#F6EBD3", anchor="lm")
    d.text((48 * K, 394 * K), "and 150 puzzles", font=small, fill="#F6EBD3", anchor="lm")
    out = V1 / "play-feature-1024x500.png"
    img.resize((1024, 500), Image.LANCZOS).save(out, optimize=True)
    print("wrote", out.relative_to(ROOT))


if __name__ == "__main__":
    main()
