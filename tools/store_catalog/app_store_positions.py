"""Record where each live game stands in App Store search for the words a stranger would type.

Apple shows no install count in public, and our API key cannot read App Analytics. This is the nearest
number anyone can read without a sign-in: the position of the game in Apple's public iTunes Search API,
which only approximates the order people see in the App Store. It is not a count of searches,
downloads or active users (MAU), and a position says nothing about how many people type the phrase.

  app_store_positions.py read [--country us]     search every phrase, add today's rows to store/app-store-positions.csv
  app_store_positions.py report [--country us]   the latest reading, and what moved since the one before

The phrases are in store/app-store-phrases.csv: the plain name of the game, without our brand, and
where it helps one longer form. Keep a phrase once it has readings, or its history ends.

Apple allows about 20 requests a minute, and large answers are slow: allow 5 to 12 minutes for a reading.
Run from the repo root as python3 tools/store_catalog/app_store_positions.py ...
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import io
import json
import re
import statistics
import sys
import time
import urllib.parse
from collections import Counter
from pathlib import Path
from typing import Callable

from site_http import get
from site_store_live import LOOKUP, USER_AGENT, apple_ids, package

ROOT = Path(__file__).resolve().parents[2]
PHRASES = ROOT / "store" / "app-store-phrases.csv"
OUT = ROOT / "store" / "app-store-positions.csv"
SEARCH = "https://itunes.apple.com/search"
# live_name: the name in that country's store on that day, which can be older than the one in the repo.
# position: empty when the game is not among the results. top10_ratings: the median number of ratings
# of the ten apps in front, a hint of how hard the phrase is.
FIELDS = ["date", "country", "slug", "phrase", "live_name", "position", "results", "top10_ratings"]
LIMIT = 200  # the most Apple returns
PAUSE = 3.2  # seconds from one request to the next
BANDS = [("top 10", 1, 10), ("11 to 50", 11, 50), ("51 to 200", 51, LIMIT)]

Row = dict[str, str]
Fetch = Callable[[str], tuple[int, dict[str, str], bytes]]


def load(path: Path) -> list[Row]:
    if not path.is_file():
        return []
    with path.open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def search_url(phrase: str, country: str) -> str:
    return SEARCH + "?" + urllib.parse.urlencode(
        {"term": phrase, "country": country, "media": "software", "entity": "software", "limit": LIMIT})


def live_names(slugs: list[str], country: str, fetch: Fetch) -> dict[str, str]:
    """The name each game has in the store now; a game that is not on sale there is left out."""
    by_id = {number: slug for slug, number in apple_ids(slugs).items()}
    numbers, names = list(by_id), {}
    for start in range(0, len(numbers), 50):
        status, _, body = fetch(LOOKUP.format(country=country, ids=",".join(numbers[start:start + 50])))
        if status != 200:
            raise ValueError(f"lookup: HTTP {status}")
        names.update({by_id[str(app["trackId"])]: app["trackName"] for app in json.loads(body)["results"]})
    return names


def words(text: str) -> set[str]:
    return set(re.findall(r"\w+", text.lower()))


def measure(slug: str, body: bytes) -> tuple[str, str, str]:
    """Position, number of results and median ratings of the first ten. An answer without results is
    an error: every phrase here names a well-known game, so nothing found means a refused request."""
    results = json.loads(body)["results"]
    if not results:
        raise ValueError("no results at all")
    ids = [app.get("bundleId", "").lower() for app in results]
    position = str(ids.index(package(slug)) + 1) if package(slug) in ids else ""
    ratings = statistics.median(int(app.get("userRatingCount") or 0) for app in results[:10])
    return position, str(len(results)), str(int(ratings))


def read(phrases: list[Row], names: dict[str, str], country: str, today: dt.date, fetch: Fetch,
         sleep: Callable[[float], None] = time.sleep) -> tuple[list[Row], list[str]]:
    rows: list[Row] = []
    problems: list[str] = []
    for entry in phrases:
        if entry["slug"] not in names:
            problems.append(f"{entry['slug']}: not on sale in {country}")
            continue
        try:
            for wait in (20, 60, None):  # Apple answers 403 or 429 when it has had enough
                started = time.monotonic()
                status, _, body = fetch(search_url(entry["phrase"], country))
                sleep(max(0.0, PAUSE - (time.monotonic() - started)))
                if status not in (403, 429) or wait is None:
                    break
                sleep(wait)
            if status != 200:
                raise ValueError(f"HTTP {status}")
            position, results, ratings = measure(entry["slug"], body)
        except (OSError, KeyError, ValueError) as error:
            problems.append(f"{entry['phrase']}: {error}")
            continue
        rows.append({"date": today.isoformat(), "country": country, **entry, "live_name": names[entry["slug"]],
                     "position": position, "results": results, "top10_ratings": ratings})
    return rows, problems


def merged(old: list[Row], new: list[Row]) -> str:
    """The file with the new rows in place of an earlier reading of the same day and country."""
    done = {(row["date"], row["country"]) for row in new}
    rows = [row for row in old if (row["date"], row["country"]) not in done] + new
    out = io.StringIO()
    writer = csv.DictWriter(out, FIELDS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(sorted(rows, key=lambda row: (row["date"], row["country"], row["slug"], row["phrase"])))
    return out.getvalue()


def moved(now: Row, before: Row | None) -> str:
    if before is None or before["position"] == now["position"]:
        return ""
    return f"was {before['position'] or 'not found'}"


def report(rows: list[Row], country: str) -> str:
    rows = [row for row in rows if row["country"] == country]
    if not rows:
        return f"No reading for {country} yet. Run: app_store_positions.py read --country {country}"
    days = sorted({row["date"] for row in rows}, reverse=True)
    now = [row for row in rows if row["date"] == days[0]]
    before = {(row["slug"], row["phrase"]): row for row in rows if len(days) > 1 and row["date"] == days[1]}
    found = sorted((row for row in now if row["position"]), key=lambda row: (int(row["position"]), row["phrase"]))
    lost = sorted((row for row in now if not row["position"]), key=lambda row: row["phrase"])
    games = {row["slug"] for row in now}
    counts = Counter(name for row in found for name, low, high in BANDS if low <= int(row["position"]) <= high)
    named = [row for row in now if words(row["phrase"]) <= words(row["live_name"])]
    lines = [f"App Store search ({country}) on {days[0]}: {len(now)} phrases of {len(games)} games. "
             + ", ".join(f"{name}: {counts[name]}" for name, _, _ in BANDS) + f", not found: {len(lost)}",
             f"Games found for no phrase: {len(games - {row['slug'] for row in found})}",
             f"Found when the store name has every word of the phrase: {sum(bool(row['position']) for row in named)} "
             f"of {len(named)}; otherwise: {len(found) - sum(bool(row['position']) for row in named)} "
             f"of {len(now) - len(named)}",
             f"Change since {days[1]}" if before else "No earlier reading: no change to show yet",
             f"{'place':>6} {'top 10 ratings':>15}  phrase (name in the store)"]
    for row in found + lost:
        change = moved(row, before.get((row["slug"], row["phrase"])))
        lines.append(f"{row['position'] or '-':>6} {row['top10_ratings']:>15}  {row['phrase']} ({row['live_name']})"
                     + (f"  {change}" if change else ""))
    return "\n".join(lines)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="App Store search positions from Apple's public search")
    parser.add_argument("command", choices=["read", "report"])
    parser.add_argument("--country", default="us")
    args = parser.parse_args(argv)
    country = args.country.lower()
    if args.command == "read":
        def fetch(url: str) -> tuple[int, dict[str, str], bytes]:
            return get(url, agent=USER_AGENT)

        phrases = load(PHRASES)
        names = live_names(sorted({entry["slug"] for entry in phrases}), country, fetch)
        rows, problems = read(phrases, names, country, dt.datetime.now(dt.timezone.utc).date(), fetch)
        if problems or not rows:
            # A partial reading would look like games that lost their place.
            print("Nothing written. " + ("; ".join(problems) or "No phrases."))
            return 1
        OUT.write_text(merged(load(OUT), rows), encoding="utf-8", newline="\n")
    print(report(load(OUT), country))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
