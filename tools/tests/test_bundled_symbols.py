"""No game may print a character that an iPhone leaves blank.

A Godot build on iOS borrows arrows, ticks, stars and circles from the system
fonts, but leaves emoji-type characters (suits, sun, warning sign, triangle)
blank unless the label's own font has them. Seen with a font probe on the iOS
18.5 simulator on 2026-12-30. A Mac draws all of them, so captures and scene
tests look right. Draw the shape instead, or bundle a font that has it.
"""
import re
import struct
import unittest
from pathlib import Path

GAMES = Path(__file__).resolve().parents[2] / "games"
SKIPPED_GAMES = {"evergrove"}  # Unity
SKIPPED_FOLDERS = {"tests", "tools", "docs", "addons", "fonts", ".godot"}
SUFFIXES = {".gd", ".tscn", ".tres", ".json", ".csv", ".po", ".txt"}
# Holds emoji only to refuse them in nudge lines.
SKIPPED_FILES = {"nudge_scheduler.gd"}
# Characters below U+1F000 with the Unicode Emoji property, and the dotted circle.
BLANK_ON_IPHONE = set(
    "©®‼⁉™ℹ↔↕↖↗↘↙↩↪⌚⌛⌨⏏⏩⏪⏫⏬⏭⏮⏯⏰⏱⏲⏳⏸⏹⏺Ⓜ▪▫▶◀◻◼◽◾☀☁☂☃☄☎☑☔☕☘☝☠☢☣☦☪☮☯☸☹☺♀♂"
    "♈♉♊♋♌♍♎♏♐♑♒♓♟♠♣♥♦♨♻♾♿⚒⚓⚔⚕⚖⚗⚙⚛⚜⚠⚡⚧⚪⚫⚰⚱⚽⚾⛄⛅⛈⛎⛏⛑⛓⛔⛩⛪⛰⛱⛲⛳⛴⛵⛷⛸⛹⛺⛽"
    "✂✅✈✉✊✋✌✍✏✒✔✖✝✡✨✳✴❄❇❌❎❓❔❕❗❣❤➕➖➗➡➰➿⤴⤵⬅⬆⬇⬛⬜⭐⭕〰〽㊗㊙◌"
)


def characters(font: bytes) -> set[int]:
    """Code points in a TrueType/OpenType font's cmap (formats 4 and 12)."""
    found: set[int] = set()
    for table in range(struct.unpack(">H", font[4:6])[0]):
        tag, _, start, _ = struct.unpack(">4sIII", font[12 + 16 * table:28 + 16 * table])
        if tag != b"cmap":
            continue
        for entry in range(struct.unpack(">H", font[start + 2:start + 4])[0]):
            at = start + struct.unpack(">I", font[start + 8 + 8 * entry:start + 12 + 8 * entry])[0]
            kind = struct.unpack(">H", font[at:at + 2])[0]
            if kind == 4:
                count = struct.unpack(">H", font[at + 6:at + 8])[0] // 2
                firsts = at + 16 + 2 * count
                ends = struct.unpack(f">{count}H", font[at + 14:at + 14 + 2 * count])
                starts = struct.unpack(f">{count}H", font[firsts:firsts + 2 * count])
                for first, last in zip(starts, ends):
                    found.update(range(first, last + 1))
            elif kind == 12:
                for group in range(struct.unpack(">I", font[at + 12:at + 16])[0]):
                    first, last, _ = struct.unpack(">III", font[at + 16 + 12 * group:at + 28 + 12 * group])
                    found.update(range(first, last + 1))
    return found


COMMENT = re.compile(r"""("(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*')|#.*$""")
ESCAPE = re.compile(r"\\u([0-9a-fA-F]{4})|\\U([0-9a-fA-F]{6})|\bchr\(\s*(0x[0-9a-fA-F]+|\d+)\s*\)")


def code_only(line: str) -> str:
    """A GDScript line without its comment; a # inside a string stays."""
    return COMMENT.sub(lambda found: found.group(1) or "", line)


def with_escapes(line: str) -> str:
    """The line followed by the characters it writes as \\uXXXX, \\UXXXXXX or chr(code)."""
    codes = [int(short or long, 16) if short or long else int(code, 0) for short, long, code in ESCAPE.findall(line)]
    return line + "".join(chr(code) for code in codes if code <= 0x10FFFF)


def blank_characters(text: str, suffix: str) -> dict[str, int]:
    """Characters an iPhone may leave blank, with the first line that has each."""
    found: dict[str, int] = {}
    for number, line in enumerate(text.split("\n"), 1):
        if suffix == ".gd":
            line = code_only(line)
        for char in with_escapes(line):
            if char in BLANK_ON_IPHONE or ord(char) >= 0x1F000:
                found.setdefault(char, number)
    return found


class BundledSymbols(unittest.TestCase):
    def test_no_game_prints_a_character_an_iphone_leaves_blank(self):
        games = [p.parent for p in sorted(GAMES.glob("*/project.godot")) if p.parent.name not in SKIPPED_GAMES]
        self.assertGreater(len(games), 50)
        problems = []
        for game in games:
            files = [p for p in game.rglob("*") if not SKIPPED_FOLDERS - {"fonts"} & set(p.relative_to(game).parts)]
            fonts = None
            for path in files:
                if path.suffix not in SUFFIXES or path.name in SKIPPED_FILES or "fonts" in path.relative_to(game).parts:
                    continue
                for char, line in blank_characters(path.read_text(encoding="utf-8"), path.suffix).items():
                    if fonts is None:
                        fonts = [characters(p.read_bytes()) for p in files if p.suffix in {".ttf", ".otf"}]
                    # The label could use any of the game's fonts, so all of them must have it.
                    if not fonts or not all(ord(char) in font for font in fonts):
                        problems.append(f"{path.relative_to(GAMES)}:{line} prints {char} (U+{ord(char):04X})")
        self.assertEqual(problems, [], "an iPhone leaves these blank; draw the shape or bundle a font that has it")

    def test_the_check_sees_code_and_skips_comments(self):
        self.assertEqual(blank_characters('x = "☀"\n# ♠ note\ny = 1  # ♥', ".gd"), {"☀": 1})
        self.assertEqual(blank_characters('x = "Level # ☀"', ".gd"), {"☀": 1})
        self.assertEqual(blank_characters(r'x = "\u2600" + String.chr(0x2660)', ".gd"), {"☀": 1, "♠": 1})
        self.assertEqual(blank_characters('"→ ✓ ★ ●"', ".gd"), {})

    def test_the_font_reader_knows_a_bundled_font(self):
        found = characters((GAMES / "ten-pair-table/fonts/Lora-Variable.ttf").read_bytes())
        self.assertIn(ord("A"), found)
        self.assertNotIn(ord("♠"), found)


if __name__ == "__main__":
    unittest.main()
