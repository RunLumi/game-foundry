extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. A box is saved as its turns (see
## box.gd), so it comes back exactly as it was left. Anything wrong falls back to its default.

const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const Dice = preload("res://scripts/dice.gd")
const Boards = preload("res://scripts/boards.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://box_forecast_v2.json"  # v1 was the unreleased prototype
const NAME := "Box Forecast"
const VERSION := 2
const MAX_BYTES := 1000000
const MODES := ["alone", "two", "known"]
const ROUNDS := 5  # boxes for each of two people


## `alone` and `two`: one open box for each size of box, so that changing the size loses nothing. `two` also holds both
## lists of points. `again`: the sizes whose open box is played with the same dice again, which is not counted.
## `boards`: known rolls, board -> turns; `done`: board -> 2 when done alone, 1 with a hint; `helped`: boards with a hint
## since the beginning. `log`: size -> [boxes, shut, points, fewest, points of the harbour master].
static func defaults() -> Dictionary:
	return {"mode": "alone", "size": 9, "alone": {}, "two": {}, "again": {}, "board": 0, "boards": {}, "done": {}, "helped": {}, "log": {},
		"finished": 0, "reduced_motion": false, "look": "auto", "lang": ""}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## The entries of `v` whose key is a whole number that `allowed` accepts, each through `clean_one`; null drops it.
static func _keyed(v: Variant, allowed: Callable, clean_one: Callable) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for key in v:
			if key is String and key.is_valid_int() and str(int(key)) == key and allowed.call(int(key)):
				var kept: Variant = clean_one.call(v[key], int(key))
				if kept != null:
					out[key] = kept
	return out


static func _a_size(n: int) -> bool:
	return n in Rules.SIZES


static func _a_board(n: int) -> bool:
	return n >= 0 and n < Boards.count()


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["mode"] = _pick(raw.get("mode"), MODES, "alone")
	var size := _whole(raw.get("size"), 9, 12, 9)
	out["size"] = size if _a_size(size) else 9
	out["alone"] = _keyed(raw.get("alone"), _a_size, _live_box)
	out["two"] = _keyed(raw.get("two"), _a_size, _match)
	out["again"] = _keyed(raw.get("again"), _a_size, _truth)
	out["board"] = _whole(raw.get("board"), 0, Boards.count() - 1, 0)
	out["boards"] = _keyed(raw.get("boards"), _a_board, func(v: Variant, i: int) -> Variant:
		var turns: Array = Boards.resume(i, v)["turns"]
		return null if turns.is_empty() else turns)
	out["done"] = _keyed(raw.get("done"), _a_board, func(v: Variant, _i: int) -> Variant:
		var how := _whole(v, 1, 2, 0)
		return how if how > 0 else null)
	out["helped"] = _keyed(raw.get("helped"), _a_board, _truth)
	out["log"] = _keyed(raw.get("log"), _a_size, _log)
	out["finished"] = maxi(_whole(raw.get("finished"), 0, 9999999, 0), out["done"].size())
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	return out


static func _truth(v: Variant, _i: int) -> Variant:
	return true if v is bool and v else null


static func _live_box(v: Variant, size: int) -> Variant:
	var b := Box.revive(v)
	return null if b.is_empty() or b["size"] != size or Box.known(b) else b


## Both lists of points must be possible: in turn, no more than five each.
static func _match(v: Variant, size: int) -> Variant:
	if not v is Dictionary or not v.get("points") is Array or v["points"].size() != 2:
		return null
	var b: Variant = _live_box(v.get("box"), size)
	if b == null:
		return null
	var lists := []
	for side in v["points"]:
		if not side is Array or side.size() > ROUNDS:
			return null
		var kept := []
		for p in side:
			var n := _whole(p, 0, Rules.points(Rules.full(size)), -1)
			if n < 0:
				return null
			kept.append(n)
		lists.append(kept)
	var ahead: int = lists[0].size() - lists[1].size()
	if not ahead in [0, 1] or (Box.over(b) and lists[0].size() + lists[1].size() == 0) or (not Box.over(b) and lists[1].size() == ROUNDS):
		return null
	return {"box": b, "points": lists}


static func _log(v: Variant, size: int) -> Variant:
	if not v is Array or v.size() != 5:
		return null
	var most := Rules.points(Rules.full(size))
	var boxes := _whole(v[0], 1, 9999999, 0)
	var out := [boxes, _whole(v[1], 0, boxes, -1), _whole(v[2], 0, boxes * most, -1), _whole(v[3], 0, most, -1), _whole(v[4], 0, boxes * most, -1)]
	return null if boxes == 0 or -1 in out else out


static func _is_version(v: Variant) -> bool:
	return (v is int or v is float) and float(v) == float(VERSION)


static func write(data: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"version": VERSION, "state": data}))
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return defaults()
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return defaults()
	if f.get_length() > MAX_BYTES:
		_keep_aside(f)
		return defaults()
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary or not _is_version(json.data.get("version")):
		_keep_aside(f)
		return defaults()
	return clean(json.data.get("state"))


## The next save would write over a file that cannot be read, so it is copied first.
static func _keep_aside(f: FileAccess) -> void:
	f.close()
	DirAccess.copy_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PATH + ".damaged"))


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


static func bool_of(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## {} when the text is not a Box Forecast backup, so nothing is replaced by mistake.
static func restore(text: String) -> Dictionary:
	if text.length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var game: Variant = json.data.get("game")
	if not game is String or game != NAME or not _is_version(json.data.get("version")) or not json.data.get("state") is Dictionary:
		return {}
	return clean(json.data["state"])
