"""App Store search positions: a refused or empty answer must never be recorded as "not found"."""
from __future__ import annotations

import datetime as dt
import json
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import app_store_positions as positions  # noqa: E402

TODAY = dt.date(2027, 1, 2)


def answer(*apps: tuple[str, int]) -> bytes:
    return json.dumps({"results": [{"bundleId": bundle, "userRatingCount": count} for bundle, count in apps]}).encode()


def row(date: str, slug: str, phrase: str, position: str, country: str = "us",
        name: str = "") -> dict[str, str]:
    return {"date": date, "country": country, "slug": slug, "phrase": phrase, "live_name": name or slug,
            "position": position,
            "results": "200", "top10_ratings": "5"}


class MeasureTests(unittest.TestCase):
    def test_finds_the_game_by_its_bundle_id(self) -> None:
        body = answer(("com.other.a", 100), ("com.streamentry.cribbageTable", 0), ("com.other.b", 50))
        self.assertEqual(positions.measure("cribbage-table", body), ("2", "3", "50"))
        self.assertEqual(positions.measure("hearts-table", body), ("", "3", "50"))

    def test_an_answer_without_results_is_an_error(self) -> None:
        with self.assertRaises(ValueError):
            positions.measure("hearts-table", answer())


class ReadTests(unittest.TestCase):
    def read(self, *answers: tuple[int, bytes]):
        queue = [(status, {}, body) for status, body in answers]
        waits: list[float] = []
        rows, problems = positions.read([{"slug": "hearts-table", "phrase": "hearts & spades"}],
                                        self.names, "gb", TODAY,
                                        lambda url: self.urls.append(url) or queue.pop(0), waits.append)
        return rows, problems, waits

    def setUp(self) -> None:
        self.urls: list[str] = []
        self.names = {"hearts-table": "Hearts Table"}

    def test_a_row_names_day_country_and_phrase(self) -> None:
        rows, problems, _ = self.read((200, answer(("com.streamentry.heartstable", 3))))
        self.assertEqual(problems, [])
        self.assertEqual(rows, [{"date": "2027-01-02", "country": "gb", "slug": "hearts-table",
                                 "phrase": "hearts & spades", "live_name": "Hearts Table",
                                 "position": "1", "results": "1", "top10_ratings": "3"}])
        self.assertIn("term=hearts+%26+spades&country=gb", self.urls[0])

    def test_waits_when_refused_and_then_reports_a_problem(self) -> None:
        rows, problems, waits = self.read((429, b""), (200, answer(("com.other", 1))))
        self.assertEqual((rows[0]["position"], problems), ("", []))
        self.assertIn(20, waits)
        rows, problems, _ = self.read((403, b""), (403, b""), (403, b""))
        self.assertEqual((rows, problems), ([], ["hearts & spades: HTTP 403"]))

    def test_a_game_that_is_not_on_sale_is_a_problem_and_not_a_missing_place(self) -> None:
        self.names = {}
        rows, problems, _ = self.read()
        self.assertEqual((rows, problems), ([], ["hearts-table: not on sale in gb"]))

    def test_names_come_from_the_store(self) -> None:
        number = positions.apple_ids(["hearts-table"])["hearts-table"]
        body = json.dumps({"results": [{"trackId": int(number), "trackName": "Hearts"}]}).encode()
        self.assertEqual(positions.live_names(["hearts-table"], "us", lambda url: (200, {}, body)), {"hearts-table": "Hearts"})
        with self.assertRaises(ValueError):
            positions.live_names(["hearts-table"], "us", lambda url: (503, {}, b""))

    def test_a_page_that_is_not_json_is_a_problem(self) -> None:
        rows, problems, _ = self.read((200, b"<html>"))
        self.assertEqual((rows, len(problems)), ([], 1))

    def test_a_network_error_is_reported_without_stopping_other_phrases(self) -> None:
        answers: list[tuple[int, bytes] | OSError] = [
            OSError("tls reset"),
            (200, answer(("com.streamentry.heartstable", 3))),
        ]
        entries = [
            {"slug": "hearts-table", "phrase": "offline hearts"},
            {"slug": "hearts-table", "phrase": "hearts card game"},
        ]

        def fetch(url: str) -> tuple[int, dict[str, str], bytes]:
            self.urls.append(url)
            item = answers.pop(0)
            if isinstance(item, OSError):
                raise item
            return item[0], {}, item[1]

        rows, problems = positions.read(entries, self.names, "us", TODAY, fetch, lambda _s: None)
        self.assertEqual(problems, ["offline hearts: tls reset"])
        self.assertEqual([r["phrase"] for r in rows], ["hearts card game"])
        self.assertEqual([r["position"] for r in rows], ["1"])


