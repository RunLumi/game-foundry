extends RefCounted
## Saved data: checked on the way in, written atomically, readable as a backup. Takes over the save of version 1.0,
## whose file is never changed. Anything wrong falls back to its default.

const Rules = preload("res://scripts/rules.gd")
const Papers = preload("res://scripts/papers.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://daily_fill_in_v2.json"
const OLD_PATH := "user://playtest_v1.json"  # version 1.0
const NAME := "Daily Fill-In"
const VERSION := 2
const MAX_BYTES := 4000000
const COACH_STEPS := 3
const STEPS := 400  # kept for undo


## `open`: the paper on the table. `pages`: paper -> placed words, for papers begun and not finished. `done`: paper -> 2
## when solved alone, 1 with a hint. `when`: paper -> the day on its stamp. `helped`: begun papers with a hint.
## `steps`: paper -> what undo takes back, each step [place under the marker, [[place, word before], ...]]. `finished` counts solved papers, again and again.
static func defaults() -> Dictionary:
	return {"open": "en:5:0", "set": "en", "pages": {}, "done": {}, "when": {}, "helped": {}, "steps": {}, "coach": 0, "finished": 0, "fits": false,
		"reduced_motion": false, "look": "auto", "lang": ""}


static func whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func bool_of(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	if not Papers.about(raw.get("open")).is_empty():
		out["open"] = raw["open"]
	out["set"] = raw["set"] if Papers.is_set(raw.get("set")) else Papers.about(out["open"])["set"]
	if raw.get("pages") is Dictionary:
		for id in raw["pages"]:
			var page := _page(id, raw["pages"][id])
			if not page.is_empty():
				out["pages"][id] = page
	if raw.get("done") is Dictionary:
		for id in raw["done"]:
			var how := whole(raw["done"][id], 1, 2, 0)
			if how > 0 and not Papers.about(id).is_empty():
				out["done"][id] = how
	if raw.get("helped") is Dictionary:
		for id in raw["helped"]:
			if not Papers.about(id).is_empty():
				out["helped"][id] = true
	if raw.get("when") is Dictionary:
		for id in raw["when"]:
			if out["done"].has(id) and whole(raw["when"][id], 1, 99999999999, 0) > 0:
				out["when"][id] = int(raw["when"][id])
	if raw.get("steps") is Dictionary:
		for id in raw["steps"]:
			var steps := _steps(id, raw["steps"][id])
			if not steps.is_empty():
				out["steps"][id] = steps
	out["coach"] = whole(raw.get("coach"), 0, COACH_STEPS, COACH_STEPS)
	out["finished"] = maxi(whole(raw.get("finished"), 0, 9999999, 0), out["done"].size())
	out["fits"] = bool_of(raw.get("fits"), false)
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = raw["look"] if raw.get("look") is String and raw["look"] in Palette.LOOKS else "auto"
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	return out


## A page with its words as whole numbers, or [] when it is damaged, empty or finished.
static func _page(id: Variant, v: Variant) -> Array:
	if Papers.about(id).is_empty() or not v is Array:
		return []
	var p := Papers.open(id)
	if v.size() != p["slots"].size():
		return []
	var placed: Array = []
	for x in v:
		var w := whole(x, -1, p["words"].size() - 1, -2)
		if w == -2:
			return []
		placed.append(w)
	if Rules.letters(p, placed).is_empty() or Rules.complete(p, placed) or placed == Rules.blank(p):
		return []
	if p["start"] >= 0 and placed[p["start"]] != p["answer"][p["start"]]:
		return []
	return placed


## The steps back of a paper, or [] when anything about them is odd.
static func _steps(id: Variant, v: Variant) -> Array:
	if Papers.about(id).is_empty() or not v is Array or v.size() > STEPS:
		return []
	var places: int = Papers.open(id)["slots"].size()
	var out: Array = []
	for step in v:
		if not step is Array or step.size() != 2 or whole(step[0], 0, places - 1, -1) < 0 or not step[1] is Array:
			return []
		var changes: Array = []
		for c in step[1]:
			if not c is Array or c.size() != 2 or whole(c[0], 0, places - 1, -1) < 0 or whole(c[1], -1, places - 1, -2) == -2:
				return []
			changes.append([int(c[0]), int(c[1])])
		out.append([int(step[0]), changes])
	return out


## Version 1.0 kept: level, placed, boards, solved, assisted, fit_only, coach, reduced_motion.
static func from_old(s: Dictionary) -> Dictionary:
	var out := {"open": str(whole(s.get("level"), 0, Papers.Old.PAPERS.size() - 1, 0)), "set": "en", "pages": {}, "done": {}, "helped": {},
		"coach": whole(s.get("coach"), 0, COACH_STEPS, COACH_STEPS), "fits": s.get("fit_only"), "reduced_motion": s.get("reduced_motion")}
	if s.get("boards") is Dictionary:
		for k in s["boards"]:
			out["pages"][str(k)] = s["boards"][k]
	if s.get("placed") is Array:
		out["pages"][out["open"]] = s["placed"]
	var helped := {}
	if s.get("assisted") is Array:
		for n in s["assisted"]:
			helped[str(whole(n, 0, Papers.Old.PAPERS.size() - 1, -1))] = true
	if s.get("solved") is Array:
		for n in s["solved"]:
			var id := str(whole(n, 0, Papers.Old.PAPERS.size() - 1, -1))
			out["done"][id] = 1 if helped.has(id) else 2
	for id in helped:
		if not out["done"].has(id):
			out["helped"][id] = true
	return clean(out)


static func _is_version(v: Variant, n: int) -> bool:
	return (v is int or v is float) and float(v) == float(n)


static func write(data: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"version": VERSION, "state": data}))
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


## {} on a first start.
static func read() -> Dictionary:
	var v := _file(PATH, VERSION)
	if not v.is_empty():
		return clean(v)
	v = _file(OLD_PATH, 1)
	return {} if v.is_empty() else from_old(v)


static func _file(path: String, version: int) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var json := JSON.new()
	if f.get_length() <= MAX_BYTES and json.parse(f.get_as_text()) == OK and json.data is Dictionary \
			and _is_version(json.data.get("version"), version) and json.data.get("state") is Dictionary:
		return json.data["state"]
	f.close()  # the next save would write over a file that cannot be read, so it is copied first
	DirAccess.copy_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".damaged"))
	return {}


## The backup is plain JSON a person can read, with the sound and display settings.
static func backup(data: Dictionary) -> String:
	return JSON.stringify({"game": NAME, "version": VERSION, "state": data,
		"display": {"sound": Feedback.sound_on, "vibration": Feedback.haptics_on,
			"larger_text": Display.large_text, "high_contrast": Display.high_contrast}}, "  ")


static func apply_display(text: String) -> void:
	var v: Variant = JSON.parse_string(text)
	var d: Variant = v.get("display") if v is Dictionary else null
	if not d is Dictionary:
		return
	Feedback.set_sound(bool_of(d.get("sound"), Feedback.sound_on))
	Feedback.set_haptics(bool_of(d.get("vibration"), Feedback.haptics_on))
	Display.set_large_text(bool_of(d.get("larger_text"), Display.large_text))
	Display.set_high_contrast(bool_of(d.get("high_contrast"), Display.high_contrast))


## {} when the text is not a backup of this game, so nothing is replaced by mistake.
static func restore(text: String) -> Dictionary:
	if text.length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var game: Variant = json.data.get("game")
	if not game is String or game != NAME or not _is_version(json.data.get("version"), VERSION) or not json.data.get("state") is Dictionary:
		return {}
	return clean(json.data["state"])
