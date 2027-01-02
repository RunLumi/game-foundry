#!/usr/bin/env python3
"""Store pictures of Slowstep: raw captures of the real game on a sheet washed with one of its own paintings. Run
outside the sandbox, a window opens for each capture:
    python3 games/slowstep/dev/store_pictures.py [--frame]      # --frame: frame again only
Writes store/assets/slowstep/v1/screenshots/{raw,framed,framed-play}/."""
import os, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

ROOT = Path(__file__).resolve().parents[3]
GAME = ROOT / "games/slowstep"
OUT = ROOT / "store/assets/slowstep/v1/screenshots"
GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
PAPER, INK, RED = (241, 236, 219), (34, 38, 42), (168, 50, 31)
# name, state for tools/shot.gd, painting behind, caption in two lines
SHOTS = [
    ("01-maples", "walk20-13-20-1", 20, ("Walk slowly.", "A painting blooms.")),
    ("02-snow", "walk4-20-20-1", 4, ("Every step is", "one brush mark.")),
    ("03-circle", "walk18-22-40-1", 18, ("Step when", "the circle closes.")),
    ("04-gallery", "gallery", 9, ("24 ink paintings", "to find.")),
    ("05-well", "painting", 10, ("Every walk hangs", "in your Gallery.")),
    ("06-lengths", "new", 14, ("20, 40 or 80 steps,", "at three paces.")),
    ("07-large", "large+walk15-14-20", 15, ("One big button,", "large text.")),
    ("08-moon", "walk23-40-40-1", 23, ("No ads, no streaks,", "nothing to buy.")),
]
SIZES = {"framed": (1290, 2796), "framed-play": (1080, 1920)}


def capture(shot):
    (OUT / "raw").mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="slowstep-") as home:
        subprocess.run([GODOT, "--path", str(GAME), "--windowed", "--resolution", "200x200", "--script", "res://tools/shot.gd", "--",
                        str(OUT / "raw"), "430x860", "3", f"{shot[1]}={shot[0]}"],
                       env={**os.environ, "HOME": home}, capture_output=True, timeout=120, check=True)


def frame(shot, folder):
    name, _, picture, lines = shot
    w, h = SIZES[folder]
    back = ImageOps.fit(Image.open(GAME / f"art/full/{picture:02d}.webp").convert("RGB"), (w, h), Image.LANCZOS)
    back = Image.blend(Image.new("RGB", (w, h), PAPER), back.filter(ImageFilter.GaussianBlur(w * 0.004)), 0.5)
    px = round(w * 0.1)
    face = lambda s: ImageFont.truetype(str(GAME / "fonts/ZenAntique-Latin.ttf"), s)
    while max(face(px).getlength(t) for t in lines) > w * 0.9: px -= 2
    y = round(h * 0.034); foot = y + round(px * 2.4)
    # Plain paper where the words stand, running out into the painting.
    fade = Image.new("L", (1, h)); fade.putdata([255 if i < foot else max(0, round(255 * (1 - (i - foot) / (h * 0.16)))) for i in range(h)])
    canvas = Image.composite(Image.new("RGB", (w, h), PAPER), back, fade.resize((w, h)))
    d = ImageDraw.Draw(canvas)
    for i, t in enumerate(lines):
        d.text((w / 2, y + i * round(px * 1.14)), t, font=face(px), fill=(INK, RED)[i], anchor="ma")
    raw = Image.open(OUT / "raw" / f"{name}.png").convert("RGB")
    top = foot + round(h * 0.014); rim = round(w * 0.013)
    scale = min(w * 0.86 / raw.width, (h - top - rim - h * 0.02) / raw.height)
    raw = raw.resize((round(raw.width * scale), round(raw.height * scale)), Image.LANCZOS)
    x = (w - raw.width) // 2; box = [x - rim, top, x + raw.width + rim, top + raw.height + 2 * rim]; r = round(w * 0.055)
    shade = Image.new("L", (w, h)); ImageDraw.Draw(shade).rounded_rectangle([box[0], box[1] + rim * 2, box[2], box[3] + rim * 2], r, fill=150)
    canvas.paste((20, 24, 16), (0, 0), shade.filter(ImageFilter.GaussianBlur(rim * 2.4)))
    ImageDraw.Draw(canvas).rounded_rectangle(box, r, fill=INK)
    mask = Image.new("L", raw.size); ImageDraw.Draw(mask).rounded_rectangle([0, 0, raw.width - 1, raw.height - 1], r - rim, fill=255)
    canvas.paste(raw, (x, top + rim), mask)
    (OUT / folder).mkdir(parents=True, exist_ok=True); canvas.save(OUT / folder / f"{name}.png", optimize=True)


if __name__ == "__main__":
    if "--frame" not in sys.argv:
        with ThreadPoolExecutor(2) as pool: list(pool.map(capture, SHOTS))
    with ThreadPoolExecutor(4) as pool: list(pool.map(lambda a: frame(*a), [(s, f) for f in SIZES for s in SHOTS]))
