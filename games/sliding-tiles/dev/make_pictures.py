"""Turns the finished paintings into the game's picture files.

Usage: python3 dev/make_pictures.py <folder with 00.png .. 23.png and plank_0.png .. plank_3.png>
Writes assets/pictures/*.webp (1080 px) and reports for each board size the two pieces of a picture
that look most alike, so that no picture has pieces a player could confuse."""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageStat

OUT = Path(__file__).resolve().parents[1] / "assets" / "pictures"
SIDE = 1080
LEAST = 6.0  # mean difference of two pieces, 0 to 255; below it they look the same


def most_alike(image: Image.Image, n: int) -> tuple[float, int, int]:
    small = image.resize((n * 24, n * 24), Image.LANCZOS)
    pieces = [small.crop((c * 24, r * 24, c * 24 + 24, r * 24 + 24)) for r in range(n) for c in range(n)]
    best = (999.0, 0, 0)
    for a in range(len(pieces)):
        for b in range(a + 1, len(pieces)):
            gap = sum(ImageStat.Stat(ImageChops.difference(pieces[a], pieces[b])).mean) / 3
            best = min(best, (gap, a + 1, b + 1))
    return best


def main(folder: str) -> int:
    bad = 0
    for path in sorted(Path(folder).glob("*.png")):
        image = Image.open(path).convert("RGB")
        edge = min(image.size)
        cut = round(edge * 0.008)  # a painted edge line, if there is one
        left, top = (image.width - edge) // 2 + cut, (image.height - edge) // 2 + cut
        image = image.crop((left, top, left + edge - 2 * cut, top + edge - 2 * cut)).resize((SIDE, SIDE), Image.LANCZOS)
        image.save(OUT / f"{path.stem}.webp", quality=84, method=6)
        if path.stem.startswith("plank"):
            continue
        alike = {n: most_alike(image, n) for n in (3, 4, 5, 6)}
        worst = min(alike.values())
        bad += worst[0] < LEAST
        print(path.stem, " ".join(f"{n}x{n}: {v[0]:.1f} ({v[1]}/{v[2]})" for n, v in alike.items()), "" if worst[0] >= LEAST else "TOO ALIKE")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
