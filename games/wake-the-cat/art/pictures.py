"""The icon: one cat, half of it still asleep in the shade, half awake in the sun. Both halves are painted by the game's
own drawing code (pictures.gd). Usage: python3 games/wake-the-cat/art/pictures.py   (needs Pillow and Godot 4.7.2)"""
import os
import subprocess
import tempfile
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

GAME = Path(__file__).resolve().parents[1]
OUT = GAME.parents[1] / "store/assets/wake-the-cat/concepts"
GODOT = os.environ.get("GODOT", "/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot")
with tempfile.TemporaryDirectory() as tmp:
    subprocess.run([GODOT, "--path", str(GAME), "--script", "res://art/pictures.gd", "--", tmp], env={**os.environ, "HOME": tmp}, check=True, capture_output=True, timeout=60)
    asleep, awake = (Image.open(f"{tmp}/half-{k}.png").convert("RGB") for k in ("asleep", "awake"))
S = asleep.width
u = S / 1024
top, low = 640 * u, 430 * u  # where the edge of the sunlight crosses the upper and lower rim
mask = Image.new("L", (S, S), 0)
ImageDraw.Draw(mask).polygon([(top, 0), (S, 0), (S, S), (low, S)], fill=255)
icon = Image.composite(awake, asleep, mask.filter(ImageFilter.GaussianBlur(1.5 * u)))
edge = Image.new("L", (S, S), 0)
ImageDraw.Draw(edge).line([(top, -9), (low, S + 9)], fill=255, width=round(20 * u))
icon.paste((255, 244, 200), (0, 0), edge.filter(ImageFilter.GaussianBlur(2 * u)))
OUT.mkdir(parents=True, exist_ok=True)
icon.resize((1024, 1024), Image.LANCZOS).save(OUT / "icon-a.png")
