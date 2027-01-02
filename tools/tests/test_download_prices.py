import unittest

from tools.store_catalog.release_audit import download_prices


class DownloadPriceTests(unittest.TestCase):
    def test_platforms_are_independent(self):
        report = download_prices({
            "cards": {"apple": {"live": True, "price": 0.0}, "play": {"live": True, "price": 2}},
            "draft": {"apple": {"live": False, "price": 1}},
        })
        self.assertEqual(report["apple"], {"free": ["cards"], "paid": [], "unknown": []})
        self.assertEqual(report["play"], {"free": [], "paid": ["cards"], "unknown": []})

    def test_unverified_is_not_free(self):
        for price in (None, False, True, "0", -1, float("nan"), float("inf")):
            with self.subTest(price=price):
                report = download_prices({"game": {"apple": {"live": True, "price": price},
                                                   "play": {"live": True}}})
                for groups in report.values():
                    self.assertEqual(groups["unknown"], ["game"])
