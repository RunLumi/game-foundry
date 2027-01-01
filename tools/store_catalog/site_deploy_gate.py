"""Decide whether a verified commit on main must be deployed to runlumi.app/games.

Used by .github/workflows/games-site-deploy.yml. A commit is compared with the commit of the last
real deploy, not with its parent: the checks of a site change can be cancelled by the next push, and
the next push may not touch the site at all.

  deploy  site files differ from the last deployed commit; no deploy is on record; the last deploy
          failed part-way, so the live state is unknown
  skip    no site file differs; the commit is older than the last one deployed or attempted; the
          commit is not on main

If GitHub's run history cannot be read, the script fails: deploying blind could put an older site
over a newer one. Rerun the workflow, or let the next verified commit pick the change up.

The deployed commit is read from the run's title (the workflow's run-name). The head_sha GitHub stores
for a workflow_run run is the tip of main when the run started, often not the commit it deployed.

Usage: python3 tools/store_catalog/site_deploy_gate.py <verified sha>
       (needs GITHUB_REPOSITORY, GH_TOKEN with actions: read, and the full history of main at HEAD)
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from dataclasses import dataclass
from pathlib import Path
from typing import Callable

ROOT = Path(__file__).resolve().parents[2]
WORKFLOW = "games-site-deploy.yml"
RUN_TITLE = re.compile(r"^Deploy Games site ([0-9a-f]{40})$")  # keep in step with the workflow's run-name
DEPLOY_STEP = "Deploy, check live assets, and notify IndexNow"  # keep in step with the workflow's step name
RUNS = 100  # the newest runs to search; older deploys count as unknown, which means deploy
# wrangler uploads public/ as committed, plus src/ and wrangler.jsonc. CI never runs the generator, so
# its modules (site_i18n.py, site_locales.py, site_seo.py ...) reach the site only through public/.
SITE_PATHS = (
    "sites/puzzles/public",
    "sites/puzzles/src",
    "sites/puzzles/wrangler.jsonc",
    "tools/store_catalog/site_indexnow.py",
    ".github/workflows/games-site-deploy.yml",
)


@dataclass(frozen=True)
class Deploy:
    sha: str
    started: str  # ISO 8601 UTC, so text order is time order
    succeeded: bool


def deploys_in(run: dict, jobs: list[dict]) -> list[Deploy]:
    """The deploys a run really started, one per attempt whose deploy step ran."""
    title = RUN_TITLE.match(run["display_title"])
    if not title:
        return []
    return [Deploy(title[1], step["started_at"], step["conclusion"] == "success")
            for job in jobs for step in job.get("steps") or []
            if step["name"] == DEPLOY_STEP and step["conclusion"] not in (None, "skipped") and step["started_at"]]


def last_deploy(runs: list[dict], jobs_of: Callable[[int], list[dict]]) -> Deploy | None:
    """The latest deploy by start time; a rerun keeps its old place in the run list."""
    worth_reading = [r for r in runs if RUN_TITLE.match(r["display_title"])
                     and not (r["conclusion"] == "skipped" and r["run_attempt"] == 1)]
    with ThreadPoolExecutor(max_workers=8) as pool:
        found = pool.map(lambda r: deploys_in(r, jobs_of(r["id"])), worth_reading)
        return max((d for group in found for d in group), key=lambda d: d.started, default=None)


def git(*args: str, cwd: Path = ROOT, ok: tuple[int, ...] = (0,)) -> subprocess.CompletedProcess:
    done = subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, encoding="utf-8")
    if done.returncode not in ok:
        raise RuntimeError(f"git {' '.join(args)}: {done.stderr.strip()}")
    return done


def is_ancestor(older: str, newer: str, cwd: Path) -> bool:
    return git("merge-base", "--is-ancestor", older, newer, cwd=cwd, ok=(0, 1)).returncode == 0


def decide(verified: str, last: Deploy | None, cwd: Path = ROOT) -> tuple[bool, str]:
    """(deploy?, reason). HEAD in cwd must be the tip of main."""
    if not is_ancestor(verified, "HEAD", cwd):
        return False, f"{verified} is not on main"
    if last is None:
        return True, f"no deploy on record in the last {RUNS} runs"
    if git("cat-file", "-e", f"{last.sha}^{{commit}}", cwd=cwd, ok=(0, 1, 128)).returncode:
        return True, f"the last deployed commit {last.sha} is not in the history"
    if verified != last.sha and is_ancestor(verified, last.sha, cwd):
        return False, f"{verified} is older than {last.sha}, deployed at {last.started}"
    if not last.succeeded:
        return True, f"the deploy of {last.sha} at {last.started} did not finish"
    # --no-renames: a page moved out of the site must still count as a change
    changed = git("diff", "--name-only", "--no-renames", last.sha, verified, "--", *SITE_PATHS, cwd=cwd).stdout.split("\n")[:-1]
    if changed:
        return True, f"{len(changed)} site file(s) changed since {last.sha}, first {changed[0]}"
    return False, f"no site file changed since {last.sha}"


def github(path: str) -> dict:
    done = subprocess.run(["gh", "api", f"repos/{os.environ['GITHUB_REPOSITORY']}/actions/{path}"],
                          capture_output=True, text=True, encoding="utf-8")
    if done.returncode:
        raise RuntimeError(f"cannot read {path}: {done.stderr.strip()}")
    return json.loads(done.stdout)


def main(argv: list[str]) -> int:
    if len(argv) != 1 or not re.fullmatch(r"[0-9a-f]{40}", argv[0]):
        print(__doc__)
        return 2
    runs = github(f"workflows/{WORKFLOW}/runs?per_page={RUNS}")["workflow_runs"]
    last = last_deploy(runs, lambda run: github(f"runs/{run}/jobs?filter=all&per_page=100")["jobs"])
    deploy, reason = decide(argv[0], last)
    print(f"{'deploy' if deploy else 'skip'}: {reason}")
    if output := os.environ.get("GITHUB_OUTPUT"):
        with open(output, "a", encoding="utf-8") as out:
            out.write(f"deploy={'true' if deploy else 'false'}\n")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
