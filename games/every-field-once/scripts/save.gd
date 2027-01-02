extends RefCounted
## Saved data: checked on the way in, written in one step, readable as a backup. A field map keeps only which
## stretches are laid, as a line of 0 and 1 in the order rules.gd numbers them; everything else follows from that.

const Parish = preload("res://scripts/parish.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://every_field_once_v1.json"
const NAME := "Every Field Once"
const VERSION := 1
const MAX_BYTES := 400000
## How a road was finished.
const HELPED := 1
const ALONE := 2


## `map`: the open one; `roads`: map -> its laid stretches; `done`: map -> HELPED or ALONE, kept only
## while the map's road in `roads` is a finished road; `helped`: maps on
## which the hint laid or lifted a stretch of the road as it stands; `finished`: roads finished, with repeats.
static func defaults() -> Dictionary:
	return {"map": 0, "roads": {}, "done": {}, "helped": {}, "finished": 0, "reduced_motion": false, "look": "auto", "lang": ""}


## The road of map `i` as true or false per stretch when `v` can be one, else []. A road with no stretch is
## not kept: that is how a map starts.
static func road(v: Variant, i: int) -> Array:
	if not v is String:
		return []
	var ne: int = Parish.board(i).ne
	var text: String = v
	if text.length() != ne:
		return []
	var out: Array = []
	var any := false
	for k in ne:
		var ch := text.unicode_at(k)
		if ch != 48 and ch != 49:
			return []
		out.append(ch == 49)
		any = any or ch == 49
	return out if any else []


## A road as it is saved.
static func line(r: Array) -> String:
	var out := ""
	for on in r:
		out += "1" if on else "0"
	return out


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


## The entries of `v` whose key is the number of a map, each through `keep`; null drops it.
static func _by_map(v: Variant, keep: Callable) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for key in v:
			if key is String and key.is_valid_int() and str(int(key)) == key and int(key) >= 0 and int(key) < Parish.count():
				var kept: Variant = keep.call(v[key], int(key))
				if kept != null:
					out[key] = kept
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["map"] = _whole(raw.get("map"), 0, Parish.count() - 1, 0)
	out["roads"] = _by_map(raw.get("roads"), func(v: Variant, i: int) -> Variant:
		return null if road(v, i).is_empty() else v)
	# A map counts as finished only while its stored road is a finished road: one source for the parish map's
	# count and ticks, the spoken state and the way on.
	var roads: Dictionary = out["roads"]
	out["done"] = _by_map(raw.get("done"), func(v: Variant, i: int) -> Variant:
		var how := _whole(v, HELPED, ALONE, 0)
		return how if how > 0 and roads.has(str(i)) and Parish.board(i).is_done(road(roads[str(i)], i)) else null)
	out["helped"] = _by_map(raw.get("helped"), func(v: Variant, _i: int) -> Variant: return true if v is bool and v else null)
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
	var json := JSON.new()
	var v: Variant = json.data if json.parse(text) == OK else null
	var d: Variant = v.get("display") if v is Dictionary else null
	if not d is Dictionary:
		return
	Feedback.set_sound(bool_of(d.get("sound"), Feedback.sound_on))
	Feedback.set_haptics(bool_of(d.get("vibration"), Feedback.haptics_on))
	Display.set_large_text(bool_of(d.get("larger_text"), Display.large_text))
	Display.set_high_contrast(bool_of(d.get("high_contrast"), Display.high_contrast))


static func bool_of(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## {} when the text is not an Every Field Once backup, so nothing is replaced by mistake.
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
