#!/usr/bin/env python3
"""Store pictures of Sliding Tiles: raw captures of the real build, hung on the game's own pink wall above its blue
bench. Run outside the sandbox, a window opens for each capture:

    python3 games/sliding-tiles/dev/store_pictures.py            # capture and frame
    python3 games/sliding-tiles/dev/store_pictures.py --frame    # frame again

Writes store/assets/sliding-tiles/v1/screenshots/{raw,framed,framed-play}/. Needs Pillow.
"""
from __future__ import annotations

import os
import random
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "games/sliding-tiles"
OUT = ROOT / "store/assets/sliding-tiles/v1/screenshots"
GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
WALL, WALL_LOW, BENCH, EDGE = (235, 201, 184), (223, 181, 161), (15, 70, 80), (10, 51, 59)
WALNUT, INK, CREAM, BRASS = (90, 53, 36), (43, 19, 16), (255, 246, 238), (242, 193, 78)
# name, state for qa.gd, ground, caption in two lines
SHOTS = [
    ("01-heron", "both+mid241", "wall", ("The 15 puzzle,", "in fine wood")),
    ("02-fox", "picture+solved195", "bench", ("In order, it is", "one piece again")),
    ("03-numbers", "numbers+mid185", "wall", ("Pictures, or", "plain numbers")),
    ("04-hint", "both+hint206", "bench", ("Hints that teach", "the method")),
    ("05-large", "both+most509", "wall", ("From 8 tiles", "up to 35")),
    ("06-boards", "books", "bench", ("540 boards,", "all of them open")),
    ("07-snail", "numbers+most360", "wall", ("Finish as a snail,", "or as a snake")),
    ("08-easy", "large+numbers+level60", "bench", ("No timer, no ads,", "large numbers")),
]
SIZES = {"framed": (1290, 2796), "framed-play": (1080, 1920)}


def font(px: int) -> ImageFont.FreeTypeFont:
    face = ImageFont.truetype(str(GAME / "fonts/Bitter-Variable.ttf"), px)
    face.set_variation_by_axes([800])
    return face


def capture(shot: tuple) -> None:
    name, state = shot[0], shot[1]
    (OUT / "raw").mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="sliding-") as home:
        subprocess.run([GODOT, "--path", str(GAME), "--script", str(ROOT / "tools/qa_shot.gd"), "--",
                        str(OUT / "raw" / f"{name}.png"), state, "848", "430", "3"],
                       env={**os.environ, "HOME": home}, capture_output=True, timeout=120, check=True)


def ground(size: tuple[int, int], kind: str) -> Image.Image:
    """Plaster with a little unevenness, or the painted bench."""
    w, h = size
    top, low = (WALL, WALL_LOW) if kind == "wall" else (BENCH, EDGE)
    image = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / h
        image.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, low)))
    image = image.resize(size)
    rng = random.Random(7)
    spots = Image.new("L", (w // 12, h // 12))
    spots.putdata([rng.randint(0, 255) for _ in range(spots.width * spots.height)])
    spots = spots.filter(ImageFilter.GaussianBlur(3)).resize(size, Image.BICUBIC).point(lambda v: max(0, min(255, (v - 128) * 6 + 128)))
    light = Image.new("RGB", size, tuple(min(255, c + 14) for c in top))
    return Image.composite(light, image, spots.point(lambda v: v // 3))


def frame(shot: tuple, folder: str) -> None:
    name, _, kind, lines = shot
    w, h = SIZES[folder]
    canvas = ground((w, h), kind)
    draw = ImageDraw.Draw(canvas)
    px = round(w * 0.098)
    while max(draw.textlength(line, font(px)) for line in lines) > w * 0.9:
        px -= 2
    y = round(h * 0.035)
    for i, line in enumerate(lines):
        ink = (INK, WALNUT)[i] if kind == "wall" else (CREAM, BRASS)[i]
        draw.text((w / 2, y), line, font=font(px), fill=ink, anchor="ma")
        y += round(px * 1.16)
    raw = Image.open(OUT / "raw" / f"{name}.png").convert("RGB")
    top = y + round(h * 0.022)
    rim = round(w * 0.022)
    scale = min((w * 0.86) / raw.width, (h - top - rim - h * 0.022) / raw.height)
    raw = raw.resize((round(raw.width * scale), round(raw.height * scale)), Image.LANCZOS)
    box = (w - raw.width) // 2, top + rim
    outer = (box[0] - rim, box[1] - rim, box[0] + raw.width + rim, box[1] + raw.height + rim)
    shadow = Image.new("L", (w, h))
    ImageDraw.Draw(shadow).rounded_rectangle([outer[0], outer[1] + rim, outer[2], outer[3] + rim], rim * 3, fill=150)
    canvas.paste((25, 8, 4), (0, 0), shadow.filter(ImageFilter.GaussianBlur(rim * 1.3)))
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle(outer, rim * 3, fill=WALNUT, outline=(124, 77, 52), width=max(2, rim // 7))
    mask = Image.new("L", raw.size)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, raw.width - 1, raw.height - 1], rim * 2, fill=255)
    canvas.paste(raw, box, mask)
    (OUT / folder).mkdir(parents=True, exist_ok=True)
    canvas.save(OUT / folder / f"{name}.png", optimize=True)


def main() -> None:
    if "--frame" not in sys.argv:
        with ThreadPoolExecutor(2) as pool:
            list(pool.map(capture, SHOTS))
    for folder in SIZES:
        for shot in SHOTS:
            frame(shot, folder)


if __name__ == "__main__":
    main()
