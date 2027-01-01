"""A store picture that names a number of languages names the number the game ships."""
import csv
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def shipped_languages(slug: str) -> int:
    with (ROOT / "games" / slug / "i18n" / "strings.csv").open(encoding="utf-8", newline="") as fh:
        header = next(csv.reader(fh))
    return len([c for c in header[1:] if c and not c.startswith("_")])


class StorePictureCaptionTests(unittest.TestCase):
    def test_language_counts_match_the_game(self):
        shots = json.loads((ROOT / "tools/brand/shots.json").read_text(encoding="utf-8"))
        wrong, seen = [], 0
        for slug, pictures in shots.items():
            for _mode, caption in pictures:
                claim = re.search(r"(\d+) languages", caption)
                if not claim:
                    continue
                seen += 1
                if int(claim[1]) != shipped_languages(slug):
                    wrong.append(f"{slug}: {caption!r}, ships {shipped_languages(slug)}")
        self.assertGreater(seen, 0, "no caption names a number of languages: the pattern is stale")
        self.assertEqual(wrong, [])


if __name__ == "__main__":
    unittest.main()
