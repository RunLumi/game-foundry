"""Google Play publisher scripts must clean up uncommitted and read-only edits."""
from __future__ import annotations

import io
import sys
import tempfile
import unittest
from contextlib import redirect_stderr
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import play_bundle  # noqa: E402
import play_listing  # noqa: E402
import play_publish  # noqa: E402
from catalog import select  # noqa: E402

SLUG = "farkle-table"


class PlayEditCleanupTests(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.out = Path(self.tmp.name)
        self.game = select([SLUG])[0]
        self.code = int(self.game.metadata()["release_decisions"]["version_code"])
        play_dir = self.out / SLUG / "play"
        play_dir.mkdir(parents=True)
        (play_dir / "icon512.png").write_bytes(b"icon")
        (play_dir / "feature.png").write_bytes(b"feature")
        shots = self.out / SLUG / "shots" / "play"
        shots.mkdir(parents=True)
        (shots / "01.png").write_bytes(b"shot")
        (self.out / SLUG / f"{SLUG}.aab").write_bytes(b"aab")

    def _fake_play(self, calls: list[tuple[str, str]], *, uploaded_code: int | None = None,
                   fail_match: str | None = None, fail_delete: bool = False):
        seq = 0

        def call(method: str, url: str, body=None, raw=None, content_type="application/json") -> dict:
            nonlocal seq
            calls.append((method, url))
            if method == "DELETE" and url.endswith(("/e1", "/e2")) and fail_delete:
                raise play_publish.play.PlayError("delete failed")
            if fail_match and fail_match in url and method != "DELETE":
                raise play_publish.play.PlayError(f"boom {fail_match}")
            if method == "POST" and url.endswith("/edits"):
                seq += 1
                return {"id": f"e{seq}"}
            if method == "GET" and url.endswith("/bundles"):
                return {"bundles": []}
            if method == "POST" and "bundles?uploadType=media" in url:
                return {"versionCode": self.code if uploaded_code is None else uploaded_code}
            if method == "GET" and url.endswith("/tracks/production"):
                return {"releases": [{"status": "draft", "versionCodes": [str(self.code)]}]}
            return {}

        return call

    def test_play_publish_deletes_read_only_edit_on_success(self) -> None:
        calls: list[tuple[str, str]] = []
        with mock.patch.object(play_publish.play, "call", side_effect=self._fake_play(calls)):
            out = play_publish.publish(self.game, self.out, "draft", self.code)
        self.assertIn("committed", out)
        self.assertTrue(any(m == "POST" and u.endswith("/e1:commit") for m, u in calls))
        self.assertFalse(any(m == "DELETE" and u.endswith("/e1") for m, u in calls))
        self.assertIn(("DELETE", f"{play_publish.play.BASE}/{self.game.app_id}/edits/e2"), calls)

    def test_play_publish_deletes_main_edit_on_error_and_preserves_original_error(self) -> None:
        for fail_delete in (False, True):
            calls: list[tuple[str, str]] = []
            stderr = io.StringIO()
            with self.subTest(fail_delete=fail_delete), \
                    mock.patch.object(play_publish.play, "call",
                                      side_effect=self._fake_play(calls, uploaded_code=self.code + 1,
                                                                  fail_delete=fail_delete)), \
                    redirect_stderr(stderr):
                with self.assertRaisesRegex(play_publish.play.PlayError, "versionCode"):
                    play_publish.publish(self.game, self.out, "draft", self.code)
            self.assertIn(("DELETE", f"{play_publish.play.BASE}/{self.game.app_id}/edits/e1"), calls)
            self.assertFalse(any(u.endswith(":commit") or u.endswith("/e2") for _, u in calls))
            if fail_delete:
                self.assertIn(f"warning: {SLUG}: failed to delete Play edit e1:", stderr.getvalue())
            else:
                self.assertEqual(stderr.getvalue(), "")

    def test_play_publish_deletes_read_only_edit_when_track_read_fails(self) -> None:
        calls: list[tuple[str, str]] = []
        with mock.patch.object(play_publish.play, "call",
                               side_effect=self._fake_play(calls, fail_match="e2/tracks/production")):
            with self.assertRaisesRegex(play_publish.play.PlayError, "boom"):
                play_publish.publish(self.game, self.out, "draft", self.code)
        self.assertIn(("DELETE", f"{play_publish.play.BASE}/{self.game.app_id}/edits/e2"), calls)

    def test_play_listing_deletes_edit_only_on_error(self) -> None:
        png = self.out / SLUG / "play" / "icon512.png"
        fake_gfx = {"icon": [png], "featureGraphic": [png], "phoneScreenshots": [png]}

        ok_calls: list[tuple[str, str]] = []
        with mock.patch.object(play_listing, "graphics", return_value=fake_gfx), \
                mock.patch.object(play_listing, "translations", return_value={}), \
                mock.patch.object(play_listing, "remove_unsupported"), \
                mock.patch.object(play_listing.play, "call", side_effect=self._fake_play(ok_calls)):
            out = play_listing.push(self.game)
        self.assertIn("committed", out)
        self.assertFalse(any(m == "DELETE" and u.endswith("/e1") for m, u in ok_calls))

        fail_calls: list[tuple[str, str]] = []
        with mock.patch.object(play_listing, "graphics", return_value=fake_gfx), \
                mock.patch.object(play_listing, "translations", return_value={}), \
                mock.patch.object(play_listing, "remove_unsupported"), \
                mock.patch.object(play_listing.play, "call",
                                  side_effect=self._fake_play(fail_calls, fail_match="listings/en-US/icon")):
            with self.assertRaisesRegex(play_listing.play.PlayError, "boom"):
                play_listing.push(self.game)
        self.assertIn(("DELETE", f"{play_listing.play.BASE}/{self.game.app_id}/edits/e1"), fail_calls)
        self.assertFalse(any(u.endswith(":commit") for _, u in fail_calls))

    def test_play_bundle_deletes_edit_only_on_error(self) -> None:
        ok_calls: list[tuple[str, str]] = []
        with mock.patch.object(play_bundle.play, "call", side_effect=self._fake_play(ok_calls)):
            out = play_bundle.stage(self.game, self.out)
        self.assertIn("committed", out)
        self.assertFalse(any(m == "DELETE" and u.endswith("/e1") for m, u in ok_calls))

        fail_calls: list[tuple[str, str]] = []
        with mock.patch.object(play_bundle.play, "call",
                               side_effect=self._fake_play(fail_calls, uploaded_code=self.code + 1)):
            with self.assertRaisesRegex(play_bundle.play.PlayError, "versionCode"):
                play_bundle.stage(self.game, self.out)
        self.assertIn(("DELETE", f"{play_bundle.play.BASE}/{self.game.app_id}/edits/e1"), fail_calls)
        self.assertFalse(any(u.endswith(":commit") for _, u in fail_calls))


if __name__ == "__main__":
    unittest.main()
