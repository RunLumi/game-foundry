"""Exports the 24 paintings (sources: see store/assets/slowstep/concepts/PROMPTS.md) to art/full and
art/small, toned so that their paper is the game's paper, and draws art/grain.png (own work).
Usage: python3 dev/make_art.py <folder with 00.png .. 23.png>"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image
GAME = Path(__file__).resolve().parents[1]
PAPER = np.array([0xF1, 0xEC, 0xDB], float)

def toned(image):
    a = np.asarray(image.convert("RGB"), float)
    light = a.mean(2); spread = a.max(2) - a.min(2)
    paper = np.median(a[(light > np.percentile(light, 88)) & (spread < 60)], axis=0)
    gain = np.clip(PAPER / paper, 0.92, 1.22)
    return Image.fromarray(np.clip(a * gain, 0, 255).astype("uint8")), gain

def grain(size=256, seed=5):
    """Soft noise without a grid that repeats at the edges (shaped in the frequency domain)."""
    rnd = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(size)[:, None], np.fft.fftfreq(size)[None, :]) * size
    shape = np.where((f >= 3) & (f < 60), 1 / np.maximum(f, 1) ** 1.7, 0)
    out = np.real(np.fft.ifft2(np.fft.fft2(rnd.normal(size=(size, size))) * shape))
    lo, hi = np.percentile(out, [1, 99])
    return Image.fromarray((np.clip((out - lo) / (hi - lo), 0, 1) * 255).astype("uint8"))

source = Path(sys.argv[1])
for i in range(24):
    image, gain = toned(Image.open(source / f"{i:02d}.png"))
    image.resize((1024, 1024), Image.LANCZOS).save(GAME / f"art/full/{i:02d}.webp", quality=84, method=6)
    image.resize((256, 256), Image.LANCZOS).save(GAME / f"art/small/{i:02d}.webp", quality=82, method=6)
    print(i, gain.round(2))
grain().save(GAME / "art/grain.png")
