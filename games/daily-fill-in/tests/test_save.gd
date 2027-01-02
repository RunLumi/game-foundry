extends SceneTree
## The save file: version 1.0's is taken over whole, damage never costs more than the damaged part, backups come back.

const Check = preload("res://tests/check.gd")
const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Papers = preload("res://scripts/papers.gd")

var t := Check.new()


func _initialize() -> void:
	_clear()
	t.that(Save.read().is_empty(), "nothing saved: a first start")
	from_one()
	damage()
	round_trip()
	backup()
	_clear()
	t.finish(self, "save")


func _clear() -> void:
	for f in [Save.PATH, Save.OLD_PATH, Save.PATH + ".damaged", Save.OLD_PATH + ".damaged"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## A file exactly as 1.0.2 wrote it: numbers as floats, finished boards kept as full, one half-finished.
func from_one() -> void:
	var half := Rules.blank(Papers.open("30"))
	half[1] = Papers.open("30")["answer"][1]
	var full: Array = Papers.open("5")["answer"]
	var late := Rules.blank(Papers.open("200"))
	late[2] = Papers.open("200")["answer"][2]
	var old := {"version": 1, "state": {"level": 30, "placed": half, "boards": {"5": full, "30": half, "72": Rules.blank(Papers.open("72")), "200": late},
		"solved": [5, 71, 110, 388], "assisted": [71, 30], "fit_only": true, "coach": 3, "reduced_motion": true}}
	_put(Save.OLD_PATH, JSON.stringify(old))
	var before := FileAccess.get_file_as_string(Save.OLD_PATH)
	var d := Save.read()
	t.that(d["open"] == "30" and d["set"] == "en", "the open paper stays open")
	t.that(d["pages"] == {"30": half, "200": late}, "the half-finished pages are there, also one of a later day, nothing else: %s" % str(d["pages"]))
	t.that(d["done"] == {"5": 2, "71": 1, "110": 2, "388": 2}, "finished papers, with and without a hint: %s" % str(d["done"]))
	t.that(d["helped"] == {"30": true}, "a hint on an open paper is remembered")
	t.that(d["finished"] == 4 and d["fits"] and d["reduced_motion"] and d["coach"] == 3, "settings come along")
	Save.write(d)
	t.that(FileAccess.get_file_as_string(Save.OLD_PATH) == before, "the old file is not touched")
	t.that(Save.read() == d, "from now on the new file counts")
	_clear()
	for bad in [{"level": 7}, {"level": "x", "boards": 3, "solved": "no", "placed": [9]}, {"level": 389, "placed": [0, 0, 0, 0, 0, 0]}]:
		_put(Save.OLD_PATH, JSON.stringify({"version": 1, "state": bad}))
		t.that(not Papers.about(Save.read()["open"]).is_empty(), "an odd old save still opens a paper: %s" % str(bad))
	_clear()


func damage() -> void:
	for text in ["", "{", "[]", "{\"version\": 2}", "{\"version\": 99, \"state\": {}}"]:
		_put(Save.PATH, text)
		t.that(Save.read().is_empty() and FileAccess.file_exists(Save.PATH + ".damaged"), "an unreadable file is put aside: %s" % text)
		_clear()
	var p := Papers.open("en:7:3")
	var good := Rules.blank(p)
	good[(p["start"] + 1) % good.size()] = p["answer"][(p["start"] + 1) % good.size()]
	var moved := Rules.blank(p)
	moved[p["start"]] = -1
	var d := Save.clean({"open": "nowhere", "set": "xx", "pages": {"en:7:3": good, "en:7:4": [1, 2], "en:7:5": "x", "en:7:99": good, "en:7:6": Papers.open("en:7:6")["answer"]},
		"done": {"en:7:1": 7, "en:7:2": 2, "zz": 1}, "helped": {"en:7:3": 1, "zz": true}, "coach": -4, "finished": -1, "look": "pink", "lang": "vi", "fits": "yes"})
	t.that(d["open"] == "en:5:0" and d["set"] == "en" and d["pages"] == {"en:7:3": good}, "only whole pages are kept")
	t.that(d["done"] == {"en:7:2": 2} and d["helped"] == {"en:7:3": true} and d["finished"] == 1, "only possible marks are kept")
	t.that(d["look"] == "auto" and d["lang"] == "" and d["fits"] == false, "odd settings fall back")
	t.that(Save.clean({"pages": {"en:7:3": moved}})["pages"].is_empty(), "a page without its printed word is not one of ours")
	for odd in ["x", [[0]], [[99, []]], [[0, [[0, 77]]]], [[0, [[0]]]]]:
		t.that(Save.clean({"steps": {"en:7:3": odd}})["steps"].is_empty(), "odd steps back are dropped: %s" % str(odd))
	for v in [null, 3, [], "x", {"pages": [], "done": 4}]:
		t.that(Save.clean(v)["open"] == "en:5:0", "%s is no save" % str(v))


func round_trip() -> void:
	var d := Save.defaults()
	d["open"] = "num:11:3"
	d["set"] = "num"
	var p := Papers.open("num:11:3")
	var page := Rules.blank(p)
	page[(p["start"] + 2) % page.size()] = p["answer"][(p["start"] + 2) % page.size()]
	d["pages"]["num:11:3"] = page
	d["done"]["num:d:400"] = 2
	d["finished"] = 12
	d["when"]["num:d:400"] = Papers.FIRST_DAY
	d["steps"]["num:11:3"] = [[0, [[(p["start"] + 2) % page.size(), -1]]]]
	t.that(Save.write(d) and Save.read() == d, "what is written comes back the same")


func backup() -> void:
	var d := Save.read()
	var text := Save.backup(d)
	t.that(Save.restore(text) == d, "a backup comes back the same")
	t.that(text.contains("\n") and text.contains("\"Daily Fill-In\""), "and a person can read it")
	for bad in ["", "hello", "{}", text.replace("Daily Fill-In", "Box Forecast"), text.replace("\"version\": 2", "\"version\": 3")]:
		t.that(Save.restore(bad).is_empty(), "a foreign text restores nothing")
