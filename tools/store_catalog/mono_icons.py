"""Draw each game's one-color icon for themed home screens (Android 13 and later).

Without `launcher_icons/adaptive_monochrome_432x432` Godot packs its own robot into the bundle,
and a phone with themed icons shows that robot for our game.

Usage: python3 tools/store_catalog/mono_icons.py [slug ...]
       python3 tools/store_catalog/mono_icons.py --sheet <file.png> [slug ...]   (48 px review sheet, writes no icon)
Writes games/<slug>/icon_mono.png (432x432 RGBA). A new game needs a function named after its slug in
mono_grids.py, mono_tables.py or mono_scenes.py; tools/tests/test_android_themed_icon.py fails without one.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw

import mono_grids
import mono_scenes
import mono_tables
from mono_kit import LAYER, MASK, ROOT, Mono

DESIGNS = {**mono_grids.DESIGNS, **mono_tables.DESIGNS, **mono_scenes.DESIGNS}
FILE = "icon_mono.png"
SHOWN = 48  # px, the size to judge a design at


def render(slug: str) -> Image.Image:
    mono = Mono()
    DESIGNS[slug](mono)
    return mono.layer()


def themed(layer: Image.Image, px: int) -> Image.Image:
    """The layer as a launcher shows it: its middle, tinted, on a pale disc."""
    cut = (LAYER - MASK) // 2
    alpha = layer.getchannel("A").crop((cut, cut, LAYER - cut, LAYER - cut)).resize((px, px), Image.LANCZOS)
    big = Image.new("L", (px * 4, px * 4), 0)
    ImageDraw.Draw(big).ellipse((0, 0, px * 4 - 1, px * 4 - 1), fill=255)
    round_mask = big.resize((px, px), Image.LANCZOS)
    face = Image.composite(Image.new("RGB", (px, px), "#1F3B57"), Image.new("RGB", (px, px), "#D3E4F5"), alpha)
    return Image.composite(face, Image.new("RGB", (px, px), "white"), round_mask)


def sheet(slugs: list[str], out: Path, columns: int = 8) -> None:
    """Each design at 48 px and three times as large, with its slug."""
    w, h = 200, 168
    page = Image.new("RGB", (w * columns, h * -(-len(slugs) // columns)), "white")
    draw = ImageDraw.Draw(page)
    for i, slug in enumerate(slugs):
        x, y, layer = i % columns * w, i // columns * h, render(slug)
        page.paste(themed(layer, SHOWN), (x + 2, y + 50))
        page.paste(themed(layer, SHOWN * 3), (x + 52, y + 2))
        draw.text((x + 4, y + 150), slug, fill="black", font_size=14)
    page.save(out)


def main(argv: list[str]) -> int:
    out = None
    if argv[:1] == ["--sheet"]:
        if len(argv) < 2:
            print("--sheet needs a file name", file=sys.stderr)
            return 2
        out, argv = Path(argv[1]), argv[2:]
    unknown = [slug for slug in argv if slug not in DESIGNS]
    if unknown:
        print("no one-color design for:", ", ".join(unknown), file=sys.stderr)
        return 1
    slugs = argv or sorted(DESIGNS)
    if out:
        sheet(slugs, out)
        return 0
    for slug in slugs:
        render(slug).save(ROOT / "games" / slug / FILE, optimize=True)
        print("themed icon", slug)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
