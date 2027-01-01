"""Draws the store concepts of concepts.json with Codex's built-in image generation. Existing files are kept.
Usage: python3 gen.py [id ...]"""
import concurrent.futures as cf
import json
import pathlib
import subprocess
import sys

here = pathlib.Path(__file__).resolve().parent
data = json.loads((here / "concepts.json").read_text())
want = sys.argv[1:]


def paint(p: dict) -> str:
    out = here / (p["id"] + ".png")
    if out.exists():
        return "exists " + p["id"]
    refs = ",".join(str((here / r).resolve()) for r in data["references"] + ([p["from"]] if "from" in p else []))
    msg = ("Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE picture, "
           f"{p['size']}, with the attached pictures as style reference only, then copy the final PNG to {out} and reply with only that path. "
           f"Do not modify any other file.\n\n{p['brief']}\nRules: {data['rules']}")
    r = subprocess.run(["zsh", "-ic", 'codex exec --skip-git-repo-check -s workspace-write -C "$1" -i "$2" -- "$3" </dev/null', "x", str(here), refs, msg],
                       capture_output=True, text=True, timeout=1500)
    return ("ok " if out.exists() else "FAILED ") + p["id"] + ("" if out.exists() else " " + (r.stdout + r.stderr)[-300:])


with cf.ThreadPoolExecutor(3) as ex:
    for f in cf.as_completed([ex.submit(paint, p) for p in data["images"] + data.get("refined", []) if not want or p["id"] in want]):
        try:
            print(f.result(), flush=True)
        except Exception as e:
            print("FAILED", repr(e)[:200], flush=True)
