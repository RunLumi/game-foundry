"""Apple refuses an update when a language has no "What's New": untranslated notes fall back to English."""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import i18n_store  # noqa: E402

META = {"apple": {"release_notes": "English notes"}}


class WhatsNewTest(unittest.TestCase):
    def test_a_translation_wins(self):
        self.assertEqual(i18n_store.whats_new({"release_notes": "Notizen"}, META, True), {"whatsNew": "Notizen"})

    def test_an_update_without_translation_uses_english(self):
        self.assertEqual(i18n_store.whats_new({}, META, True), {"whatsNew": "English notes"})

    def test_a_first_version_sends_none(self):
        self.assertEqual(i18n_store.whats_new({"release_notes": "Notizen"}, META, False), {})


if __name__ == "__main__":
    unittest.main()
