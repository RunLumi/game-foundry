"""Draw the five veneers of the inlaid table (assets/wood/*.webp). Original, no photographs.

Usage: python3 dev/make_veneers.py     needs numpy and Pillow; the same seed gives the same wood

Grain runs along x. Each tile repeats without a seam. The darkest pixel of every veneer keeps a
relative luminance of at least FLOOR, so ink and pen stay above 4.5:1 on the wood.
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "assets" / "wood"
SIZE = 1024
FLOOR = 0.40
# name: base color, color of the growth lines, rings per tile, how far the lines wander, line strength
WOODS = {
    "maple": ((246, 226, 188), (222, 186, 132), 9, 0.55, 0.55),
    "ash": ((235, 209, 160), (199, 160, 104), 15, 0.35, 0.85),
    "cherry": ((233, 185, 146), (204, 138, 98), 8, 0.70, 0.60),
    "pear": ((228, 176, 118), (199, 136, 78), 11, 0.45, 0.60),
    "walnut": ((212, 172, 132), (180, 134, 94), 12, 0.80, 0.75),
}


def noise(rng: np.random.Generator, fx: float, fy: float) -> np.ndarray:
    """Smooth repeating noise in 0..1; fx and fy are the highest frequencies per tile."""
    kx = np.fft.fftfreq(SIZE, 1 / SIZE)[None, :]
    ky = np.fft.fftfreq(SIZE, 1 / SIZE)[:, None]
    shape = np.exp(-((kx / fx) ** 2 + (ky / fy) ** 2))
    field = np.fft.ifft2(np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * shape).real
    lo, hi = np.percentile(field, [1, 99])
    return np.clip((field - lo) / (hi - lo), 0, 1)


def luminance(rgb: np.ndarray) -> np.ndarray:
    c = rgb / 255
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    return lin @ np.array([0.2126, 0.7152, 0.0722])


def veneer(name: str, seed: int) -> Image.Image:
    base, dark, rings, wander, strength = WOODS[name]
    rng = np.random.default_rng(seed)
    y = np.arange(SIZE)[:, None] / SIZE
    phase = y * rings + wander * (noise(rng, 1.6, 2.5) - 0.5) * 2 + 0.25 * noise(rng, 3, 9)
    saw = phase % 1.0
    # A growth line darkens slowly and ends sharply, as late wood does.
    lines = saw**3 * (1 - np.clip((saw - 0.94) / 0.06, 0, 1))
    fibres = noise(rng, 5, 330)
    pores = np.clip(noise(rng, 16, 420) - 0.80, 0, 1) * 5 * (0.35 + 0.65 * saw)
    figure = noise(rng, 7, 1.5)
    mix = strength * lines + 0.26 * (fibres - 0.5) + 0.30 * pores
    mix = np.clip(mix, 0, 1)[..., None]
    rgb = np.array(base) * (1 - mix) + np.array(dark) * mix
    rgb = rgb * (0.975 + 0.05 * figure[..., None])
    rgb = np.clip(rgb, 0, 255)
    lum = luminance(rgb)
    while lum.min() < FLOOR:
        low = (lum < FLOOR)[..., None]
        rgb = np.where(low, rgb + (255 - rgb) * 0.06, rgb)
        lum = luminance(rgb)
    return Image.fromarray(rgb.round().astype(np.uint8))


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for k, name in enumerate(WOODS):
        img = veneer(name, 4100 + k)
        img.save(OUT / f"{name}.webp", quality=88)
        print(name, (OUT / f"{name}.webp").stat().st_size, "darkest", round(float(luminance(np.asarray(img, float)).min()), 3))


if __name__ == "__main__":
    main()
