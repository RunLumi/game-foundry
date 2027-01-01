"""The games site deploys whatever changed since the last real deploy, and never goes backwards."""
import contextlib
import io
import os
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools" / "store_catalog"))

import site_deploy_gate as gate  # noqa: E402
from site_deploy_gate import Deploy  # noqa: E402

A, B = "a" * 40, "b" * 40
PAGE = "sites/puzzles/public/index.html"


def run(run_id: int, sha: str, conclusion: str = "success", attempt: int = 1, head: str = B) -> dict:
    return {"id": run_id, "display_title": f"Deploy Games site {sha}", "conclusion": conclusion,
            "run_attempt": attempt, "head_sha": head}


def jobs(conclusion: str | None, started: str | None = "2027-01-01T06:54:02Z") -> list[dict]:
    return [{"name": "detect-site-change", "steps": []},
            {"name": "deploy", "steps": [{"name": gate.DEPLOY_STEP, "conclusion": conclusion, "started_at": started}]}]


class LastDeploy(unittest.TestCase):
    def last(self, runs: list[dict], by_id: dict[int, list[dict]]) -> Deploy | None:
        return gate.last_deploy(runs, by_id.__getitem__)

    def test_commit_comes_from_the_title_not_head_sha(self) -> None:
        # Run 53102982882 deployed 5cbd07d3e while its head_sha said d2a41e57a.
        self.assertEqual(A, self.last([run(1, A, head=B)], {1: jobs("success")}).sha)

    def test_runs_that_did_not_deploy_are_passed_over(self) -> None:
        runs = [run(4, B, conclusion=None), run(3, B), run(2, B, "skipped"), run(1, A)]
        skipped_job = [{"name": "deploy", "steps": []}]
        found = self.last(runs, {4: jobs(None), 3: skipped_job, 1: jobs("success")})  # run 2 is never read
        self.assertEqual(Deploy(A, "2027-01-01T06:54:02Z", True), found)

    def test_failure_before_the_deploy_step_is_not_a_deploy(self) -> None:
        self.assertIsNone(self.last([run(1, A, "failure")], {1: jobs("skipped")}))

    def test_step_cancelled_before_it_started_is_not_a_deploy(self) -> None:
        self.assertIsNone(self.last([run(1, A, "cancelled")], {1: jobs("cancelled", None)}))

    def test_failed_and_cancelled_deploys_are_marked_unfinished(self) -> None:
        for conclusion in ("failure", "cancelled"):
            with self.subTest(conclusion):
                self.assertFalse(self.last([run(1, A, conclusion)], {1: jobs(conclusion)}).succeeded)

    def test_a_rerun_of_an_old_run_counts_by_its_deploy_time(self) -> None:
        early, mid, late = (f"2027-01-01T0{h}:00:00Z" for h in (1, 2, 3))
        runs = [run(2, B), run(1, A, "skipped", attempt=2)]
        self.assertEqual(B, self.last(runs, {2: jobs("success", mid), 1: jobs("success", early)}).sha)
        self.assertEqual(A, self.last(runs, {2: jobs("success", mid), 1: jobs("success", early) + jobs("success", late)}).sha)

    def test_runs_from_before_the_titles_are_unknown(self) -> None:
        self.assertIsNone(self.last([{**run(1, A), "display_title": "Deploy Games site"}], {}))


