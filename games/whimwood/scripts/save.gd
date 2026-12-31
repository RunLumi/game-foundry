extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. An unfinished
## picture is its cut's seed and the numbers of the pieces that are set; the cut is sawn again from the
## seed. Every field is checked; anything wrong falls back to its default.

const Cut = preload("res://scripts/cut.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://whimwood_v1.json"
const NAME := "Whimwood"
const VERSION := 1
const MAX_BYTES := 1000000
const UNDER := ["none", "lines", "faint"]


## `open` and `done` are keyed "<picture id>/<size>": a seed with its set pieces, and how often finished.
## `begun`: the nearly finished first picture has been used. `rest`: the seed of a finished picture still on the table.
static func defaults() -> Dictionary:
	return {"picture": Gallery.PICTURES[0]["id"], "size": "small", "open": {}, "done": {}, "finished": 0,
		"begun": false, "rest": -1,
		"under": "none", "lid": true, "reduced_motion": false, "look": "auto", "lang": ""}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["picture"] = _pick(raw.get("picture"), Gallery.PICTURES.map(func(p: Dictionary) -> String: return p["id"]), out["picture"])
	out["size"] = _pick(raw.get("size"), Cut.ORDER, "small")
	out["finished"] = _whole(raw.get("finished"), 0, 9999999, 0)
	out["begun"] = bool_of(raw.get("begun"), false)
	out["rest"] = _whole(raw.get("rest"), 0, 2000000000, -1)
	out["under"] = _pick(raw.get("under"), UNDER, "none")
	out["lid"] = bool_of(raw.get("lid"), true)
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	for p in Gallery.PICTURES:
		for size_name in Cut.ORDER:
			var key: String = p["id"] + "/" + size_name
			if raw.get("done") is Dictionary:
				var times := _whole(raw["done"].get(key), 1, 99999, 0)
				if times > 0:
					out["done"][key] = times
			if raw.get("open") is Dictionary:
				var game := _game(raw["open"].get(key), size_name)
				if not game.is_empty():
					out["open"][key] = game
	out["begun"] = out["begun"] or out["finished"] > 0 or not (out["open"] as Dictionary).is_empty()
	return out


## {"seed", "set"}: each number once, on the board, and not all of them.
static func _game(raw: Variant, size_name: String) -> Dictionary:
	if not raw is Dictionary or not raw.get("set") is Array:
		return {}
	var seed_no := _whole(raw.get("seed"), 0, 2000000000, -1)
	if seed_no < 0:
		return {}
	var n := Cut.count(size_name)
	var seen := {}
	for v in raw["set"]:
		var i := _whole(v, 0, n - 1, -1)
		if i >= 0:
			seen[i] = true
	return {} if seen.size() >= n else {"seed": seed_no, "set": seen.keys()}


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
	if f == null or f.get_length() > MAX_BYTES:
		return defaults()
	var json := JSON.new()
	if json.parse(f.get_as_text()) != OK or not json.data is Dictionary or not _is_version(json.data.get("version")):
		return defaults()
	return clean(json.data.get("state"))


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


## {} when the text is not a Whimwood backup, so nothing is replaced by mistake.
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
