"""The store name of a live game should contain words that a stranger would type.

On 2027-01-01 (US, store/app-store-positions.csv) a game was found for 21 of 52 phrases when its App Store
name had every word of the phrase, and for 3 of 46 otherwise. That is a pattern, not proof of a cause."""
import csv
import json
import re
import unittest
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Names without any of their phrases when this check was added. Remove a game once its name has one.
NOT_YET = {"codeword-press", "daily-fill-in", "daily-logic-mystery", "monsoon-arcology", "pipe-garden",
           "ten-pair-table", "tripeaks-table"}


def words(text: str) -> set[str]:
    return set(re.findall(r"\w+", text.lower()))


def phrases() -> dict[str, list[str]]:
    found = defaultdict(list)
    with (ROOT / "store/app-store-phrases.csv").open(encoding="utf-8", newline="") as handle:
        for row in csv.DictReader(handle):
            found[row["slug"]].append(row["phrase"])
    return found


class StoreNameSearchPhraseTest(unittest.TestCase):
    def test_both_store_names_have_every_word_of_a_phrase(self):
        missing = set()
        for slug, typed in phrases().items():
            master = json.loads((ROOT / f"games/{slug}/docs/store/en-US.json").read_text(encoding="utf-8"))
            names = (master["apple"]["name"], master["google_play"]["title"])
            if not all(any(words(phrase) <= words(name) for phrase in typed) for name in names):
                missing.add(slug)
        self.assertEqual(missing, NOT_YET)


if __name__ == "__main__":
    unittest.main()
