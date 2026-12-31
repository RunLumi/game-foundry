"""Draws a cut over a picture, to look at it: draw_cut.py PICTURE CUT.json OUT.png"""
import json, sys
from PIL import Image, ImageDraw
K = 4
im = Image.open(sys.argv[1]).convert("RGB"); w, h = im.size
th = min(h, w * 4 // 3); im = im.crop((0, (h - th) // 2, w, (h + th) // 2)).resize((300 * K, 400 * K), Image.LANCZOS)
d = ImageDraw.Draw(im)
for p in json.load(open(sys.argv[2])):
    v = [(p["poly"][i] * K, p["poly"][i + 1] * K) for i in range(0, len(p["poly"]), 2)]
    d.line(v + v[:1], fill=(255, 240, 200) if p["figure"] else (40, 24, 12), width=5 if p["figure"] else 4, joint="curve")
im.save(sys.argv[3])
