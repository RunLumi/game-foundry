extends RefCounted
## Saved data: checked on the way in, written in one step, readable as a backup. A house keeps only which windows
## were pressed an odd number of times and how many presses were made; the lights follow from that.

const Lights = preload("res://scripts/lights.gd")
const Houses = preload("res://scripts/houses.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://goodnight_row_v1.json"
const NAME := "Goodnight Row"
const VERSION := 1
const MAX_BYTES := 200000
const MOST_PRESSES := 9999
## How a house was put to sleep.
const HELPED := 1
const ALONE := 2
const FEWEST := 3


## `house`: the open one; `boards`: house -> [pressed windows as bits, presses made]; `done`: house -> HELPED,
## ALONE or FEWEST; `helped`: houses in which the hint pressed a window; `finished`: houses put to sleep, with repeats.
static func defaults() -> Dictionary:
	return {"house": 0, "boards": {}, "done": {}, "helped": {}, "finished": 0, "reduced_motion": false, "look": "auto", "lang": ""}


## [pressed, presses] when `v` can be the state of house `i`, else [].
static func board(v: Variant, i: int) -> Array:
	if not v is Array or v.size() != 2:
		return []
	var n := int(Houses.all()[i]["front"]["n"])
	var pressed := _whole(v[0], 0, (1 << n) - 1, -1)
	var presses := _whole(v[1], 0, MOST_PRESSES, -1)
	var odd := Lights.count(pressed) if pressed >= 0 else 0
	if pressed < 0 or presses < odd or (presses - odd) % 2 != 0 or presses == 0:
		return []
	return [pressed, presses]


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


## The entries of `v` whose key is the number of a house, each through `keep`; null drops it.
static func _by_house(v: Variant, keep: Callable) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for key in v:
			if key is String and key.is_valid_int() and str(int(key)) == key and int(key) >= 0 and int(key) < Houses.count():
				var kept: Variant = keep.call(v[key], int(key))
				if kept != null:
					out[key] = kept
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["house"] = _whole(raw.get("house"), 0, Houses.count() - 1, 0)
	out["boards"] = _by_house(raw.get("boards"), func(v: Variant, i: int) -> Variant:
		var kept := board(v, i)
		return null if kept.is_empty() else kept)
	out["done"] = _by_house(raw.get("done"), func(v: Variant, _i: int) -> Variant:
		var how := _whole(v, HELPED, FEWEST, 0)
		return how if how > 0 else null)
	out["helped"] = _by_house(raw.get("helped"), func(v: Variant, _i: int) -> Variant: return true if v is bool and v else null)
	out["finished"] = maxi(_whole(raw.get("finished"), 0, 9999999, 0), out["done"].size())
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = str(raw.get("look")) if raw.get("look") is String and str(raw.get("look")) in Palette.LOOKS else "auto"
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	return out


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


## {} when the text is not a Goodnight Row backup, so nothing is replaced by mistake.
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
