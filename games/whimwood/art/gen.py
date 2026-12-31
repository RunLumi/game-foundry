"""Paints the pictures of pictures.json with Codex's built-in image generation, a few at a time.
Usage: python3 gen.py OUTDIR [id ...]   Existing files are kept. Sends no personal data."""
import json, subprocess, sys, pathlib, concurrent.futures as cf
here = pathlib.Path(__file__).parent
out = pathlib.Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
data = json.loads((here / "pictures.json").read_text())
want = sys.argv[2:]
def paint(p):
    f = out / (p["id"] + ".png")
    if f.exists(): return "exists " + p["id"]
    msg = ("Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE portrait 1024x1536 picture, "
           f"then copy the final PNG to {f} and reply with only that path. Do not modify any other file.\n\nSubject: {p['brief']}\nStyle and rules: {data['style']}")
    cmd = 'codex exec --skip-git-repo-check -s workspace-write -C "$1" "$2" </dev/null'
    r = subprocess.run(["zsh", "-ic", cmd, "x", str(out), msg], capture_output=True, text=True, timeout=1500)
    return ("ok " if f.exists() else "FAILED ") + p["id"] + ("" if f.exists() else " " + (r.stdout + r.stderr)[-300:])
with cf.ThreadPoolExecutor(5) as ex:
    for f in cf.as_completed([ex.submit(paint, p) for p in data["pictures"] if not want or p["id"] in want]):
        try: print(f.result(), flush=True)
        except Exception as e: print("FAILED", repr(e)[:200], flush=True)
