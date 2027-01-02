"""Every Android preset carries the game's own one-color icon.

Without `launcher_icons/adaptive_monochrome_432x432` Godot packs its robot into the bundle, and phones with
themed icons (Android 13 and later) show that robot for our game. Make the picture with
tools/store_catalog/mono_icons.py."""
from __future__ import annotations

import re
import struct
import sys
import unittest
import zlib
from functools import lru_cache
from pathlib import Path
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))
import presets  # noqa: E402

OPTION = "launcher_icons/adaptive_monochrome_432x432"
LAYER, MASK = 432, 288


def native_presets(text: str) -> list[tuple[str, str]]:
    """(platform, preset text) of the iOS and Android presets of an export_presets.cfg."""
    parts = re.split(r"(?m)^(?=\[preset\.\d+\]$)", text)
    found = [(re.search(r'(?m)^platform="(\w+)"', part), part) for part in parts]
    return [(name.group(1), part) for name, part in found if name and name.group(1) in ("iOS", "Android")]


def value(preset: str, key: str) -> str:
    match = re.search(rf'(?m)^{re.escape(key)}="([^"]*)"', preset)
    return match.group(1) if match else ""


def android_games() -> dict[str, tuple[Path, str]]:
    games = {}
    for cfg in sorted((ROOT / "games").glob("*/export_presets.cfg")):
        for platform, preset in native_presets(cfg.read_text(encoding="utf-8")):
            if platform == "Android":
                games[cfg.parent.name] = (cfg.parent, preset)
    return games


def excluded(preset: str) -> list[str]:
    return [item.strip() for item in value(preset, "exclude_filter").split(",")]


@lru_cache(maxsize=4096)
def unfilter(kind: int, row: bytes, above: bytes) -> bytes:
    """One channel of one PNG row, with its row filter undone. Filters never mix channels."""
    if kind == 0:
        return row
    if kind == 2:
        return bytes((a + b) & 255 for a, b in zip(row, above))
    out, left, corner = bytearray(), 0, 0
    for value_, up in zip(row, above):
        if kind == 1:
            guess = left
        elif kind == 3:
            guess = (left + up) // 2
        else:
            dl, du, dc = abs(up - corner), abs(left - corner), abs(left + up - 2 * corner)
            guess = left if dl <= du and dl <= dc else up if du <= dc else corner
        left, corner = (value_ + guess) & 255, up
        out.append(left)
    return bytes(out)


def rgba_rows(path: Path) -> list[list[bytes]]:
    """The four channels of an 8-bit RGBA PNG as lists of rows; CI has no Pillow."""
    data, at, packed = path.read_bytes(), 8, b""
    width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", data[16:29])
    if (width, height, depth, color, interlace) != (LAYER, LAYER, 8, 6, 0):
        raise AssertionError(f"{path} is not a plain {LAYER}x{LAYER} RGBA picture")
    while at < len(data):
        size, name = struct.unpack(">I4s", data[at:at + 8])
        packed += data[at + 8:at + 8 + size] if name == b"IDAT" else b""
        at += size + 12
    raw, stride = zlib.decompress(packed), width * 4 + 1
    channels = [[bytes(width)] for _ in range(4)]
    for y in range(height):
        line = raw[y * stride:(y + 1) * stride]
        for i, rows in enumerate(channels):
            rows.append(unfilter(line[0], line[1 + i::4], rows[-1]))
    return [rows[1:] for rows in channels]


class AndroidThemedIcon(unittest.TestCase):
    def setUp(self):
        self.games = android_games()
        self.assertGreater(len(self.games), 100, "the Android presets were not found")

    def test_every_android_preset_names_a_one_color_icon(self):
        for slug, (folder, preset) in self.games.items():
            with self.subTest(game=slug):
                path = value(preset, OPTION)
                self.assertTrue(path.startswith("res://"), f"{OPTION} is missing: themed icons would show the Godot robot")
                self.assertTrue((folder / path.removeprefix("res://")).is_file(), f"{path} does not exist")

    def test_the_picture_is_not_packed_with_the_game(self):
        for slug, (folder, android) in self.games.items():
            name = value(android, OPTION).removeprefix("res://")
            for platform, preset in native_presets((folder / "export_presets.cfg").read_text(encoding="utf-8")):
                with self.subTest(game=slug, platform=platform):
                    self.assertIn(name, excluded(preset))

    def test_the_picture_is_a_white_shape_a_launcher_does_not_clip(self):
        middle, white = LAYER / 2, b"\xff" * LAYER
        # Of each row, how many pixels at either end lie outside the circle a round launcher mask keeps.
        margins = []
        for y in range(LAYER):
            inside = (MASK / 2 + 1) ** 2 - (y + 0.5 - middle) ** 2
            margins.append(int(middle - inside ** 0.5) if inside > 0 else LAYER)
        seen: dict[bytes, str] = {}
        for slug, (folder, preset) in self.games.items():
            with self.subTest(game=slug):
                red, green, blue, alpha = rgba_rows(folder / value(preset, OPTION).removeprefix("res://"))
                self.assertTrue(all(row == white for row in red + green + blue), "the shape is white")
                clipped = [y for y, (row, cut) in enumerate(zip(alpha, margins)) if any(row[:cut]) or (cut and any(row[-cut:]))]
                self.assertEqual(clipped, [], "the shape leaves the launcher's circle")
                shape = b"".join(alpha)
                share = sum(a >= 128 for a in shape) / MASK ** 2
                self.assertTrue(0.08 < share < 0.75, f"{share:.0%} of the middle is filled: empty or a blot")
                self.assertNotIn(shape, seen, f"the same picture as {seen.get(shape)}")
                seen[shape] = slug

    def test_presets_for_new_games_have_it(self):
        game = SimpleNamespace(app_id="com.example.game", name="Example")
        android = presets.android_preset(game)
        self.assertEqual(value(android, OPTION), "res://icon_mono.png")
        for preset in (android, presets.ios_preset(game, "uuid")):
            self.assertIn("icon_mono.png", excluded(preset))


if __name__ == "__main__":
    unittest.main()