class Decide(unittest.TestCase):
    def setUp(self) -> None:
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name)
        self.git("init", "-q", "-b", "main")
        self.base = self.commit(PAGE, "one")

    def git(self, *args: str) -> str:
        identity = ["-c", "user.name=t", "-c", "user.email=t@example.com", "-c", "commit.gpgsign=false"]
        return subprocess.run(["git", *identity, *args], cwd=self.repo, check=True, capture_output=True, text=True, encoding="utf-8").stdout.strip()

    def commit(self, path: str, text: str) -> str:
        file = self.repo / path
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_text(text, encoding="utf-8")
        self.git("add", "-A")
        self.git("commit", "-qm", path)
        return self.git("rev-parse", "HEAD")

    def decide(self, verified: str, deployed: str | None, succeeded: bool = True) -> bool:
        last = deployed and Deploy(deployed, "2027-01-01T06:54:02Z", succeeded)
        return gate.decide(verified, last or None, self.repo)[0]

    def test_site_change_whose_own_checks_were_cancelled_is_deployed_with_the_next_commit(self) -> None:
        self.commit(PAGE, "two")  # PR 794: its Verify run was cancelled
        after = self.commit("games/x/README.md", "no site file")  # PR 795
        self.assertTrue(self.decide(after, self.base))

    def test_nothing_to_deploy(self) -> None:
        after = self.commit("tools/store_catalog/site_i18n.py", "generator only, public/ unchanged")
        self.assertFalse(self.decide(after, self.base))
        self.assertFalse(self.decide(self.base, self.base))

    def test_older_commit_never_replaces_a_newer_one(self) -> None:
        newer = self.commit(PAGE, "two")
        self.assertFalse(self.decide(self.base, newer))
        self.assertFalse(self.decide(self.base, newer, succeeded=False))  # it may be live all the same

    def test_unfinished_deploy_is_repeated(self) -> None:
        self.assertTrue(self.decide(self.base, self.base, succeeded=False))
        self.assertTrue(self.decide(self.commit("README.md", "x"), self.base, succeeded=False))

    def test_unknown_baseline_deploys(self) -> None:
        self.assertTrue(self.decide(self.base, None))
        self.assertTrue(self.decide(self.base, A))  # not in the history

    def test_commit_outside_main_is_refused(self) -> None:
        self.git("checkout", "-qb", "fork")
        outside = self.commit(PAGE, "fork")
        self.git("checkout", "-q", "main")
        self.assertFalse(self.decide(outside, None))

    def test_page_moved_out_of_the_site_counts(self) -> None:
        (self.repo / "old").mkdir()
        self.git("mv", PAGE, "old/index.html")
        self.git("commit", "-qm", "move")
        self.assertTrue(self.decide(self.git("rev-parse", "HEAD"), self.base))


class Workflow(unittest.TestCase):
    def test_names_the_gate_reads_match_the_workflow(self) -> None:
        text = (ROOT / ".github" / "workflows" / gate.WORKFLOW).read_text(encoding="utf-8")
        self.assertIn("\nrun-name: Deploy Games site ${{ github.event.workflow_run.head_sha }}\n", text)
        self.assertRegex(f"Deploy Games site {A}", gate.RUN_TITLE)
        self.assertEqual(1, text.count(f"- name: {gate.DEPLOY_STEP}\n"))

    def test_every_step_after_the_gate_asks_it_in_the_same_job(self) -> None:
        # In another job, "Re-run failed jobs" would reuse an old answer.
        text = (ROOT / ".github" / "workflows" / gate.WORKFLOW).read_text(encoding="utf-8")
        self.assertEqual(["deploy"], re.findall(r"^  ([\w-]+):$", text.split("\njobs:\n")[1], re.M))
        after = text.split("site_deploy_gate.py \"$VERIFIED_SHA\"\n")[1]
        steps = re.split(r"^      - ", after, flags=re.M)[1:]
        self.assertGreater(len(steps), 1)
        for step in steps:
            self.assertIn("if: steps.gate.outputs.deploy == 'true'\n", step)

    def test_answer_reaches_the_workflow(self) -> None:
        for answer in (True, False):
            with self.subTest(answer), tempfile.TemporaryDirectory() as tmp:
                out = Path(tmp) / "out"
                with (mock.patch.dict(os.environ, {"GITHUB_OUTPUT": str(out)}), mock.patch.object(gate, "github", return_value={"workflow_runs": []}),
                      mock.patch.object(gate, "decide", return_value=(answer, "why")), contextlib.redirect_stdout(io.StringIO())):
                    self.assertEqual(0, gate.main([A]))
                self.assertEqual(f"deploy={str(answer).lower()}\n", out.read_text(encoding="utf-8"))

    def test_unreadable_history_fails_instead_of_deploying(self) -> None:
        failed = subprocess.CompletedProcess([], 1, "", "HTTP 502")
        with mock.patch.dict(os.environ, {"GITHUB_REPOSITORY": "o/r"}), mock.patch.object(subprocess, "run", return_value=failed):
            with self.assertRaises(RuntimeError):
                gate.main([A])

    def test_watched_paths_exist(self) -> None:
        for path in gate.SITE_PATHS:
            self.assertTrue((ROOT / path).exists(), path)


if __name__ == "__main__":
    unittest.main()
