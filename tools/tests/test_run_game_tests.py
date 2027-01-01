"""tools/run_game_tests.sh must give Godot a clean HOME path and split a slow game without losing a test."""
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "run_game_tests.sh"
GAMES = SCRIPT.parents[1] / "games"
# A test that opens the scene or the save folder must stay in the ordered run with one HOME.
SHARED_STATE = re.compile(r"\.tscn|user://|change_scene|clear_saved")


class RunGameTests(unittest.TestCase):
    def test_home_has_no_double_slash_when_tmpdir_ends_with_one(self) -> None:
        """macOS sets TMPDIR with a trailing slash; Godot then opened res:// as user://."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            (root / "game" / "tests").mkdir(parents=True)
            (root / "game" / "tests" / "test_one.gd").write_text("", encoding="utf-8")
            seen = root / "home.txt"
            godot = root / "godot"
            godot.write_text(f'#!/bin/sh\nprintf "%s\\n" "$HOME" >> "{seen}"\n', encoding="utf-8")
            godot.chmod(0o755)
            env = {**os.environ, "GODOT": str(godot), "TMPDIR": f"{root}/"}
            run = subprocess.run(["bash", str(SCRIPT), str(root / "game")], env=env, capture_output=True, text=True, encoding="utf-8")
            self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
            homes = seen.read_text(encoding="utf-8").split("\n")[:-1]
            self.assertEqual(len(homes), 2)
            expected_root = str(root)
            if os.name == "nt":
                expected_root = subprocess.check_output(
                    ["bash", "-c", 'cd "$1" && pwd', "_", expected_root], text=True, encoding="utf-8"
                ).strip()
            for home in homes:
                self.assertTrue(home.startswith(f"{expected_root}/gametests."), home)
                self.assertNotIn("//", home)

    def run_part(self, *part: str, tests: str = "abcd", independent: str = "") -> tuple:
        """Runs the script with a fake Godot. Returns the finished process and [(test, HOME)] in order."""
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder).resolve()
            tests_dir = root / "game" / "tests"
            tests_dir.mkdir(parents=True)
            for name in tests:
                (tests_dir / f"test_{name}.gd").write_text("", encoding="utf-8")
            if independent:
                (tests_dir / "independent.txt").write_text(independent, encoding="utf-8")
            seen = root / "seen.txt"
            seen.write_text("", encoding="utf-8")
            godot = root / "godot"
            godot.write_text(
                "#!/bin/sh\n[ -d \"$HOME\" ] || exit 1\n"
                f'for a; do case "$a" in res://*) printf "%s %s\\n" "${{a##*/}}" "$HOME" >> "{seen}";; esac; done\n',
                encoding="utf-8",
            )
            godot.chmod(0o755)
            env = {**os.environ, "GODOT": str(godot), "TMPDIR": str(root)}
            run = subprocess.run(
                ["bash", str(SCRIPT), str(root / "game"), *part], env=env, capture_output=True, text=True, encoding="utf-8"
            )
            return run, [tuple(line.split(" ", 1)) for line in seen.read_text(encoding="utf-8").splitlines()]

    def test_without_a_part_every_test_runs_in_order_in_one_home(self) -> None:
        run, seen = self.run_part(independent="test_b.gd\n")
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        self.assertEqual([name for name, _ in seen], [f"test_{n}.gd" for n in "abcd"])
        self.assertEqual(len({home for _, home in seen}), 1)

    def test_shared_part_keeps_order_and_one_home_for_everything_not_listed(self) -> None:
        run, seen = self.run_part("shared", independent="# pure rules\n\ntest_b.gd\n")
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        self.assertEqual([name for name, _ in seen], ["test_a.gd", "test_c.gd", "test_d.gd"])
        self.assertEqual(len({home for _, home in seen}), 1)

    def test_independent_part_gives_each_listed_test_its_own_home(self) -> None:
        run, seen = self.run_part("independent", independent="test_d.gd\ntest_b.gd")
        self.assertEqual(run.returncode, 0, run.stdout + run.stderr)
        self.assertEqual([name for name, _ in seen], ["test_b.gd", "test_d.gd"])
        self.assertEqual(len({home for _, home in seen}), 2)

    def test_bad_lists_and_parts_fail_instead_of_skipping_tests(self) -> None:
        cases = {
            "a listed test that does not exist": (["shared"], "test_gone.gd\n"),
            "no list": (["independent"], ""),
            "a list with no test in it": (["independent"], "# nothing\n"),
            "an unknown part": (["shraed"], "test_b.gd\n"),
        }
        for label, (part, independent) in cases.items():
            with self.subTest(label):
                run, seen = self.run_part(*part, independent=independent)
                self.assertNotEqual(run.returncode, 0, run.stdout)
                self.assertEqual(seen, [])

    def test_listed_tests_never_open_the_scene_or_the_save_folder(self) -> None:
        for listing in sorted(GAMES.glob("*/tests/independent.txt")):
            for line in listing.read_text(encoding="utf-8").splitlines():
                name = line.strip()
                if not name or name.startswith("#"):
                    continue
                with self.subTest(game=listing.parts[-3], test=name):
                    for script in self.scripts_reached_by(listing.parents[1], f"tests/{name}"):
                        self.assertIsNone(SHARED_STATE.search(script.read_text(encoding="utf-8")), script)

    @staticmethod
    def scripts_reached_by(game: Path, start: str) -> list:
        """The script and everything it extends, preloads or loads by path, directly or not."""
        reached, waiting = [], [start]
        while waiting:
            script = game / waiting.pop()
            if script not in reached and script.exists():
                reached.append(script)
                waiting += re.findall(r"res://([\w/.-]+\.gd)", script.read_text(encoding="utf-8"))
        return reached


if __name__ == "__main__":
    unittest.main()