class ReportTests(unittest.TestCase):
    def test_a_second_reading_replaces_the_first_of_that_day_and_country_only(self) -> None:
        old = [row("2027-01-02", "a", "x", "9"), row("2027-01-02", "a", "x", "7", "gb"), row("2027-01-01", "a", "x", "8")]
        text = positions.merged(old, [row("2027-01-02", "a", "x", "3")])
        self.assertEqual([[line.split(",")[i] for i in (0, 1, 2, 3, 5)] for line in text.splitlines()[1:]],
                         [["2027-01-01", "us", "a", "x", "8"], ["2027-01-02", "gb", "a", "x", "7"],
                          ["2027-01-02", "us", "a", "x", "3"]])

    def test_says_whether_the_store_name_has_the_words(self) -> None:
        rows = [row("2027-01-02", "a", "lights out", "4", name="Row: Lights Out"),
                row("2027-01-02", "b", "hashi", "", name="Isles: Hashi"), row("2027-01-02", "c", "mill", "", name="Pond")]
        self.assertIn("every word of the phrase: 1 of 2; otherwise: 0 of 1", positions.report(rows, "us"))

    def test_counts_bands_and_shows_what_moved(self) -> None:
        rows = [row("2027-01-02", "a", "x", ""), row("2027-01-02", "b", "y", "12"), row("2027-01-02", "b", "z", "60"),
                row("2027-01-20", "a", "x", "10"), row("2027-01-20", "b", "y", ""), row("2027-01-20", "b", "z", "60"),
                row("2027-01-25", "a", "x", "1", "gb")]
        text = positions.report(rows, "us")
        self.assertIn("2027-01-20: 3 phrases of 2 games. top 10: 1, 11 to 50: 0, 51 to 200: 1, not found: 1", text)
        self.assertIn("Games found for no phrase: 0", text)
        self.assertRegex(text, r" 10 .*x \(a\)  was not found")
        self.assertRegex(text, r" - .*y \(b\)  was 12")
        self.assertRegex(text, r"(?m) 60 .*z \(b\)$")
        self.assertIn("No reading for fr", positions.report(rows, "fr"))


class CommittedFilesTests(unittest.TestCase):
    def test_phrases_name_known_games_without_our_brand(self) -> None:
        phrases = positions.load(positions.PHRASES)
        self.assertTrue(phrases)
        self.assertEqual(len(phrases), len({(entry["slug"], entry["phrase"]) for entry in phrases}))
        for entry in phrases:
            with self.subTest(entry=entry):
                self.assertTrue((ROOT / "games" / entry["slug"] / "docs" / "store" / "en-US.json").is_file())
                self.assertEqual(entry["phrase"], entry["phrase"].strip().lower())
                self.assertNotEqual(entry["phrase"], entry["slug"].replace("-", " "))

    def test_readings_are_well_formed(self) -> None:
        rows = positions.load(positions.OUT)
        self.assertTrue(rows)
        self.assertEqual(list(rows[0]), positions.FIELDS)
        self.assertEqual(len(rows), len({(r["date"], r["country"], r["slug"], r["phrase"]) for r in rows}))
        for r in rows:
            dt.date.fromisoformat(r["date"])
            self.assertTrue(r["position"] == "" or 1 <= int(r["position"]) <= int(r["results"]))


if __name__ == "__main__":
    unittest.main()
