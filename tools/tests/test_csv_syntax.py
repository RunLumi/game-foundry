"""Verify tracked UTF-8 CSV files parse with consistent column counts."""
from __future__ import annotations

import csv
import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
EXTERNAL_UTF16_EXPORTS = {
    "docs/keywords/math-games.csv",
    "docs/keywords/tangram.csv",
}


class CsvSyntaxTests(unittest.TestCase):
    def test_all_tracked_utf8_csv_files_have_consistent_columns(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.csv"],
            text=True,
        )
        files = [
            line
            for line in out.splitlines()
            if line.strip() and line not in EXTERNAL_UTF16_EXPORTS
        ]
        self.assertGreaterEqual(len(files), 74)
        issues: list[str] = []
        for rel in files:
            path = ROOT / rel
            if not path.is_file():
                continue
            try:
                with path.open(encoding="utf-8-sig", newline="") as handle:
                    rows = list(csv.reader(handle))
            except (UnicodeDecodeError, csv.Error) as exc:
                issues.append(f"{rel}: {exc}")
                continue
            if not rows:
                continue
            expected = len(rows[0])
            for idx, row in enumerate(rows[1:], start=2):
                if row and len(row) != expected:
                    issues.append(f"{rel}:{idx}: {len(row)} columns != header {expected}")
                    break
        self.assertEqual(issues, [], f"Malformed CSV files: {issues[:10]}")


if __name__ == "__main__":
    unittest.main()
