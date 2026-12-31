"""Paints the pictures of pictures.json with Codex's built-in image generation. Existing files are kept.
Usage: python3 gen.py [id ...]"""
import json, subprocess, sys, pathlib, concurrent.futures as cf
here = pathlib.Path(__file__).resolve().parent
data = json.loads((here / "pictures.json").read_text())
want = sys.argv[1:]
def paint(p):
    f = pathlib.Path("/Volumes/SSD/game-foundry-store/lemon-court/art") / (p["id"] + ".png")
    if f.exists(): return "exists " + p["id"]
    msg = ("Use your built-in image_gen tool (imagegen skill, built-in mode, not the CLI) to create ONE picture, "
           f"{p['size']}, then copy the final PNG to {f} and reply with only that path. Do not modify any other file.\n\n{p['brief']}\nRules: {data['rules']}")
    r = subprocess.run(["zsh", "-ic", 'codex exec --skip-git-repo-check -s workspace-write -C "$1" "$2" </dev/null', "x", str(f.parent), msg], capture_output=True, text=True, timeout=1500)
    return ("ok " if f.exists() else "FAILED ") + p["id"] + ("" if f.exists() else " " + (r.stdout + r.stderr)[-300:])
with cf.ThreadPoolExecutor(3) as ex:
    for f in cf.as_completed([ex.submit(paint, p) for p in data["images"] if not want or p["id"] in want]):
        try: print(f.result(), flush=True)
        except Exception as e: print("FAILED", repr(e)[:200], flush=True)
