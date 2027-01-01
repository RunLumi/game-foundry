"""Installs read from public Google Play pages: a changed page must never become a number."""
from __future__ import annotations

import csv
import datetime as dt
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import play_installs  # noqa: E402

TODAY = dt.date(2027, 1, 1)
PAGE = ('x,["10+",10,37,"10+"],null,[["Nov 28, 2026",[1795883525,734000000]]],'
        '[["Dec 26, 2026",[1798261563,0]]],["10+",10,37,"10+"]')


def row(date: str, slug: str, installs: int, released: str = "2026-11-01") -> dict[str, str]:
    return {"date": date, "slug": slug, "installs": str(installs), "shown": "0+", "released": released}


class ParseTests(unittest.TestCase):
    def test_reads_count_label_and_release_date(self) -> None:
        self.assertEqual(play_installs.parse(PAGE), (37, "10+", "2026-11-28"))
        self.assertEqual(play_installs.parse(PAGE.replace('"10+",10,37', '"1,000+",1000,1234'))[:2], (1234, "1,000+"))
        self.assertEqual(play_installs.parse(PAGE.replace('"10+",10,37', '"0+",0,0'))[0], 0)

    def test_refuses_a_page_it_does_not_understand(self) -> None:
        for page in ("<html></html>",  # no count
                     PAGE + '["5+",5,6,"5+"]',  # two different counts
                     PAGE.replace('"10+",10,37', '"10+",10,9'),  # count below its label
                     PAGE.replace('"10+",10,37', '"10+",50,57'),  # label and rounded number differ
                     PAGE.replace("2026", "soon")):  # no date
            with self.subTest(page=page), self.assertRaises(ValueError):
                play_installs.parse(page)


class ReadTests(unittest.TestCase):
    def read(self, answers: dict[str, tuple[int, str]]):
        by_url = {play_installs.PLAY.format(package=play_installs.package(slug)): (status, {}, body.encode())
                  for slug, (status, body) in answers.items()}
        return play_installs.read(list(answers), TODAY, by_url.__getitem__)

    def test_an_unlisted_game_is_left_out_and_a_failure_is_named(self) -> None:
        rows, problems = self.read({"number-pyramid": (200, PAGE), "not-listed": (404, ""),
                                    "busy": (429, ""), "changed": (200, "<html></html>")})
        self.assertEqual([r["slug"] for r in rows], ["number-pyramid"])
        self.assertEqual(rows[0]["installs"], "37")
        self.assertEqual(problems, ["busy: HTTP 429", "changed: expected one install count, found 0"])

    def test_a_second_reading_on_the_same_day_replaces_the_first(self) -> None:
        old = [row("2026-12-31", "a", 1), row("2027-01-01", "a", 2)]
        text = play_installs.merged(old, [row("2027-01-01", "a", 3)])
        self.assertEqual([(r["date"], r["installs"]) for r in csv.DictReader(text.splitlines())],
                         [("2026-12-31", "1"), ("2027-01-01", "3")])


class ReportTests(unittest.TestCase):
    def test_line_needs_thirty_installs_within_thirty_days(self) -> None:
        now = row("2027-02-01", "a", 40)
        self.assertFalse(play_installs.passes(now, []))  # 40 since November says nothing about the last 30 days
        self.assertFalse(play_installs.passes(now, [row("2027-01-10", "a", 11)]))
        self.assertTrue(play_installs.passes(now, [row("2027-01-10", "a", 10)]))
        self.assertFalse(play_installs.passes(now, [row("2026-12-20", "a", 0)]))  # 43 days apart
        self.assertTrue(play_installs.passes(row("2027-02-01", "b", 30, "2027-01-02"), []))
        self.assertFalse(play_installs.passes(row("2027-02-01", "b", 29, "2027-01-02"), []))

    def test_shows_total_median_and_change(self) -> None:
        rows = [row("2027-01-01", "a", 37), row("2027-01-01", "b", 0),
                row("2027-01-20", "a", 70), row("2027-01-20", "b", 0), row("2027-01-20", "c", 2)]
        text = play_installs.report(rows, 30)
        self.assertIn("72 in 3 games, median 2, none in 1", text)
        self.assertIn("Change since 2027-01-01", text)
        self.assertRegex(text, r"70 +\+33  a .*PASSES 30 in 30 days")
        self.assertRegex(text, r"2 +new  c ")
        self.assertNotIn(" b ", text)
        self.assertIn("No reading yet", play_installs.report([], 30))


class CommittedReadingTests(unittest.TestCase):
    def test_file_is_well_formed(self) -> None:
        rows = play_installs.load(play_installs.OUT)
        self.assertTrue(rows)
        self.assertEqual(list(rows[0]), play_installs.FIELDS)
        self.assertEqual(len(rows), len({(r["date"], r["slug"]) for r in rows}))
        for r in rows:
            dt.date.fromisoformat(r["date"]), dt.date.fromisoformat(r["released"])
            self.assertGreaterEqual(int(r["installs"]), int(r["shown"].rstrip("+").replace(",", "")))


if __name__ == "__main__":
    unittest.main()
