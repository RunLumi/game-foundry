"""An App Store text push must work for a listing without promotional text and leave that field alone."""
import sys
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "store_catalog"))
import asc_listing_text as listing  # noqa: E402

LOCALIZATIONS = {"data": [{"id": "loc", "attributes": {"locale": "en-US"}}]}


class PromotionalText(unittest.TestCase):
    def sent(self, **extra: str) -> dict:
        apple = {"description": "d", "keywords": "k", "support_url": "s", **extra}
        with mock.patch.object(listing, "editable_version", return_value="v"), \
                mock.patch.object(listing.asc, "get", return_value=LOCALIZATIONS), \
                mock.patch.object(listing.asc, "patch") as patch:
            listing.set_version("app", {"apple": apple})
        return patch.call_args_list[-1].args[3]

    def test_missing_text_is_not_sent(self) -> None:
        self.assertNotIn("promotionalText", self.sent())

    def test_present_text_is_sent(self) -> None:
        self.assertEqual(self.sent(promotional_text="p")["promotionalText"], "p")


if __name__ == "__main__":
    unittest.main()
