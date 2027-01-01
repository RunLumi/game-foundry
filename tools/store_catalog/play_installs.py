"""Record how often each game was installed from Google Play, and show what changed.

Play Console is the better source, but it needs the owner's sign-in. The public details page needs
none: besides the rounded label people see ("10+"), its page data carries the count behind it
([label, rounded, count, label]). Google does not document that count, so treat it as a close
reading, not as a report: it counts installs since release in all countries, may lag by days, and
can include our own and Google's test devices. It is not active users (MAU), and not organic
installs. It must never go into the first_time_downloads column of store/metrics-daily.csv.

  play_installs.py read                 read every game and add today's rows to store/play-installs.csv
  play_installs.py report [--days 30]   installs since an earlier reading, and which games pass the line

A game passes the line with 30 installs within 30 days. Then it earns more work than the others.
Apple shows no such number in public.

Run from the repo root as python3 tools/store_catalog/play_installs.py ...
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import io
import re
import statistics
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Callable

from site_content import site_slugs
from site_http import get
from site_store_live import PLAY, USER_AGENT, package

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "store" / "play-installs.csv"
FIELDS = ["date", "slug", "installs", "shown", "released"]
LINE = 30  # installs ...
WINDOW = 30  # ... within this many days
COUNT = re.compile(r'\["([\d,]+)\+",(\d+),(\d+),"[^"]*"\]')
DATED = re.compile(r'\["[A-Z][a-z]{2} \d{1,2}, \d{4}",\[(\d{9,11}),\d+\]\]')

Row = dict[str, str]
Fetch = Callable[[str], tuple[int, dict[str, str], bytes]]


def parse(page: str) -> tuple[int, str, str]:
    """Installs, the label people see, and the release date. Raises when the page does not say
    exactly one count: a changed page must never be recorded as 0 installs."""
    found = {match.groups() for match in COUNT.finditer(page)}
    if len(found) != 1:
        raise ValueError(f"expected one install count, found {len(found)}")
    label, rounded, count = found.pop()
    if int(label.replace(",", "")) != int(rounded) or int(count) < int(rounded):
        raise ValueError(f"install count does not fit its label: {label}+, {rounded}, {count}")
    # The page dates the release and the last update; the earlier one is the release.
    dates = [int(seconds) for seconds in DATED.findall(page)]
    if not dates:
        raise ValueError("no release date")
    released = dt.datetime.fromtimestamp(min(dates), dt.timezone.utc).date().isoformat()
    return int(count), f"{label}+", released


def read(slugs: list[str], today: dt.date, fetch: Fetch) -> tuple[list[Row], list[str]]:
    """One row per listed game, and a problem for each page that could not be read. A 404 is a
    game without a public listing, which is no problem."""
    def one(slug: str) -> tuple[Row | None, str | None]:
        try:
            status, _, body = fetch(PLAY.format(package=package(slug)))
            if status == 404:
                return None, None
            if status != 200:
                return None, f"{slug}: HTTP {status}"
            count, shown, released = parse(body.decode("utf-8"))
        except (OSError, ValueError) as error:
            return None, f"{slug}: {error}"
        return {"date": today.isoformat(), "slug": slug, "installs": str(count), "shown": shown,
                "released": released}, None

    with ThreadPoolExecutor(6) as pool:
        results = list(pool.map(one, slugs))
    return [row for row, _ in results if row], [problem for _, problem in results if problem]


def load(path: Path) -> list[Row]:
    if not path.is_file():
        return []
    with path.open(encoding="utf-8", newline="") as handle:
        return list(csv.DictReader(handle))


def merged(old: list[Row], new: list[Row]) -> str:
    """The file with today's rows in place of an earlier reading of the same day."""
    days = {row["date"] for row in new}
    rows = [row for row in old if row["date"] not in days] + new
    out = io.StringIO()
    writer = csv.DictWriter(out, FIELDS, lineterminator="\n")
    writer.writeheader()
    writer.writerows(sorted(rows, key=lambda row: (row["date"], row["slug"])))
    return out.getvalue()


def passes(now: Row, earlier: list[Row]) -> bool:
    """30 installs within 30 days: since the release, or between two readings."""
    day = dt.date.fromisoformat(now["date"])
    start = (day - dt.timedelta(days=WINDOW)).isoformat()
    count = int(now["installs"])
    if now["released"] >= start:
        return count >= LINE
    return any(count - int(row["installs"]) >= LINE for row in earlier if start <= row["date"] < now["date"])


def report(rows: list[Row], days: int) -> str:
    if not rows:
        return "No reading yet. Run: play_installs.py read"
    latest = max(row["date"] for row in rows)
    now = sorted((row for row in rows if row["date"] == latest), key=lambda row: (-int(row["installs"]), row["slug"]))
    start = (dt.date.fromisoformat(latest) - dt.timedelta(days=days)).isoformat()
    bases = sorted({row["date"] for row in rows if start <= row["date"] < latest})
    base = {row["slug"]: int(row["installs"]) for row in rows if bases and row["date"] == bases[0]}
    counts = [int(row["installs"]) for row in now]
    lines = [f"Google Play installs on {latest}, since release: {sum(counts)} in {len(now)} games, "
             f"median {statistics.median(counts):g}, none in {counts.count(0)}",
             f"Change since {bases[0]}" if bases else f"No earlier reading within {days} days: no change to show yet"]
    for row in now:
        gained = f"{int(row['installs']) - base[row['slug']]:+d}" if row["slug"] in base else "new" if bases else ""
        earlier = [old for old in rows if old["slug"] == row["slug"]]
        mark = f"  PASSES {LINE} in {WINDOW} days" if passes(row, earlier) else ""
        if int(row["installs"]) or mark or gained not in ("", "+0"):
            lines.append(f"{int(row['installs']):>7} {gained:>6}  {row['slug']} (out {row['released']}){mark}")
    if not any("PASSES" in line for line in lines):
        lines.append(f"No game has shown {LINE} installs within {WINDOW} days.")
    return "\n".join(lines)


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description="Google Play installs from the public store pages")
    commands = parser.add_subparsers(dest="command", required=True)
    commands.add_parser("read")
    commands.add_parser("report").add_argument("--days", type=int, default=WINDOW)
    args = parser.parse_args(argv)
    if args.command == "report":
        print(report(load(OUT), args.days))
        return 0
    rows, problems = read(site_slugs(), dt.datetime.now(dt.timezone.utc).date(),
                          lambda url: get(url, agent=USER_AGENT))
    if problems or not rows:
        # A partial reading would look like games that lost their installs.
        print("Nothing written. " + ("; ".join(problems) or "No game has a public listing."))
        return 1
    OUT.write_text(merged(load(OUT), rows), encoding="utf-8", newline="\n")
    print(report(load(OUT), WINDOW))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
