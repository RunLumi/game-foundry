extends SceneTree
## Saved data: defaults, junk in every field, impossible boxes, the way through a file, the backup, a damaged file.

const Check = preload("res://tests/check.gd")
const Save = preload("res://scripts/save.gd")
const Box = preload("res://scripts/box.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

var t := Check.new()


func played(size: int, seed_value: int, turns: int) -> Dictionary:
	var b := Box.open(size, seed_value)
	for _k in turns:
		if not Box.over(b):
			b = Box.throw(b, 2)
		if not Box.over(b):
			b = Box.put_down(b, Rules.best_way(size, Box.standing(b), Box.total(b)))
	return b


func valid() -> Dictionary:
	var d := Save.defaults()
	d["mode"] = "two"
	d["size"] = 12
	d["alone"] = {"9": played(9, 5, 2), "12": played(12, 8, 3)}
	d["two"] = {"12": {"box": played(12, 9, 1), "points": [[11, 20], [9]]}}
	d["again"] = {"9": true}
	d["board"] = 44
	var b := Box.throw(Boards.open(44), 2)
	d["boards"] = {"44": Box.put_down(b, Rules.safe_way(b["size"], Box.standing(b), b["rolls"], 0))["turns"]}
	d["done"] = {"3": 2, "4": 1}
	d["helped"] = {"44": true}
	d["log"] = {"9": [10, 1, 113, 0, 98]}
	d["finished"] = 14
	d["reduced_motion"] = true
	d["look"] = "night"
	d["lang"] = "de"
	return d


func _initialize() -> void:
	t.that(Save.clean(null) == Save.defaults() and Save.clean({}) == Save.defaults() and Save.clean([]) == Save.defaults(), "nothing saved is the defaults")
	t.that(Save.clean(valid()) == valid(), "a good save stays as it is")
	t.that(Save.clean(JSON.parse_string(JSON.stringify(valid()))) == valid(), "also after the way through a file")
	_junk()
	_matches()
	_files()
	Save.write(Save.defaults())
	Display.clear_saved()
	t.finish(self, "save")


func _junk() -> void:
	var junk: Array = [null, NAN, INF, -INF, 1e30, 99.5, 2.5, 1e12, -0.5, "", "x", "3", "true", [], [1], {}, {"a": 1}, "ALONE", [[]], -1e10,
		"de-XX", [null], "night ", "-1", " ", "vi", 0.0001, "NaN", {"9": {}}, {"9": null}]
	for v in junk:
		var raw := {}
		for field in Save.defaults():
			raw[field] = v
		t.that(Save.clean(raw) == Save.defaults(), "junk in every field is the defaults: %s" % str(v))
		for field in Save.defaults():
			raw = valid()
			raw[field] = v
			var out := Save.clean(raw)
			for other in Save.defaults():
				if other != field and other != "finished":
					t.that(out[other] == valid()[other], "junk as %s costs only that: %s" % [field, str(v)])
		for field in ["alone", "two", "again", "log"]:
			raw = valid()
			raw[field]["10"] = v
			t.that(Save.clean(raw)[field].size() <= valid()[field].size() + int(v is bool), "junk for one box leaves the others: %s %s" % [field, str(v)])
	var more := valid()
	more["evil"] = 1
	t.that(Save.clean(more) == valid(), "unknown keys are dropped")
	for key in ["150", "-1", "x", "007", "1.5", ""]:
		t.that(Save.clean({"done": {key: 2}})["done"].is_empty(), "there is no board %s" % key)
	t.that(Save.clean({"log": {"9": [3, 4, 10, 0, 10]}})["log"].is_empty(), "not more shut than played")


func _matches() -> void:
	var b := played(9, 9, 1)
	for bad in [[[1], [1, 2]], [[1, 2, 3], [1]], [[46], []], [[1]], [[1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1]], "x", [[1, "a"], [2]]]:
		t.that(Save.clean({"two": {"9": {"box": b, "points": bad}}})["two"].is_empty(), "no match from %s" % str(bad))
	t.that(Save.clean({"two": {"9": {"box": played(10, 9, 1), "points": [[], []]}}})["two"].is_empty(), "a match has one size")


func _files() -> void:
	t.that(Save.write(valid()) and Save.read() == valid(), "written and read again")
	t.that(not FileAccess.file_exists(Save.PATH + ".tmp"), "no file left behind")
	var text := Save.backup(valid())
	t.that(text.contains("Box Forecast") and Save.restore(text) == valid(), "a backup brings everything back")
	Feedback.set_sound(false)
	Display.set_large_text(true)
	var loud := Save.backup(valid())
	Feedback.set_sound(true)
	Display.set_large_text(false)
	Save.apply_display(loud)
	t.that(not Feedback.sound_on and Display.large_text, "also sound and text size")
	Feedback.set_sound(true)
	Display.set_large_text(false)
	for other in [{"game": "Mind the Piano", "version": 2, "state": {}}, {"game": "Box Forecast", "version": 1, "state": {}}, {"game": "Box Forecast", "version": 2, "state": [1]}, {"version": 2, "state": {}}, [1]]:
		t.that(Save.restore(JSON.stringify(other)).is_empty(), "refused: %s" % str(other))
	t.that(Save.restore("no json").is_empty() and Save.restore("x".repeat(Save.MAX_BYTES + 1)).is_empty(), "refused: not a backup, too long")
	var big := FileAccess.open(Save.PATH, FileAccess.WRITE)
	big.store_string("x".repeat(Save.MAX_BYTES + 1))
	big.close()
	t.that(Save.read() == Save.defaults() and FileAccess.file_exists(Save.PATH + ".damaged"), "a file that is too large is kept beside the new one")
	for broken in ["{\"version\": 2, \"state\": {\"finished\": 4", JSON.stringify({"version": 9, "state": valid()})]:
		var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
		f.store_string(broken)
		f.close()
		t.that(Save.read() == Save.defaults(), "a damaged file is a fresh start")
		t.that(FileAccess.get_file_as_string(Save.PATH + ".damaged") == broken, "and is kept beside it")
