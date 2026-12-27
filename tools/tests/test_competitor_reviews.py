"""The review feed is often empty for no reason; that must read as unknown, not as 0 reviews."""
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "store_catalog"))
import competitors  # noqa: E402

EMPTY = {"feed": {"title": {"label": "Customer Reviews"}}}
FULL = {"feed": {"entry": [{"im:rating": {"label": "2"}, "updated": {"label": "2026-12-01T00:00:00"},
                            "title": {"label": "Ads"}, "content": {"label": "Too many"}}]}}


class Reviews(unittest.TestCase):
    def read(self, *answers):
        with mock.patch.object(competitors, "fetch", side_effect=answers) as fetch:
            return competitors.reviews(1, attempts=len(answers), wait=0), fetch

    def test_empty_feed_is_asked_again_past_the_cache(self):
        got, fetch = self.read(EMPTY, OSError("tls"), FULL)
        self.assertEqual([r["rating"] for r in got], [2])
        self.assertEqual(len({c.args[0] for c in fetch.call_args_list}), 3)

    def test_feed_that_stays_empty_is_unknown(self):
        self.assertIsNone(self.read(EMPTY, EMPTY)[0])


if __name__ == "__main__":
    unittest.main()
