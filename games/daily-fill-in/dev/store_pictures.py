#!/usr/bin/env python3
"""Store pictures of Daily Fill-In: raw captures of the real build, framed on the newsprint of our own banner, and the
Google Play header. Run outside the sandbox, a window opens for each capture:

    python3 games/daily-fill-in/dev/store_pictures.py            # capture and frame
    python3 games/daily-fill-in/dev/store_pictures.py --frame    # frame again

Writes store/assets/daily-fill-in/v1/screenshots/{raw,framed,framed-play}/ and play-feature-1024x500.png. Needs Pillow.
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
GAME = ROOT / "games/daily-fill-in"
ART = ROOT / "store/assets/daily-fill-in"
OUT = ART / "v1/screenshots"
GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
INK, MARKER, PAPER = (28, 38, 40), (249, 215, 104), (238, 230, 213)
# name, state, look, larger text, caption (the line in stars is marked)
SHOTS = [
    ("01-words", "medium", "day", 0, ["Every word is given.", "*Find its place.*"]),
    ("02-numbers", "number", "day", 0, ["Or play", "*with numbers.*"]),
    ("03-hints", "hint1", "day", 0, ["Hints say where,", "*and why.*"]),
    ("04-large", "large", "day", 0, ["Real puzzle size,", "*up to 11 × 11.*"]),
    ("05-finished", "solved", "day", 0, ["Done.", "*Here is your stamp.*"]),
    ("06-papers", "papers", "day", 0, ["1,200 papers, and", "*a new one every day.*"]),
    ("07-evening", "numberlarge", "night", 0, ["For late evenings:", "*a dark page.*"]),
    ("08-larger", "small", "day", 1, ["No timer, no ads.", "*Larger text.*"]),
]
SIZES = {"framed": (1290, 2796), "framed-play": (1080, 1920)}


def font(px: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(GAME / "fonts/Fraunces-Variable.ttf"), px)
    values = {"Optical Size": 144, "Weight": 740, "Softness": 20, "Wonky": 0}
    f.set_variation_by_axes([values.get(a["name"].decode() if isinstance(a["name"], bytes) else a["name"], a["default"]) for a in f.get_variation_axes()])
    return f


def capture(shot: tuple) -> None:
    name, state, look, large, _ = shot
    with tempfile.TemporaryDirectory(prefix="fill-in-") as tmp:
        subprocess.run([GODOT, "--path", str(GAME), "--script", "res://dev/shots.gd", "--", tmp, "430x848", "3", look, "en", str(large), state],
                       env={**os.environ, "HOME": tmp}, capture_output=True, timeout=120, check=True)
        (OUT / "raw").mkdir(parents=True, exist_ok=True)
        os.replace(Path(tmp) / f"{state}.png", OUT / "raw" / f"{name}.png") if os.stat(tmp).st_dev == os.stat(OUT).st_dev \
            else (OUT / "raw" / f"{name}.png").write_bytes((Path(tmp) / f"{state}.png").read_bytes())


def newsprint(size: tuple[int, int], night: bool) -> Image.Image:
    """Plain paper with the fibre of the photographed page: an empty square of it, mirrored into a seamless tile."""
    src = Image.open(ART / "app-store-banners/source-search.png").convert("L").crop((985, 455, 1115, 585)).resize((520, 520), Image.LANCZOS)
    low = src.filter(ImageFilter.GaussianBlur(60))
    tile = Image.new("L", (1040, 1040))
    flat = Image.new("L", src.size)
    flat.putdata([max(0, min(255, 128 + int((a - b) * 1.5))) for a, b in zip(src.tobytes(), low.tobytes())])
    for x in (0, 1):
        for y in (0, 1):
            t = flat.transpose(Image.FLIP_LEFT_RIGHT) if x else flat
            tile.paste(t.transpose(Image.FLIP_TOP_BOTTOM) if y else t, (x * 520, y * 520))
    grain = Image.new("L", size)
    for x in range(0, size[0], 1040):
        for y in range(0, size[1], 1040):
            grain.paste(tile, (x, y))
    base = Image.new("RGB", size, (33, 31, 28) if night else PAPER)
    dark = Image.new("RGB", size, (20, 19, 17) if night else (203, 190, 164))
    return Image.composite(base, dark, grain.point(lambda v: min(255, int(v * 1.25) + 60)))


def stroke(canvas: Image.Image, box: tuple[float, float, float, float], seed: int) -> None:
    """One pull of a felt marker: slightly slanted, its ends uneven, its overlaps a little darker."""
    rng = random.Random(seed)
    x0, y0, x1, y1 = box
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    h = y1 - y0
    bands = 5
    for k in range(bands):
        top = y0 + h * k / bands
        a, b = x0 - rng.uniform(0.05, 0.35) * h, x1 + rng.uniform(0.05, 0.35) * h
        d.polygon([(a, top + h * 0.05), (b, top - h * 0.04), (b + h * 0.05, top + h / bands + h * 0.05), (a + h * 0.04, top + h / bands + h * 0.13)], fill=(*MARKER, 255))
    for k in range(1, bands):
        y = y0 + h * k / bands + h * 0.05
        d.line([(x0, y), (x1, y - h * 0.08)], fill=(243, 205, 84, 255), width=max(2, int(h * 0.05)))
    canvas.paste(layer.filter(ImageFilter.GaussianBlur(h * 0.012)), (0, 0), layer.filter(ImageFilter.GaussianBlur(h * 0.012)))


def frame(shot: tuple, kind: str) -> None:
    name, _, look, _, caption = shot
    w, h = SIZES[kind]
    u = w / 1290
    night = look == "night"
    page = newsprint((w, h), night)
    d = ImageDraw.Draw(page)
    px = round((118 if kind == "framed" else 104) * u)
    f = font(px)
    while max(d.textlength(t.strip("*"), font=f) for t in caption) > w - 130 * u:
        px -= 2
        f = font(px)
    y = round((118 if kind == "framed" else 72) * u)
    for i, line in enumerate(caption):
        text = line.strip("*")
        x = (w - d.textlength(text, font=f)) / 2
        if line.startswith("*"):
            stroke(page, (x - 18 * u, y + px * 0.16, x + d.textlength(text, font=f) + 18 * u, y + px * 1.16), i + len(name))
            d = ImageDraw.Draw(page)
        d.text((x, y), text, font=f, fill=INK if line.startswith("*") or not night else (244, 236, 220))
        y += round(px * 1.28)
    top = y + round(70 * u)
    raw = Image.open(OUT / "raw" / f"{name}.png").convert("RGB")
    sw = round(w * 0.875) if kind == "framed" else round((h - top - 40 * u) * raw.width / raw.height)
    sh = round(sw * raw.height / raw.width)
    shot_img = raw.resize((sw, sh), Image.LANCZOS)
    mask = Image.new("L", (sw * 2, sh * 2), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw * 2 - 1, sh * 2 - 1), radius=round(132 * u), fill=255)
    mask = mask.resize((sw, sh), Image.LANCZOS)
    x = (w - sw) // 2
    edge = round(13 * u)
    shade = Image.new("L", (w, h), 0)
    ImageDraw.Draw(shade).rounded_rectangle((x - edge, top + 34 * u, x + sw + edge, top + sh + 40 * u), radius=round(74 * u), fill=120)
    page.paste((12, 14, 15), (0, 0), shade.filter(ImageFilter.GaussianBlur(44 * u)))
    ImageDraw.Draw(page).rounded_rectangle((x - edge, top - edge, x + sw + edge, top + sh + edge), radius=round(78 * u), fill=(96, 90, 78) if night else INK)
    page.paste(shot_img, (x, top), mask)
    (OUT / kind).mkdir(parents=True, exist_ok=True)
    page.save(OUT / kind / f"{name}.png")


def play_header() -> None:
    """The banner's sunrise with the name of the game in its sky."""
    im = Image.open(ART / "app-store-banners/source-header.png").convert("RGB")
    w, h = im.size
    cw = round(h * 1024 / 500)
    im = im.crop(((w - cw) // 2 + 10, 0, (w - cw) // 2 + 10 + cw, h)).resize((1024, 500), Image.LANCZOS)
    d = ImageDraw.Draw(im)
    f = font(92)
    text = "Daily Fill-In"
    d.text(((1024 - d.textlength(text, font=f)) / 2, 26), text, font=f, fill=INK)
    im.save(ART / "v1/play-feature-1024x500.png")


def main(argv: list[str]) -> int:
    if "--frame" not in argv:
        for old in OUT.glob("*/*.png"):
            old.unlink()
        with ThreadPoolExecutor(3) as pool:
            list(pool.map(capture, SHOTS))
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(lambda job: frame(*job), [(s, k) for s in SHOTS for k in SIZES]))
    play_header()
    print("pictures:", len(list(OUT.glob("*/*.png"))))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
