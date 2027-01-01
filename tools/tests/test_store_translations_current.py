"""A translated listing must describe the same game as the English master.

The numbers in the text (boards, languages) give an old translation away in every script: Number Pyramid
1.1.0 was live with 39 translations that still sold "200 boards" of version 1.0 (found 2027-01-02)."""
import json
import re
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
# Differed when this check was added and not compared line by line: some write the number as a word, some
# are older text. None: every language. Remove an entry once its text is aligned; add a language only when
# it writes the number as a word.
OLDER: dict[str, set[str] | None] = {
    "battleship-harbor": {"zu"},
    "cribbage-table": None,
    "dominoes-table": {"fi"},
    "freecell-table": {"ar", "ca", "fa", "he", "ur"},
    "futoshiki-terrace": {"zu"},
    "hidato-walk": {"zu"},
    "hitori-grove": {"zu"},
    "kakuro-compass": {"mn"},
    "kuromasu-windows": {"zu"},
    "lacquer-river": None,
    "ledger-math": None,
    "loop-lantern": {"zu"},
    "mine-sweep-table": {"be"},
    "number-pyramid": {"en"},
    "nurikabe-bay": {"zu"},
    "pinochle-parlor": {"fa"},
    "pipe-garden": {"zu"},
    "pyramid-table": {"ar", "fa", "he", "ur"},
    "quiet-camp": {"km"},
    "renzoku-meadow": {"zu"},
    "ripple-rooms": {"zu"},
    "skyline-steps": {"zu"},
    "sliding-tiles": {"zu"},
    "thermometer-studio": {"zu"},
    "this-big": {"fi"},
    "turncoat-shogi": {"ar"},
    "vowel-garden": {"zu"},
    "word-square-studio": {"ar", "zu"},
}


def numbers(text: str) -> set[int]:
    """Numbers from 20 up, in any script's digits; smaller ones are often written as words."""
    joined = re.sub(r"(?<=\d)[.,'’\s](?=\d{3}(?!\d))", "", text)
    return {int(found) for found in re.findall(r"\d+", joined) if int(found) >= 20}


def outdated(folder: Path) -> set[str]:
    """Languages whose description lacks a number that the English description has."""
    master = json.loads((folder / "en-US.json").read_text(encoding="utf-8"))
    texts = [master["apple"]["description"], master["google_play"]["full_description"]]
    needed = numbers(texts[0]) & numbers(texts[1])
    return {path.stem for path in (folder / "i18n").glob("*.json")
            if needed - numbers(json.loads(path.read_text(encoding="utf-8"))["description"])}


class StoreTranslationsCurrentTest(unittest.TestCase):
    def test_numbers_are_read_in_every_script(self):
        self.assertEqual(numbers("၂၆၀ and ६० and 10,000 and 10 000 and 4"), {260, 60, 10000})

    def test_translations_name_the_numbers_of_the_master(self):
        differ = {}
        for master in sorted(ROOT.glob("games/*/docs/store/en-US.json")):
            slug = master.parents[2].name
            known = OLDER.get(slug, set())
            late = set() if known is None else outdated(master.parent) - known
            if late:
                differ[slug] = sorted(late)
        self.assertEqual(differ, {}, "translate the current en-US description")


if __name__ == "__main__":
    unittest.main()
