extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The room is saved after every
## change, and every other room keeps the mirrors that were left in it. Anything wrong falls back to its default.

const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://wake_the_cat_v1.json"
const NAME := "Wake the Cat"
const VERSION := 1
const MAX_BYTES := 200000


## `room`: the open one; `boards`: room -> mirrors in it, see pack(); `done`: room -> 2 when done alone, 1 with a
## mirror placed by the hint; `helped`: rooms in which the hint has placed a mirror; `finished`: how often a room was done.
static func defaults() -> Dictionary:
	return {"room": 0, "boards": {}, "done": {}, "helped": {}, "finished": 0, "reduced_motion": false, "look": "auto", "lang": ""}


static func pack(mirrors: Dictionary) -> Array:
	return mirrors.keys().map(func(at: Vector2i) -> Array: return [at.x, at.y, mirrors[at]])


static func unpack(v: Variant) -> Dictionary:
	var out := {}
	if v is Array:
		for m in v:
			if m is Array and m.size() == 3:
				var x := _whole(m[0], 0, Room.MOST - 1, -1)
				var y := _whole(m[1], 0, Room.MOST - 1, -1)
				var kind := _whole(m[2], Room.SLASH, Room.BACK, 0)
				if x >= 0 and y >= 0 and kind > 0:
					out[Vector2i(x, y)] = kind
	return out


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## The entries of `v` whose key is the number of a room, each through `clean_one`; null drops it.
static func _by_room(v: Variant, clean_one: Callable) -> Dictionary:
	var out := {}
	if v is Dictionary:
		for key in v:
			if key is String and key.is_valid_int() and str(int(key)) == key and int(key) >= 0 and int(key) < Rooms.count():
				var kept: Variant = clean_one.call(v[key], int(key))
				if kept != null:
					out[key] = kept
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["room"] = _whole(raw.get("room"), 0, Rooms.count() - 1, 0)
	out["boards"] = _by_room(raw.get("boards"), func(v: Variant, i: int) -> Variant:
		var kept := Room.clean_mirrors(Rooms.all()[i], unpack(v))
		return null if kept.is_empty() else pack(kept))
	out["done"] = _by_room(raw.get("done"), func(v: Variant, _i: int) -> Variant:
		var how := _whole(v, 1, 2, 0)
		return how if how > 0 else null)
	out["helped"] = _by_room(raw.get("helped"), func(v: Variant, _i: int) -> Variant: return true if v is bool and v else null)
	out["finished"] = maxi(_whole(raw.get("finished"), 0, 9999999, 0), out["done"].size())
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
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


## {} when the text is not a Wake the Cat backup, so nothing is replaced by mistake.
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
