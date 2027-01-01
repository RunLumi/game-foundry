"""Top-level tools/, analytics/, browser_trio/, levelgen/, and templates_2d/ scripts must use encoding='utf-8'."""
from __future__ import annotations

import ast
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CHECK_DIRS = (
    ROOT / "tools",
    ROOT / "tools" / "analytics",
    ROOT / "tools" / "browser_trio",
    ROOT / "tools" / "templates_2d",
)


class ToolsUtf8Tests(unittest.TestCase):
    def test_all_tool_scripts_specify_utf8_for_text_io(self) -> None:
        scripts = sorted(
            {
                *(p for folder in CHECK_DIRS for p in folder.glob("*.py")),
                *(ROOT / "tools" / "levelgen").rglob("*.py"),
            }
        )
        self.assertGreaterEqual(len(scripts), 65)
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
                            rel = path.relative_to(ROOT).as_posix()
                            issues.append(f"{rel}:{node.lineno}: {node.func.attr}() missing encoding='utf-8'")
        self.assertEqual(issues, [], f"Missing explicit UTF-8 encoding: {issues}")


if __name__ == "__main__":
    unittest.main()
