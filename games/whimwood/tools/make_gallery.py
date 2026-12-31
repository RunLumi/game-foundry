"""Writes scripts/gallery.gd from art/pictures.json, and the pictures the game ships:
assets/pictures/<id>.jpg (1024x1365) and assets/thumbs/<id>.jpg (270x360), cut to 3:4 from the middle.
Usage: python3 tools/make_gallery.py FOLDER_WITH_PAINTINGS"""
import json, sys
from pathlib import Path
from PIL import Image
GAME = Path(__file__).resolve().parents[1]
src = Path(sys.argv[1])
pics = json.loads((GAME / "art" / "pictures.json").read_text())["pictures"]
for d in ("pictures", "thumbs"):
    (GAME / "assets" / d).mkdir(parents=True, exist_ok=True)
rows = []
for p in pics:
    f = src / (p["id"] + ".png")
    if not f.exists():
        print("not painted yet:", p["id"]); continue
    im = Image.open(f).convert("RGB"); w, h = im.size
    th = round(w * 4 / 3); top = p.get("top", (h - th) // 2)
    im = im.crop((0, top, w, top + th)).resize((1024, 1365), Image.LANCZOS)
    im.save(GAME / "assets/pictures" / (p["id"] + ".jpg"), quality=91, subsampling=0)
    im.resize((270, 360), Image.LANCZOS).save(GAME / "assets/thumbs" / (p["id"] + ".jpg"), quality=88)
    rows.append('\t{"id": %s, "title": %s,\n\t\t"line": %s,\n\t\t"shapes": %s},\n' % tuple(json.dumps(p[k], ensure_ascii=False) for k in ("id", "title", "line", "shapes")))
(GAME / "scripts" / "gallery.gd").write_text('''extends RefCounted
## The pictures, in shelf order. Made by tools/make_gallery.py from art/pictures.json: change it there.
## `shapes` are the figures sawn out of the picture; small cuts use the first three, large ones all six.

const PICTURES := [
''' + "".join(rows) + ''']


static func count() -> int:
	return PICTURES.size()


static func index_of(id: String) -> int:
	for i in PICTURES.size():
		if PICTURES[i]["id"] == id:
			return i
	return -1


static func picture(i: int) -> Texture2D:
	return load("res://assets/pictures/%s.jpg" % PICTURES[i]["id"])


static func thumb(i: int) -> Texture2D:
	return load("res://assets/thumbs/%s.jpg" % PICTURES[i]["id"])
''', encoding="utf-8")
print(len(rows), "pictures")
