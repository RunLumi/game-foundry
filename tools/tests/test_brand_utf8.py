"""tools/brand/*.py must pass encoding='utf-8' on text I/O so non-ASCII copy works on Windows."""
from __future__ import annotations

import ast
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
BRAND_DIR = ROOT / "tools" / "brand"
sys.path.insert(0, str(BRAND_DIR))

import publish_checklist  # noqa: E402


class BrandUtf8Tests(unittest.TestCase):
    def test_all_brand_scripts_specify_utf8_for_text_io(self) -> None:
        scripts = sorted(BRAND_DIR.glob("*.py"))
        self.assertGreaterEqual(len(scripts), 5)
        issues: list[str] = []
        for path in scripts:
            tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
            for node in ast.walk(tree):
                if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute):
                    if node.func.attr in ("read_text", "write_text"):
                        has_utf8 = any(
                            kw.arg == "encoding"
                            and isinstance(kw.value, ast.Constant)
                            and kw.value.value == "utf-8"
                            for kw in node.keywords
                        )
                        if not has_utf8:
                            issues.append(f"{path.name}:{node.lineno}: {node.func.attr}() missing encoding='utf-8'")
        self.assertEqual(issues, [], f"Missing explicit UTF-8 encoding: {issues}")

    def test_publish_checklist_handles_non_ascii_round_trip(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            fake_root = Path(tmp)
            game_dir = fake_root / "games" / "demo-game"
            store_dir = game_dir / "docs" / "store"
            store_dir.mkdir(parents=True)
            (game_dir / "project.godot").write_text('config/version="1.0.0"\n', encoding="utf-8")
            (store_dir / "en-US.json").write_text(
                json.dumps({"apple": {"name": "Café — Puzzle"}, "release_decisions": {}}, ensure_ascii=False),
                encoding="utf-8",
            )
            (store_dir / "gates.json").write_text(
                json.dumps({"owner_english_review": "José ✓"}, ensure_ascii=False),
                encoding="utf-8",
            )
            fake_proc = mock.Mock(returncode=1)
            with mock.patch.object(publish_checklist, "ROOT", fake_root), \
                    mock.patch.object(publish_checklist.subprocess, "run", return_value=fake_proc):
                code = publish_checklist.main(["demo-game"])
            self.assertEqual(code, 0)
            written = (store_dir / "CHECKLIST.md").read_text(encoding="utf-8")
            self.assertIn("Café — Puzzle", written)
            self.assertIn("José ✓", written)
            self.assertIn("≥ 60", written)
            self.assertIn("1024×500", written)


if __name__ == "__main__":
    unittest.main()
