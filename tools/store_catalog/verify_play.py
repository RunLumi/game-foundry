"""Check an existing US price ledger against public Google Play offers, without credentials."""
import argparse
import csv
import json
import re
from concurrent.futures import ThreadPoolExecutor
from decimal import Decimal, InvalidOperation
from html.parser import HTMLParser
from urllib.error import HTTPError
from urllib.parse import parse_qs, urlsplit
from urllib.request import Request, urlopen


class Offers(HTMLParser):
    def __init__(self):
        super().__init__()
        self.active = False
        self.apps = []

    def handle_starttag(self, tag, attrs):
        if tag == "script":
            self.active = dict(attrs).get("type") == "application/ld+json"

    def handle_endtag(self, tag):
        if tag == "script":
            self.active = False

    def handle_data(self, data):
        if self.active:
            item = json.loads(data)
            if isinstance(item, dict) and item.get("@type") == "SoftwareApplication":
                self.apps.append(item)


def price(page, package):
    parser = Offers()
    parser.feed(page)
    app, = parser.apps
    if parse_qs(urlsplit(app["url"]).query).get("id") != [package]:
        raise ValueError("different package")
    if app["author"]["name"] != "Cloudjet Solutions PTE.":
        raise ValueError("different publisher")
    offer, = app["offers"]
    if offer["priceCurrency"] != "USD" or offer["availability"] != "https://schema.org/InStock":
        raise ValueError("unverified currency or availability")
    amount = Decimal(str(offer["price"]))
    if not amount.is_finite() or amount < 0:
        raise ValueError("invalid price")
    return amount


def check(row):
    package = row["package"]
    if not re.fullmatch(r"[A-Za-z0-9_.]+", package):
        return package, "unknown", "invalid package"
    url = f"https://play.google.com/store/apps/details?id={package}&hl=en_US&gl=US"
    try:
        with urlopen(Request(url, headers={"User-Agent": "Mozilla/5.0"}), timeout=25) as response:
            amount = price(response.read().decode("utf-8"), package)
        return package, "paid" if amount else "free download", str(amount)
    except HTTPError as error:
        return package, "unknown", f"HTTP {error.code}"
    except (ValueError, TypeError, KeyError, OSError, InvalidOperation) as error:
        return package, "unknown", str(error)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("ledger")
    args = cli.parse_args()
    with open(args.ledger, encoding="utf-8", newline="") as source, ThreadPoolExecutor(4) as pool:
        results = list(pool.map(check, csv.DictReader(source)))
    for result in results:
        print(*result, sep=" | ")
    # Unknown is not free. Distinguish an incomplete scan from a confirmed charge.
    statuses = {status for _, status, _ in results}
    raise SystemExit(1 if "paid" in statuses else 2 if "unknown" in statuses or not results else 0)
