"""Games and store listings do not support Vietnamese (owner, 2026-12-31; AGENTS.md, Localization)."""
import csv
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GAMES = ROOT / "games"
CODES = {"vi", "vi-VN", "vi_VN"}
PICKER_ENTRY = re.compile(r"""["'](?:vi|vi[-_]VN|Tiếng Việt)["']""")


def rel(paths) -> list[str]:
    return sorted(str(p.relative_to(ROOT)) for p in paths)


class NoVietnameseTests(unittest.TestCase):
    def test_no_translation_files(self):
        folders = ("i18n/ui", "i18n/src", "docs/store/i18n", "Assets/Resources/Evergrove/Locales")
        found = [p for folder in folders for p in GAMES.glob(f"*/{folder}/*.json") if p.stem in CODES]
        self.assertEqual(rel(found), [])

    def test_no_column_in_string_tables(self):
        found = []
        for path in GAMES.glob("*/i18n/strings.csv"):
            with path.open(encoding="utf-8", newline="") as fh:
                if CODES & set(next(csv.reader(fh))):
                    found.append(path)
        self.assertEqual(rel(found), [])

    def test_no_translation_registered_with_godot(self):
        found = [p for p in GAMES.glob("*/project.godot")
                 if re.search(r"\.vi(?:_VN)?\.translation", p.read_text(encoding="utf-8"))]
        self.assertEqual(rel(found), [])

    def test_not_in_language_pickers(self):
        sources = [*GAMES.glob("*/scripts/**/*.gd"), *GAMES.glob("*/*.gd"),
                   GAMES / "evergrove/Assets/Scripts/Core/GameLocalization.cs"]
        found = [p for p in sources if PICKER_ENTRY.search(p.read_text(encoding="utf-8"))]
        self.assertEqual(rel(found), [])

    def test_not_in_shared_strings_or_store_locales(self):
        shared = json.loads((ROOT / "shared/foundry-telemetry/i18n/strings.json").read_text(encoding="utf-8"))
        self.assertFalse(CODES & set(shared["strings"]))
        locales = json.loads((ROOT / "store/metadata/store-locales.json").read_text(encoding="utf-8"))
        codes = set(locales)
        for stores in locales.values():
            if isinstance(stores, dict):
                codes |= {code for group in stores.values() for code in group}
        self.assertFalse(CODES & codes)


if __name__ == "__main__":
    unittest.main()
