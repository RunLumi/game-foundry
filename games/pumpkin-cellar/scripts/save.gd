extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The garden is saved after every
## move, with the way back to its beginning; every other garden keeps its pumpkins where they were left. Anything wrong falls back to its default.

const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://pumpkin_cellar_v1.json"
const NAME := "Pumpkin Cellar"
const VERSION := 1
const MAX_BYTES := 2000000
const PAST := 80  # steps that can be undone in one garden; the longest solution has 32


## `garden`: the open one; `boards`: garden -> where badger and pumpkins stand, see Garden.pack(); `past`:
## garden -> the earlier positions, for Undo; `done`: garden -> 2 when done alone, 1 with a hint;
## `helped`: gardens in which a hint was shown since the beginning; `finished`: how often a garden was done.
static func defaults() -> Dictionary:
	return {"garden": 0, "boards": {}, "past": {}, "done": {}, "helped": {}, "finished": 0, "reduced_motion": false, "look": "auto", "lang": ""}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## The entries of `v` whose key is the number of a garden, each through `clean_one`; null drops it.
static func _by_garden(v: Variant, clean_one: Callable) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for key in v:
			if key is String and key.is_valid_int() and str(int(key)) == key and int(key) >= 0 and int(key) < Gardens.count():
				var kept: Variant = clean_one.call(v[key], int(key))
				if kept != null:
					out[key] = kept
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["garden"] = _whole(raw.get("garden"), 0, Gardens.count() - 1, 0)
	out["boards"] = _by_garden(raw.get("boards"), func(v: Variant, i: int) -> Variant: return _position(Gardens.open(i), v))
	out["past"] = _by_garden(raw.get("past"), func(v: Variant, i: int) -> Variant:
		if not v is Array:
			return null
		var way: Array = v.slice(-PAST).map(func(p: Variant) -> Variant: return _position(Gardens.open(i), p)).filter(func(p: Variant) -> bool: return p != null)
		return null if way.is_empty() else way)
	out["done"] = _by_garden(raw.get("done"), func(v: Variant, _i: int) -> Variant:
		var how := _whole(v, 1, 2, 0)
		return how if how > 0 else null)
	out["helped"] = _by_garden(raw.get("helped"), func(v: Variant, _i: int) -> Variant: return true if v is bool and v else null)
	out["finished"] = maxi(_whole(raw.get("finished"), 0, 9999999, 0), out["done"].size())
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	return out


## A position that is possible in this garden, or null.
static func _position(g: Dictionary, v: Variant) -> Variant:
	var then := Garden.unpack(g, v)
	return null if then.is_empty() else Garden.pack(then[0], then[1])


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
		f.close()
		DirAccess.copy_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PATH + ".damaged"))  # the next save would write over it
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


## {} when the text is not a Pumpkin Cellar backup, so nothing is replaced by mistake.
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
