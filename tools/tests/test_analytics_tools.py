"""Unit tests for tools/analytics/playtest_log.py and monetization_readiness.py."""
from __future__ import annotations

import contextlib
import io
import json
import sys
import tempfile
import unittest
from datetime import date, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "analytics"))

import monetization_readiness  # noqa: E402
import playtest_log  # noqa: E402


def _valid_session(**overrides) -> dict:
    base = {
        "session_id": "s-1",
        "date": date.today().isoformat(),
        "game_slug": "farkle-table",
        "platform": "ios",
        "device_model": "iPhone 15",
        "age_band": "50-64",
        "time_to_first_move_sec": 4.2,
        "mis_taps": 0,
        "unaided_completion": True,
        "voluntary_replay": False,
        "large_text_used": True,
    }
    base.update(overrides)
    return base


class PlaytestLogTests(unittest.TestCase):
    def test_repo_template_is_valid_empty_log(self) -> None:
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            code = playtest_log.main([str(ROOT / "docs/qa/playtest-sessions-template.json")])
        self.assertEqual(code, 0)
        self.assertIn("0 recorded sessions", out.getvalue())

    def test_rejects_non_finite_negative_and_bool_numbers(self) -> None:
        for field in ("time_to_first_move_sec", "mis_taps"):
            for bad in (float("nan"), float("inf"), float("-inf"), -1, True, False, "3"):
                with self.subTest(field=field, bad=bad):
                    errs = playtest_log.validate_session(_valid_session(**{field: bad}))
                    self.assertTrue(any(f"invalid {field}" in e for e in errs), errs)

    def test_rejects_none_and_non_string_required_fields(self) -> None:
        for field in ("session_id", "date", "game_slug", "platform", "device_model", "age_band"):
            for bad in (None, "", "   ", 123):
                with self.subTest(field=field, bad=bad):
                    errs = playtest_log.validate_session(_valid_session(**{field: bad}))
                    self.assertIn(f"missing {field}", errs)

    def test_rejects_future_and_invalid_dates_and_bad_enums_or_booleans(self) -> None:
        tomorrow = (date.today() + timedelta(days=1)).isoformat()
        self.assertIn(f"future date {tomorrow}", playtest_log.validate_session(_valid_session(date=tomorrow)))
        self.assertIn("invalid date not-a-date", playtest_log.validate_session(_valid_session(date="not-a-date")))
        self.assertTrue(any("invalid platform" in e for e in playtest_log.validate_session(_valid_session(platform="web"))))
        self.assertTrue(any("invalid age_band" in e for e in playtest_log.validate_session(_valid_session(age_band="40+"))))
        self.assertTrue(any("invalid boolean" in e for e in playtest_log.validate_session(_valid_session(large_text_used="yes"))))

    def test_main_rejects_non_object_root_and_duplicate_session_ids(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            bad_root = Path(tmp) / "bad.json"
            bad_root.write_text("[]", encoding="utf-8")
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                self.assertEqual(playtest_log.main([str(bad_root)]), 1)
            self.assertIn("root JSON value must be an object", out.getvalue())

            dup_log = Path(tmp) / "dup.json"
            dup_log.write_text(
                json.dumps({"sessions": [_valid_session(session_id="s-1"), _valid_session(session_id=" s-1 ")]}),
                encoding="utf-8",
            )
            out = io.StringIO()
            with contextlib.redirect_stdout(out):
                self.assertEqual(playtest_log.main([str(dup_log)]), 1)
            self.assertIn("duplicate session_id 's-1'", out.getvalue())

    def test_summarize_keeps_age_bands_separate(self) -> None:
        sessions = [
            _valid_session(session_id="s-1", age_band="40-49", time_to_first_move_sec=2.0, unaided_completion=True, voluntary_replay=True),
            _valid_session(session_id="s-2", age_band="65+", time_to_first_move_sec=6.0, unaided_completion=False, voluntary_replay=None),
            _valid_session(session_id="s-3", age_band="65+", time_to_first_move_sec=10.0, unaided_completion=True, voluntary_replay=None),
        ]
        rep = playtest_log.summarize_sessions(sessions)
        self.assertEqual(rep["total_sessions"], 3)
        by_band = {g["age_band"]: g for g in rep["groups"]}
        self.assertEqual(set(by_band), {"40-49", "65+"})
        self.assertEqual(by_band["40-49"]["median_time_to_first_move_sec"], 2.0)
        self.assertEqual(by_band["40-49"]["unaided_completion_rate"], 1.0)
        self.assertEqual(by_band["40-49"]["voluntary_replay_rate"], 1.0)
        self.assertEqual(by_band["65+"]["n"], 2)
        self.assertEqual(by_band["65+"]["median_time_to_first_move_sec"], 8.0)
        self.assertEqual(by_band["65+"]["unaided_completion_rate"], 0.5)
        self.assertIsNone(by_band["65+"]["voluntary_replay_rate"])


class MonetizationReadinessTests(unittest.TestCase):
    def test_evaluate_sums_platforms_and_requires_owner_authorization(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / "sites/puzzles/data").mkdir(parents=True)
            (root / "store").mkdir(parents=True)
            (root / "sites/puzzles/data/store_live.json").write_text(
                json.dumps({
                    "games": {
                        "alpha": {"apple": {"live": True}, "play": {"live": True}},
                        "beta": {"apple": {"live": True}, "play": {"live": False}},
                        "draft": {"apple": {"live": False}, "play": {"live": False}},
                    }
                }),
                encoding="utf-8",
            )
            header = (
                "date,game_slug,platform,country,capture_method,impressions,product_page_views,"
                "first_time_downloads,organic_search_downloads,d1_retention_pct,d7_retention_pct,"
                "d30_retention_pct,active_devices_30d,crashes,ratings_count,average_rating,notes\n"
            )
            rows = [
                "2026-12-20,alpha,ios,US,api,100,10,300,0,,,,,,,,\n",
                "2026-12-20,alpha,android,US,api,100,10,250,0,,,,,,,,\n",
                "2026-12-20,beta,ios,US,api,100,10,499,0,,,,,,,,\n",
                "2026-12-20,draft,ios,US,api,100,10,999,0,,,,,,,,\n",
            ]
            (root / "store/metrics-daily.csv").write_text(header + "".join(rows), encoding="utf-8")
            res = monetization_readiness.evaluate(root, min_downloads=500)
        self.assertEqual(res["min_verified_downloads"], 500)
        self.assertEqual(res["below_threshold_count"], 1)
        self.assertEqual(
            res["eligible_to_propose"],
            [{
                "slug": "alpha",
                "verified_downloads": 550,
                "apple_live": True,
                "play_live": True,
                "owner_authorization": "REQUIRED_PENDING",
            }],
        )

    def test_evaluate_runs_on_repository(self) -> None:
        res = monetization_readiness.evaluate(ROOT)
        self.assertEqual(res["min_verified_downloads"], 500)
        self.assertIsInstance(res["eligible_to_propose"], list)
        self.assertGreaterEqual(res["below_threshold_count"], 0)


if __name__ == "__main__":
    unittest.main()
