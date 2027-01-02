#!/usr/bin/env python3
"""Icon layers, App Store banners and Google Play header of Slowstep from ../concepts. Run: python3 make_store_art.py
icon.png, the icon of the live iPhone app, is left alone: the owner decides about it."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
HERE = Path(__file__).resolve().parent
GAME = HERE.parents[3] / "games/slowstep"
ART = HERE.parent / "concepts"
BANNERS = HERE.parent / "app-store-banners"
LAYER, MASK = 432, 288  # an adaptive layer, and the middle of it that a launcher shows


def layer(art):
    """The middle 288 show the whole painting; what lies outside continues it."""
    small = np.asarray(art.resize((MASK, MASK), Image.LANCZOS))
    pad = (LAYER - MASK) // 2
    return Image.fromarray(np.pad(small, ((pad, pad), (pad, pad), (0, 0)), mode="reflect"))


def one_colour():
    """Hill, sun and path for themed icons (Android 13 and later)."""
    k = 4; at = lambda *p: [(x * k, y * k) for x, y in p]
    m = Image.new("L", (LAYER * k, LAYER * k)); d = ImageDraw.Draw(m)
    d.ellipse(at((156, 122), (276, 242)), fill=255)
    d.polygon(at((216, 168), (338, 268), (338, 312), (94, 312), (94, 268)), fill=0)
    d.polygon(at((216, 184), (326, 272), (326, 306), (106, 306), (106, 272)), fill=255)
    line = [(218, 214), (230, 228), (206, 244), (238, 264), (196, 306)]
    for i, w in enumerate((5, 8, 12, 18)):
        d.line(at(*line[i:i + 2]), fill=0, width=w * k); x, y = line[i + 1]
        d.ellipse(at((x - w / 2, y - w / 2), (x + w / 2, y + w / 2)), fill=0)
    out = Image.new("RGBA", (LAYER, LAYER), (255, 255, 255, 0)); out.putalpha(m.resize((LAYER, LAYER), Image.LANCZOS)); return out


def banner(name, size, share, lift=0.0):
    """The painting at `share` of the banner's width, its paper carried on to the edges."""
    art = Image.open(ART / name).convert("RGB")
    w = round(size[0] * share); h = round(art.height * w / art.width)
    a = np.asarray(art.resize((w, h), Image.LANCZOS)).astype(float)
    left = (size[0] - w) // 2; top = round((size[1] - h) * (0.5 + lift))
    pads = ((max(top, 0), max(size[1] - h - top, 0)), (left, size[0] - w - left), (0, 0))
    big = np.pad(a, pads, mode="reflect")[max(-top, 0):][:size[1], :size[0]]
    # Away from the painting only plain paper: its mean colour with the grain of a quiet corner.
    patch = a[: h // 7, : w // 5]; tone = patch.mean((0, 1)); reps = (size[1] // patch.shape[0] + 2, size[0] // patch.shape[1] + 2)
    tile = np.concatenate([np.concatenate([patch, patch[:, ::-1]], 1), np.concatenate([patch[::-1], patch[::-1, ::-1]], 1)], 0)
    paper = np.tile(tile, (reps[0], reps[1], 1))[:size[1], :size[0]]
    paper = tone + (paper - tone) * 0.8
    yy, xx = np.mgrid[:size[1], :size[0]]
    dx = np.minimum(xx - left, left + w - xx) / (w * 0.12); dy = np.minimum(yy - top, top + h - yy) / (h * 0.10)
    m = np.clip(np.minimum(dx, dy), 0, 1); m = (m * m * (3 - 2 * m))[..., None]
    return Image.fromarray(np.clip(big * m + paper * (1 - m), 0, 255).astype("uint8"))


def main():
    art = Image.open(ART / "icon-c.jpg").convert("RGB")
    art.resize((512, 512), Image.LANCZOS).save(HERE / "play-icon-512.png", optimize=True)
    art.resize((192, 192), Image.LANCZOS).save(GAME / "icon_android.png", optimize=True)
    layer(art).save(GAME / "icon_bg.png", optimize=True)
    one_colour().save(GAME / "icon_mono.png", optimize=True)
    Image.new("RGBA", (LAYER, LAYER), (0, 0, 0, 0)).save(GAME / "icon_fg.png", optimize=True)
    banner("header-a.jpg", (3840, 1646), 0.80, -0.06).save(BANNERS / "header-3840x1646.png", optimize=True)
    banner("search-a.jpg", (1920, 1280), 0.74).save(BANNERS / "search-1920x1280.png", optimize=True)
    wide = ImageOps.fit(Image.open(ART / "play-a.jpg").convert("RGB"), (2048, 1000), Image.LANCZOS, centering=(0.5, 0.1))
    d = ImageDraw.Draw(wide); face = str(GAME / "fonts/ZenAntique-Latin.ttf")
    d.text((120, 340), "Slowstep", font=ImageFont.truetype(face, 196), fill=(34, 38, 42))
    d.text((128, 590), "Walk slowly.", font=ImageFont.truetype(face, 74), fill=(34, 38, 42))
    d.text((128, 684), "A painting blooms.", font=ImageFont.truetype(face, 74), fill=(168, 50, 31))
    wide.resize((1024, 500), Image.LANCZOS).save(HERE / "play-feature-1024x500.png", optimize=True)


if __name__ == "__main__":
    main()
