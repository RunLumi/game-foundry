"""Verify tracked shell scripts use UTF-8 without BOM, LF endings, and a shebang."""
from __future__ import annotations

import subprocess
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class ShellScriptHygieneTests(unittest.TestCase):
    def test_all_tracked_shell_scripts_are_utf8_lf_with_shebang(self) -> None:
        out = subprocess.check_output(
            ["git", "-C", str(ROOT), "ls-files", "*.sh"],
            text=True, encoding="utf-8",
        )
        files = [line for line in out.splitlines() if line.strip()]
        self.assertGreaterEqual(len(files), 43)
        issues: list[str] = []
        for rel in files:
            # Inspect the git index blob so Windows core.autocrlf checkouts do not false-positive.
            raw = subprocess.check_output(["git", "-C", str(ROOT), "show", f":{rel}"])
            if b"\r" in raw:
                issues.append(f"{rel}: contains CR/CRLF in git index")
            if raw.startswith(b"\xef\xbb\xbf"):
                issues.append(f"{rel}: has UTF-8 BOM")
            try:
                text = raw.decode("utf-8")
            except UnicodeDecodeError as exc:
                issues.append(f"{rel}: invalid UTF-8 ({exc})")
                continue
            first_line = text.splitlines()[0] if text else ""
            if not first_line.startswith("#!"):
                issues.append(f"{rel}: missing shebang (first line {first_line!r})")
        self.assertEqual(issues, [], f"Shell script hygiene issues: {issues[:10]}")


if __name__ == "__main__":
    unittest.main()
