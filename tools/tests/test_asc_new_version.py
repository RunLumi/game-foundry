"""Tests for tools/store_catalog/asc_new_version.py: version reuse/creation, en-US guard, batch resilience."""
from __future__ import annotations

import io
import json
import sys
import tempfile
import types
import unittest
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))


class FakeAscError(RuntimeError):
    pass


def _load_module():
    fake_asc = types.ModuleType("asc_client")
    fake_asc.AscError = FakeAscError
    fake_asc.get = lambda path: {"data": []}
    fake_asc.post = lambda *_args, **_kwargs: {"data": {"id": "v-new"}}
    fake_asc.patch = lambda *_args, **_kwargs: {}
    fake_asc.rel = lambda kind, item_id: {"data": {"type": kind, "id": item_id}}
    fake_listing = types.ModuleType("asc_listing")
    fake_listing.COPYRIGHT = "2027 Test"
    fake_text = types.ModuleType("asc_listing_text")
    fake_text.EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED"}
    fake_unsup = types.ModuleType("unsupported_locales")
    fake_unsup.apple = lambda _app_id: None
    sys.modules.pop("asc_new_version", None)
    with mock.patch.dict(
        sys.modules,
        {
            "asc_client": fake_asc,
            "asc_listing": fake_listing,
            "asc_listing_text": fake_text,
            "unsupported_locales": fake_unsup,
        },
    ):
        import asc_new_version  # noqa: E402
    return asc_new_version, fake_asc


class AscNewVersionTests(unittest.TestCase):
    def setUp(self) -> None:
        self.mod, self.asc = _load_module()

    def test_open_version_creates_when_none_editable(self) -> None:
        calls: list[tuple[str, str]] = []
        self.asc.get = lambda _path: {"data": [{"id": "v1", "attributes": {"appStoreState": "READY_FOR_SALE", "versionString": "1.0.0"}}]}
        self.asc.post = lambda kind, path, _attrs, _rels: (calls.append(("POST", path)) or {"data": {"id": "v2"}})
        self.asc.patch = lambda *_args: calls.append(("PATCH", "unexpected"))
        vid, how = self.mod.open_version("123")
        self.assertEqual((vid, how), ("v2", "created"))
        self.assertEqual(calls, [("POST", "/v1/appStoreVersions")])

    def test_open_version_reuses_and_patches_only_when_version_differs(self) -> None:
        patched: list[tuple[str, dict]] = []
        self.asc.get = lambda _path: {"data": [{"id": "v1", "attributes": {"appStoreState": "PREPARE_FOR_SUBMISSION", "versionString": self.mod.VERSION_NAME}}]}
        self.asc.patch = lambda _kind, path, _vid, attrs: patched.append((path, attrs))
        self.assertEqual(self.mod.open_version("123"), ("v1", "reused"))
        self.assertEqual(patched, [])

        self.asc.get = lambda _path: {"data": [{"id": "v1", "attributes": {"appStoreState": "PREPARE_FOR_SUBMISSION", "versionString": "0.9.9"}}]}
        self.assertEqual(self.mod.open_version("123"), ("v1", "reused"))
        self.assertEqual(patched, [("/v1/appStoreVersions/v1", {"versionString": self.mod.VERSION_NAME})])

    def test_set_whats_new_patches_en_us_and_fails_clearly_when_missing(self) -> None:
        patched: list[tuple[str, dict]] = []
        self.asc.get = lambda _path: {"data": [{"id": "loc-fr", "attributes": {"locale": "fr-FR"}}, {"id": "loc-en", "attributes": {"locale": "en-US"}}]}
        self.asc.patch = lambda _kind, path, _vid, attrs: patched.append((path, attrs))
        self.mod.set_whats_new("v2", "Bug fixes.")
        self.assertEqual(patched, [("/v1/appStoreVersionLocalizations/loc-en", {"whatsNew": "Bug fixes."})])

        self.asc.get = lambda _path: {"data": [{"id": "loc-fr", "attributes": {"locale": "fr-FR"}}]}
        with self.assertRaisesRegex(FakeAscError, "en-US localization missing on version v2"):
            self.mod.set_whats_new("v2", "Bug fixes.")

    def test_main_missing_args_prints_usage_and_exits_2(self) -> None:
        stderr = io.StringIO()
        with redirect_stderr(stderr):
            code = self.mod.main([])
        self.assertEqual(code, 2)
        self.assertIn("Usage:", stderr.getvalue())

    def test_main_missing_app_id_does_not_abort_remaining_games(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            apps_path = Path(tmp) / "apps.json"
            apps_path.write_text(json.dumps({"good-game": {"apple_id": "456"}}), encoding="utf-8")
            missing = types.SimpleNamespace(slug="missing-game", metadata=lambda: {"apple": {"release_notes": "n"}})
            good = types.SimpleNamespace(slug="good-game", metadata=lambda: {"apple": {"release_notes": "Fixed"}})
            removed: list[str] = []
            stdout = io.StringIO()
            with (
                mock.patch.object(self.mod, "select", return_value=[missing, good]),
                mock.patch.object(self.mod, "open_version", return_value=("v9", "created")),
                mock.patch.object(self.mod, "remove_unsupported", side_effect=removed.append),
                mock.patch.object(self.mod, "set_whats_new") as set_notes,
                redirect_stdout(stdout),
            ):
                code = self.mod.main([str(apps_path), "missing-game", "good-game"])
        self.assertEqual(code, 1)
        self.assertIn("missing-game FAIL", stdout.getvalue())
        self.assertIn("good-game", stdout.getvalue())
        self.assertEqual(removed, ["456"])
        set_notes.assert_called_once_with("v9", "Fixed")

    def test_main_returns_0_when_all_games_succeed(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            apps_path = Path(tmp) / "apps.json"
            apps_path.write_text(json.dumps({"good-game": {"apple_id": "456"}}), encoding="utf-8")
            good = types.SimpleNamespace(slug="good-game", metadata=lambda: {"apple": {"release_notes": "New"}})
            stdout = io.StringIO()
            with (
                mock.patch.object(self.mod, "select", return_value=[good]),
                mock.patch.object(self.mod, "open_version", return_value=("v9", "reused")),
                mock.patch.object(self.mod, "remove_unsupported"),
                mock.patch.object(self.mod, "set_whats_new"),
                redirect_stdout(stdout),
            ):
                code = self.mod.main([str(apps_path), "good-game"])
        self.assertEqual(code, 0)
        self.assertIn("good-game", stdout.getvalue())


if __name__ == "__main__":
    unittest.main()
