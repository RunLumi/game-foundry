"""Checks the boxes with known rolls (content/boards.json); the work is done by tools/boards/check_boards.py."""
import runpy
from pathlib import Path

runpy.run_path(str(Path(__file__).resolve().parents[1] / "tools/boards/check_boards.py"), run_name="__main__")
