"""Paints out what does not suit a 4+ rating (two pipes, a corked bottle): Codex edits a crop, and only a
soft-edged patch of the result goes back into the painting. Usage: python3 retouch.py FOLDER [id ...]"""
import subprocess, sys, pathlib, concurrent.futures as cf
from PIL import Image, ImageDraw, ImageFilter
D = pathlib.Path(sys.argv[1]); W = D.parent / "retouch"; W.mkdir(exist_ok=True)
JOBS = {  # id: (crop box of 512 px, patch ellipse inside the crop, what to paint)
    "umbrellas": ((512, 560, 1024, 1072), (192, 116, 268, 196), "Remove the tobacco pipe from the bearded man's mouth. Paint wet cobbles and his beard where it was."),
    "river": ((512, 150, 1024, 662), (366, 284, 486, 452), "Remove the tobacco pipe and its smoke. The laughing man in the straw hat now holds a small white teacup in that hand. Paint calm green water where the smoke was."),
    "picnic": ((0, 200, 512, 712), (30, 150, 200, 345), "Replace the green corked bottle in the wicker basket by a round loaf of bread."),
}
def job(i):
    box, _, text = JOBS[i]
    src, out = W / f"{i}-crop.png", W / f"{i}-edit.png"
    if not out.exists():
        Image.open(D / f"{i}.png").convert("RGB").crop(box).resize((1024, 1024), Image.LANCZOS).save(src)
        msg = (f"Use your built-in image_gen tool (imagegen skill, built-in mode, edit mode, not the CLI) to edit the picture {src}. {text} "
               "Change nothing else: same framing, scale, position, colors, brushwork and every other object exactly where it is. Square 1024x1024. "
               f"Then copy the final PNG to {out} and reply with only that path. Do not modify any other file.")
        subprocess.run(["zsh", "-ic", 'codex exec --skip-git-repo-check -s workspace-write -C "$1" "$2" -i "$3" </dev/null', "x", str(W), msg, str(src)], capture_output=True, text=True, timeout=1200)
    return i, out.exists()
with cf.ThreadPoolExecutor(3) as ex:
    for r in ex.map(job, sys.argv[2:] or JOBS): print(*r, flush=True)

for i, (box, patch, _) in JOBS.items():
    keep, out = W / f"{i}-before.png", W / f"{i}-edit.png"
    if not out.exists() or (sys.argv[2:] and i not in sys.argv[2:]): continue
    if not keep.exists(): Image.open(D / f"{i}.png").convert("RGB").save(keep)
    whole = Image.open(keep); new = Image.open(out).convert("RGB").resize((512, 512), Image.LANCZOS)
    mask = Image.new("L", (512, 512), 0); ImageDraw.Draw(mask).ellipse(patch, fill=255)
    whole.paste(new, box[:2], mask.filter(ImageFilter.GaussianBlur(5))); whole.save(D / f"{i}.png")
