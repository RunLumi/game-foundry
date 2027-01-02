"""Tests for tools/store_catalog/release_status.py: stranded-build checks, Play cleanup, CLI guards."""
from __future__ import annotations

import io
import sys
import types
import unittest
from contextlib import redirect_stderr
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import release_status  # noqa: E402


class FakeAscError(RuntimeError):
    pass


class FakePlayError(RuntimeError):
    pass


def _fake_game(slug: str = "demo-game", app_id: str = "com.streamentry.demo") -> types.SimpleNamespace:
    return types.SimpleNamespace(slug=slug, app_id=app_id)


def _live_versions_payload(live_build: str = "2") -> dict:
    return {
        "data": [
            {
                "attributes": {
                    "appStoreState": "READY_FOR_SALE",
                    "versionString": "1.0.1",
                    "releaseType": "AFTER_APPROVAL",
                },
                "relationships": {"build": {"data": {"id": "b-live"}}},
            }
        ],
        "included": [
            {"id": "b-live", "type": "builds", "attributes": {"version": live_build}},
        ],
    }


class ReleaseStatusTests(unittest.TestCase):
    def test_find_stranded_valid_build_returns_highest_newer_valid_build(self) -> None:
        builds = [
            {"attributes": {"processingState": "VALID", "version": "2"}},
            {"attributes": {"processingState": "PROCESSING", "version": "99"}},
            {"attributes": {"processingState": "VALID", "version": "invalid"}},
            {"attributes": {"processingState": "VALID", "version": "5"}},
            {"attributes": {"processingState": "VALID", "version": "12"}},
            {"attributes": {"processingState": "VALID", "version": "7"}},
        ]
        self.assertEqual(release_status.find_stranded_valid_build("2", builds), "12")
        self.assertIsNone(release_status.find_stranded_valid_build("12", builds))

    def test_apple_row_flags_stranded_valid_build(self) -> None:
        fake_asc = types.SimpleNamespace(
            AscError=FakeAscError,
            get=lambda path: (
                _live_versions_payload("2")
                if "appStoreVersions" in path
                else {"data": [{"attributes": {"processingState": "VALID", "version": "4"}}]}
            ),
        )
        with mock.patch.dict(sys.modules, {"asc_client": fake_asc}):
            row = release_status.apple_row(_fake_game(), "12345")
        self.assertEqual(row["state"], "READY_FOR_SALE")
        self.assertEqual(row["next_step"], "Live; STRANDED VALID build 4 uploaded and unsubmitted")

    def test_apple_row_warns_instead_of_silently_swallowing_asc_error(self) -> None:
        def fake_get(path: str) -> dict:
            if "appStoreVersions" in path:
                return _live_versions_payload("2")
            raise FakeAscError("GET /builds -> 503: unavailable")

        fake_asc = types.SimpleNamespace(AscError=FakeAscError, get=fake_get)
        stderr = io.StringIO()
        with mock.patch.dict(sys.modules, {"asc_client": fake_asc}), redirect_stderr(stderr):
            row = release_status.apple_row(_fake_game("sample-game"), "12345")
        self.assertEqual(row["state"], "READY_FOR_SALE")
        self.assertEqual(row["next_step"], "Live")
        self.assertIn("warning: sample-game: stranded-build check failed:", stderr.getvalue())
        self.assertIn("503", stderr.getvalue())

    def test_apple_row_does_not_swallow_unexpected_exceptions(self) -> None:
        def fake_get(path: str) -> dict:
            if "appStoreVersions" in path:
                return _live_versions_payload("2")
            raise ZeroDivisionError("unexpected bug")

        fake_asc = types.SimpleNamespace(AscError=FakeAscError, get=fake_get)
        with mock.patch.dict(sys.modules, {"asc_client": fake_asc}):
            with self.assertRaises(ZeroDivisionError):
                release_status.apple_row(_fake_game(), "12345")

    def test_play_row_maps_404_and_cleans_up_edit_on_get_failure(self) -> None:
        calls: list[tuple[str, str]] = []

        def fake_call_404(method: str, url: str, body=None) -> dict:
            raise FakePlayError("HTTP 404: package not found")

        fake_pc_404 = types.SimpleNamespace(BASE="https://play.test", PlayError=FakePlayError, call=fake_call_404)
        with mock.patch.dict(sys.modules, {"play_client": fake_pc_404}):
            row = release_status.play_row(_fake_game())
        self.assertEqual(row["state"], "APP_NOT_CREATED")

        def fake_call_get_fail(method: str, url: str, body=None) -> dict:
            calls.append((method, url))
            if method == "POST":
                return {"id": "edit-99"}
            if method == "GET":
                raise FakePlayError("HTTP 500: track read failed")
            if method == "DELETE":
                raise FakePlayError("HTTP 503: cleanup failed")
            raise AssertionError(f"unexpected {method}")

        fake_pc_fail = types.SimpleNamespace(
            BASE="https://play.test", PlayError=FakePlayError, call=fake_call_get_fail
        )
        stderr = io.StringIO()
        with mock.patch.dict(sys.modules, {"play_client": fake_pc_fail}), redirect_stderr(stderr):
            with self.assertRaises(FakePlayError):
                release_status.play_row(_fake_game("sample-game"))
        self.assertEqual(
            [m for m, _ in calls],
            ["POST", "GET", "DELETE"],
        )
        self.assertIn("warning: sample-game: failed to delete Play edit edit-99:", stderr.getvalue())

    def test_main_missing_args_prints_usage_and_exits_2(self) -> None:
        stderr = io.StringIO()
        with redirect_stderr(stderr):
            code = release_status.main([])
        self.assertEqual(code, 2)
        self.assertIn("Usage:", stderr.getvalue())


if __name__ == "__main__":
    unittest.main()
