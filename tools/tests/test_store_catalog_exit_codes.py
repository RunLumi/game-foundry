"""Store catalog CLI entrypoints must reject missing args and return non-zero on failures."""
from __future__ import annotations

import contextlib
import io
import json
import os
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

try:
    import jwt  # noqa: F401
except ImportError:
    sys.modules["jwt"] = types.ModuleType("jwt")

import asc_listing  # noqa: E402
import asc_media  # noqa: E402
import asc_submit  # noqa: E402
import play_publish  # noqa: E402

SLUG = "farkle-table"


class StoreCatalogExitCodeTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.apps = self.root / "apple_apps.json"
        self.apps.write_text(json.dumps({SLUG: {"apple_id": "123456789"}}), encoding="utf-8")

    def test_asc_submit_guards_and_exit_codes(self) -> None:
        for argv in ([], ["--cancel"]):
            with self.subTest(argv=argv), self.assertRaises(SystemExit):
                asc_submit.main(argv)

        out = io.StringIO()
        with mock.patch.object(asc_submit, "submit", side_effect=asc_submit.asc.AscError("boom")), \
                contextlib.redirect_stdout(out):
            code = asc_submit.main([str(self.apps), SLUG])
        self.assertEqual(code, 1)
        self.assertIn("FAIL boom", out.getvalue())

        out = io.StringIO()
        with mock.patch.object(asc_submit, "cancel_pending", side_effect=asc_submit.asc.AscError("nope")), \
                contextlib.redirect_stdout(out):
            code = asc_submit.main(["--cancel", str(self.apps), SLUG])
        self.assertEqual(code, 1)
        self.assertIn("CANCEL FAIL nope", out.getvalue())

        out = io.StringIO()
        with mock.patch.object(asc_submit, "submit", return_value="no-open-version READY_FOR_SALE"), \
                contextlib.redirect_stdout(out):
            code = asc_submit.main([str(self.apps), SLUG])
        self.assertEqual(code, 0)
        self.assertIn("no-open-version READY_FOR_SALE", out.getvalue())

    def test_asc_media_guards_and_exit_codes(self) -> None:
        for argv in ([], ["--replace"], ["--brand"]):
            with self.subTest(argv=argv), self.assertRaises(SystemExit):
                asc_media.main(argv)

        env = {"STORE_OUT": str(self.root)}
        out = io.StringIO()
        with mock.patch.dict(os.environ, env), contextlib.redirect_stdout(out):
            code = asc_media.main([str(self.apps), SLUG])
        self.assertEqual(code, 1)
        self.assertIn("FAIL no screenshots in", out.getvalue())

        shot_dir = self.root / SLUG / "shots" / "apple"
        shot_dir.mkdir(parents=True)
        (shot_dir / "01.png").write_bytes(b"png")

        for exc in (asc_media.asc.AscError("api"), OSError("disk")):
            out = io.StringIO()
            with self.subTest(exc=type(exc).__name__), \
                    mock.patch.dict(os.environ, env), \
                    mock.patch.object(asc_media, "en_us_localization", return_value="loc-1"), \
                    mock.patch.object(asc_media, "screenshot_set", return_value=("set-1", 0)), \
                    mock.patch.object(asc_media, "upload", side_effect=exc), \
                    contextlib.redirect_stdout(out):
                code = asc_media.main([str(self.apps), SLUG])
            self.assertEqual(code, 1)
            self.assertIn("FAIL", out.getvalue())

        out = io.StringIO()
        with mock.patch.dict(os.environ, env), \
                mock.patch.object(asc_media, "en_us_localization", return_value="loc-1"), \
                mock.patch.object(asc_media, "screenshot_set", return_value=("set-1", 0)), \
                mock.patch.object(asc_media, "upload"), \
                contextlib.redirect_stdout(out):
            code = asc_media.main([str(self.apps), SLUG])
        self.assertEqual(code, 0)
        self.assertIn("uploaded 1", out.getvalue())

    def test_asc_listing_guards_and_exit_codes(self) -> None:
        with self.assertRaises(SystemExit):
            asc_listing.main([])

        territories = {"data": [{"id": "USA"}]}
        out = io.StringIO()
        with mock.patch.object(asc_listing, "review_contact", return_value={}), \
                mock.patch.object(asc_listing.asc, "get", return_value=territories), \
                mock.patch.object(asc_listing, "set_app_info"), \
                mock.patch.object(asc_listing, "set_version", return_value="v1"), \
                mock.patch.object(asc_listing, "set_free_price", side_effect=asc_listing.asc.AscError("price err")), \
                mock.patch.object(asc_listing, "set_availability"), \
                contextlib.redirect_stdout(out):
            code = asc_listing.main([str(self.apps), SLUG])
        self.assertEqual(code, 1)
        printed = out.getvalue()
        self.assertIn("price=FAIL price err", printed)
        self.assertIn("availability=ok", printed)

        out = io.StringIO()
        with mock.patch.object(asc_listing, "review_contact", return_value={}), \
                mock.patch.object(asc_listing.asc, "get", return_value=territories), \
                mock.patch.object(asc_listing, "set_app_info"), \
                mock.patch.object(asc_listing, "set_version", return_value="v1"), \
                mock.patch.object(asc_listing, "set_free_price"), \
                mock.patch.object(asc_listing, "set_availability"), \
                contextlib.redirect_stdout(out):
            code = asc_listing.main([str(self.apps), SLUG])
        self.assertEqual(code, 0)
        self.assertIn("price=ok availability=ok", out.getvalue())

    def test_play_publish_exit_codes(self) -> None:
        env = {"STORE_OUT": str(self.root)}
        out = io.StringIO()
        with mock.patch.dict(os.environ, env), \
                mock.patch.object(play_publish, "publish", side_effect=play_publish.play.PlayError("play err")), \
                contextlib.redirect_stdout(out):
            code = play_publish.main(["--status", "draft", SLUG])
        self.assertEqual(code, 1)
        self.assertIn("FAIL play err", out.getvalue())

        out = io.StringIO()
        with mock.patch.dict(os.environ, env), \
                mock.patch.object(play_publish, "publish", return_value="committed versionCodes=[1]"), \
                contextlib.redirect_stdout(out):
            code = play_publish.main(["--status", "draft", SLUG])
        self.assertEqual(code, 0)
        self.assertIn("committed versionCodes=[1]", out.getvalue())


if __name__ == "__main__":
    unittest.main()
