"""Offline research and fixture tests: no network or third-party dependencies."""
from __future__ import annotations

import csv
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

from rank_ideas import REQUIRED, score_measurement, rank_measurements  # noqa: E402
from validate_ideas import validate_file  # noqa: E402
from verify_takuzu_fixture import solutions, matching  # noqa: E402


class ResearchTests(unittest.TestCase):
    def test_backlog_schema_and_uniqueness(self) -> None:
        path = ROOT / "docs" / "ideas" / "candidates.csv"
        self.assertEqual([], validate_file(path))
        with path.open(newline="", encoding="utf-8") as handle:
            data = list(csv.DictReader(handle))
        self.assertEqual(113, len(data))  # GF-001–GF-100, merge-grid GF-101–GF-110, desk-screen GF-111–GF-113
        self.assertTrue(all(not item["apple_popularity_1to100"] for item in data))

    def test_no_measurements_means_no_rankings(self) -> None:
        path = ROOT / "docs" / "research" / "measurements.csv"
        ranked, skipped = rank_measurements(path)
        self.assertEqual([], ranked)
        self.assertEqual(0, skipped)

    def example_measurement(self) -> dict[str, str]:
        return {
            "candidate_id": "GF-001",
            "country": "US",
            "month": "2026-10",
            "apple_popularity_1to100": "50",
            "apple_source_url": "https://example.org/apple-evidence",
            "top10_competitor_audit_url": "https://example.org/audit",
            "competition_weakness_0to5": "3",
            "review_evidence_url": "https://example.org/reviews",
            "unmet_need_0to5": "4",
            "repeat_use_potential_0to5": "4",
            "development_efficiency_0to5": "5",
            "analyst_notes": "Synthetic test fixture only; not real market data",
        }

    def test_score_requires_complete_evidence(self) -> None:
        row = self.example_measurement()
        self.assertAlmostEqual(68.0, score_measurement(row))
        row["apple_source_url"] = ""
        self.assertIsNone(score_measurement(row))

    def test_score_rejects_bogus_range(self) -> None:
        row = self.example_measurement()
        row["apple_popularity_1to100"] = "101"
        self.assertIsNone(score_measurement(row))

    def test_synthetic_measurement_sorts(self) -> None:
        row = self.example_measurement()
        second = dict(row)
        second["candidate_id"] = "GF-002"
        second["apple_popularity_1to100"] = "30"
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "observations.csv"
            with path.open("w", newline="", encoding="utf-8") as handle:
                writer = csv.DictWriter(handle, fieldnames=REQUIRED)
                writer.writeheader()
                writer.writerows([second, row])
            ranked, skipped = rank_measurements(path)
        self.assertEqual(0, skipped)
        self.assertEqual("GF-001", ranked[0][1]["candidate_id"])

    def test_reference_puzzle_uniqueness(self) -> None:
        all_solutions = solutions()
        self.assertEqual(72, len(all_solutions))
        self.assertEqual(1, len(matching(all_solutions)))

    def test_game_catalog_snapshot_is_valid(self) -> None:
        root = Path(__file__).resolve().parents[2]
        path = root / "docs/research/game-catalog-2026-12-18.csv"
        with path.open("r", encoding="utf-8", newline="") as handle:
            rows = list(csv.DictReader(handle))
        self.assertGreaterEqual(len(rows), 93)
        games = [r["game"].strip() for r in rows]
        self.assertEqual(len(games), len(set(games)), "duplicate game in game-catalog CSV")
        count_cols = (
            "design_md",
            "en_us_json",
            "icon_1024",
            "play_banner",
            "raw_png",
            "framed_png",
            "framed_play_png",
            "review_trigger_doc",
        )
        for idx, r in enumerate(rows, start=2):
            slug = r["game"].strip()
            self.assertTrue((root / "games" / slug).is_dir(), f"line {idx}: missing games/{slug}")
            self.assertIn(r["engine"].strip(), {"Godot", "Unity"}, f"line {idx} ({slug}): bad engine")
            for col in count_cols:
                self.assertTrue(r[col].strip().isdigit(), f"line {idx} ({slug}): non-digit {col}={r[col]!r}")

    def test_competitors_snapshot_is_valid(self) -> None:
        root = Path(__file__).resolve().parents[2]
        path = root / "docs/research/competitors-2026-12-01.csv"
        with path.open("r", encoding="utf-8", newline="") as handle:
            rows = list(csv.DictReader(handle))
        self.assertGreaterEqual(len(rows), 165)
        count_cols = (
            "rank",
            "reviews_read",
            "mentions_ads",
            "mentions_timer",
            "mentions_small_text",
            "mentions_paywall",
        )
        for idx, r in enumerate(rows, start=2):
            slug = r["game"].strip()
            self.assertTrue((root / "games" / slug).is_dir(), f"line {idx}: missing games/{slug}")
            self.assertTrue(r["store_url"].strip().startswith("https://"), f"line {idx} ({slug}): non-https store_url")
            for col in count_cols:
                self.assertTrue(r[col].strip().isdigit(), f"line {idx} ({slug}): non-digit {col}={r[col]!r}")

    def test_niche_and_mau_comparables_csvs_are_valid(self) -> None:
        root = Path(__file__).resolve().parents[2]
        niche_path = root / "docs/research/ten-niche-games-10k-mau-2026-12-01.csv"
        with niche_path.open("r", encoding="utf-8", newline="") as handle:
            niche_rows = list(csv.DictReader(handle))
        self.assertGreaterEqual(len(niche_rows), 10)
        self.assertEqual([int(r["rank"]) for r in niche_rows], list(range(1, len(niche_rows) + 1)))
        for idx, r in enumerate(niche_rows, start=2):
            self.assertTrue(r["genre"].strip(), f"ten-niche line {idx}: blank genre")
            self.assertTrue(r["source_url"].strip().startswith("https://"), f"ten-niche line {idx}: non-https source_url")

        mau_path = root / "docs/research/game-studio-mau-comparables-2026-12-01.csv"
        with mau_path.open("r", encoding="utf-8", newline="") as handle:
            mau_rows = list(csv.DictReader(handle))
        self.assertGreaterEqual(len(mau_rows), 8)
        for idx, r in enumerate(mau_rows, start=2):
            self.assertTrue(r["company"].strip(), f"mau line {idx}: blank company")
            self.assertTrue(r["value_source"].strip().startswith("https://"), f"mau line {idx}: non-https value_source")
            self.assertTrue(r["mau_source"].strip().startswith("https://"), f"mau line {idx}: non-https mau_source")

    def test_offline_aso_keyword_scan_csv_is_valid(self) -> None:
        root = Path(__file__).resolve().parents[2]
        path = root / "docs/research/offline-aso-keyword-scan-2026-12-13.csv"
        with path.open("r", encoding="utf-8", newline="") as handle:
            rows = list(csv.DictReader(handle))
        self.assertGreaterEqual(len(rows), 119)
        for idx, r in enumerate(rows, start=2):
            self.assertTrue(r["term"].strip(), f"line {idx}: blank term")
            self.assertRegex(r["read_on"].strip(), r"^\d{4}-\d{2}-\d{2}$", f"line {idx}: bad read_on")
            self.assertTrue(r["store"].strip(), f"line {idx}: blank store")


if __name__ == "__main__":
    unittest.main()
