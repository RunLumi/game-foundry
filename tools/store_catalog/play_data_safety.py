"""Write the Google Play Data safety form of catalog games through the Play API.

The answers are the ones in docs/TELEMETRY.md: a build with factory telemetry collects approximate
location (country from the request), app interactions and a random install ID; optional, for analytics,
encrypted, not shared, deleted within 90 days; no accounts. Use it only for a build that has exactly that.
Google's API replaces the whole form and cannot read it back, so check Play Console or the public page.

Usage: python3 tools/store_catalog/play_data_safety.py <slug ...>          # prints the answers
       python3 tools/store_catalog/play_data_safety.py --send <slug ...>   # writes them to Google Play
"""
from __future__ import annotations

import argparse
import csv
import io
import sys
from pathlib import Path

from catalog import select

QUESTIONS = Path(__file__).with_name("data_safety_questions.csv")
HEADER = ["Question ID (machine readable)", "Response ID (machine readable)", "Response value",
          "Answer requirement", "Human-friendly question label"]
GENERAL = {
    ("PSL_DATA_COLLECTION_COLLECTS_PERSONAL_DATA", ""): "true",
    ("PSL_DATA_COLLECTION_ENCRYPTED_IN_TRANSIT", ""): "true",
    ("PSL_SUPPORTED_ACCOUNT_CREATION_METHODS", "PSL_ACM_NONE"): "true",
    ("PSL_HAS_OUTSIDE_APP_ACCOUNTS", ""): "false",
    ("PSL_SUPPORT_DATA_DELETION_BY_USER", "DATA_DELETION_NO_AUTO_DELETED"): "true",
}
TYPES = {
    "PSL_APPROX_LOCATION": "PSL_DATA_TYPES_LOCATION",
    "PSL_USER_INTERACTION": "PSL_DATA_TYPES_APP_ACTIVITY",
    "PSL_DEVICE_ID": "PSL_DATA_TYPES_IDENTIFIERS",
}
USAGE = {
    ("PSL_DATA_USAGE_COLLECTION_AND_SHARING", "PSL_DATA_USAGE_ONLY_COLLECTED"): "true",
    ("PSL_DATA_USAGE_EPHEMERAL", ""): "false",
    ("DATA_USAGE_USER_CONTROL", "PSL_DATA_USAGE_USER_CONTROL_OPTIONAL"): "true",
    ("DATA_USAGE_COLLECTION_PURPOSE", "PSL_ANALYTICS"): "true",
}


def wanted() -> dict[tuple[str, str], str]:
    types = {(question, kind): "true" for kind, question in TYPES.items()}
    usage = {(f"PSL_DATA_USAGE_RESPONSES:{kind}:{question}", response): value
             for kind in TYPES for (question, response), value in USAGE.items()}
    return {**GENERAL, **types, **usage}


def build_csv() -> str:
    answers = wanted()
    with QUESTIONS.open(encoding="utf-8", newline="") as f:
        questions = list(csv.DictReader(f))
    unknown = set(answers) - {(q["question_id"], q["response_id"]) for q in questions}
    if unknown:
        raise ValueError(f"not in {QUESTIONS.name}: {sorted(unknown)}")
    out = io.StringIO()
    writer = csv.writer(out, lineterminator="\n")
    writer.writerow(HEADER)
    for q in questions:
        key = (q["question_id"], q["response_id"])
        writer.writerow([*key, answers.get(key, ""), q["requirement"], ""])
    return out.getvalue()


def send(package: str, labels: str) -> None:
    import play_client as pc
    pc.call("POST", f"{pc.BASE}/{package}/dataSafety", {"safetyLabels": labels})


def main(argv: list[str]) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("slugs", nargs="+")
    parser.add_argument("--send", action="store_true", help="write the form to Google Play")
    args = parser.parse_args(argv)
    if "evergrove" in args.slugs:
        raise SystemExit("Mosselora is not a catalog game: its form needs the owner's approval")
    labels = build_csv()
    for game in select(args.slugs):
        if args.send:
            send(game.app_id, labels)
            print(f"{game.slug}: Data safety accepted by the API for {game.app_id}")
        else:
            print(f"{game.slug}: not sent; {len(wanted())} answers ready for {game.app_id}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
