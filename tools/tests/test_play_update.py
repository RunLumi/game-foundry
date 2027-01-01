"""An update must send the store text and the build in one Play edit, and never a build without statistics."""
from __future__ import annotations

import sys
import tempfile
import unittest
import zipfile
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import play_update as pu  # noqa: E402
from catalog import select  # noqa: E402

SLUG = "farkle-table"


def bundle(folder: Path, *names: str) -> Path:
    path = folder / SLUG / f"{SLUG}.aab"
    path.parent.mkdir(parents=True)
    with zipfile.ZipFile(path, "w") as z:
        for name in names:
            z.writestr(name, "x")
    return path


class PlayUpdateTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.out = Path(self.tmp.name)
        self.game = select([SLUG])[0]
        self.code = int(self.game.metadata()["release_decisions"]["version_code"])
        self.calls: list[tuple] = []

    def fake(self, live: int, fail: str = ""):
        def call(method, url, body=None, raw=None, content_type="application/json"):
            self.calls.append((method, url.split("/applications/")[-1], body))
            if fail and fail in url:
                raise pu.play.PlayError("refused")
            if method == "POST" and url.endswith("/edits"):
                return {"id": "E"}
            if method == "GET" and url.endswith("/tracks/production"):
                return {"releases": [{"status": "completed", "versionCodes": [str(live)]}]}
            if "bundles?uploadType" in url:
                return {"versionCode": self.code}
            return {}
        return mock.patch.object(pu.play, "call", side_effect=call)

    def test_a_build_without_telemetry_is_refused_before_any_edit(self):
        bundle(self.out, "base/assets/project.binary")
        with self.fake(live=self.code - 1), self.assertRaisesRegex(ValueError, "telemetry"):
            pu.update(self.game, self.out)
        self.assertEqual(self.calls, [])

    def test_text_build_and_track_share_one_edit(self):
        bundle(self.out, "base/assets/telemetry.cfg")
        with self.fake(live=self.code - 1):
            pu.update(self.game, self.out)
        self.assertEqual(sum(u.endswith("/edits") for _, u, _ in self.calls), 1)
        commits = [i for i, (_, u, _) in enumerate(self.calls) if u.endswith(":commit")]
        self.assertEqual(commits, [len(self.calls) - 1])
        listings = {u.rsplit("/", 1)[1]: b for m, u, b in self.calls if m == "PUT" and "/listings/" in u}
        self.assertGreater(len(listings), 80)
        self.assertIn("usage statistics", listings["en-US"]["fullDescription"])
        track = next(b for m, u, b in self.calls if m == "PUT" and u.endswith("/tracks/production"))
        release = track["releases"][0]
        self.assertEqual((release["status"], release["versionCodes"]), ("completed", [str(self.code)]))
        self.assertLessEqual(len(release["releaseNotes"][0]["text"]), 500)

    def test_a_code_that_is_not_newer_is_refused_and_the_edit_dropped(self):
        bundle(self.out, "base/assets/telemetry.cfg")
        with self.fake(live=self.code), self.assertRaisesRegex(ValueError, "not newer"):
            pu.update(self.game, self.out)
        self.assertEqual(self.calls[-1][0], "DELETE")

    def test_a_refused_listing_stops_the_update(self):
        bundle(self.out, "base/assets/telemetry.cfg")
        with self.fake(live=self.code - 1, fail="/listings/de-DE"), self.assertRaises(pu.play.PlayError):
            pu.update(self.game, self.out)
        self.assertFalse(any(u.endswith(":commit") for _, u, _ in self.calls))
        self.assertEqual(self.calls[-1][0], "DELETE")

    def test_cleanup_delete_failure_preserves_original_error(self):
        bundle(self.out, "base/assets/telemetry.cfg")

        def call(method, url, body=None, raw=None, content_type="application/json"):
            self.calls.append((method, url.split("/applications/")[-1], body))
            if method == "POST" and url.endswith("/edits"):
                return {"id": "E"}
            if method == "GET" and url.endswith("/tracks/production"):
                return {"releases": [{"status": "completed", "versionCodes": [str(self.code)]}]}
            if method == "DELETE":
                raise pu.play.PlayError("delete failed")
            return {}

        with mock.patch.object(pu.play, "call", side_effect=call), \
                self.assertRaisesRegex(ValueError, "not newer"):
            pu.update(self.game, self.out)
        self.assertEqual(self.calls[-1][0], "DELETE")


if __name__ == "__main__":
    unittest.main()
