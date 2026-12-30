extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The open room
## is stored as its moves (rules.gd replays them). Every field is checked; anything wrong falls back
## to its default, and unreadable data loads as a fresh start.

const R = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://mind_the_piano_v1.json"
const NAME := "Mind the Piano"
const VERSION := 1
const MAX_BYTES := 16000000
const MAX_MOVES := 20000  # in one room; no room needs more than 90


## `best` holds the fewest moves for each cleared room, by its number as text; `open` the moves of rooms
## left unfinished, in the same way. The room on the screen has its own in `moves`.
static func defaults() -> Dictionary:
	return {"room": 0, "moves": [], "best": {}, "open": {}, "finished": 0, "reduced_motion": false, "look": "auto", "lang": ""}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## Every field checked; anything wrong falls back to its default.
static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["room"] = _whole(raw.get("room"), 0, R.count() - 1, 0)
	out["finished"] = _whole(raw.get("finished"), 0, 9999999, 0)
	out["reduced_motion"] = raw.get("reduced_motion") is bool and raw["reduced_motion"]
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	out["best"] = _best(raw.get("best"))
	out["moves"] = _moves(out["room"], raw.get("moves"))
	out["open"] = _open(raw.get("open"))
	return out


## The open room's moves, kept only when all of them are legal.
static func _moves(i: int, raw: Variant) -> Array:
	if not raw is Array or (raw as Array).is_empty() or (raw as Array).size() > MAX_MOVES or R.replay(R.room(i), raw).is_empty():
		return []
	return (raw as Array).map(func(m: Array) -> Array: return [int(m[0]), int(m[1])])


static func _open(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for i in R.count():
			var moves := _moves(i, raw.get(str(i)))
			if not moves.is_empty():
				out[str(i)] = moves
	return out


## Fewer moves than a room needs cannot be true and are dropped.
static func _best(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for i in R.count():
			var n := _whole(raw.get(str(i)), int(R.room(i)["min"]), 9999999, -1)
			if n > 0:
				out[str(i)] = n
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
	return _unwrap(f.get_as_text())


static func _unwrap(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary or not _is_version(json.data.get("version")):
		return defaults()
	return clean(json.data.get("state"))


## The backup is plain JSON a person can read. Sound, vibration and display settings are kept
## outside the game, so the backup carries them too.
static func backup(data: Dictionary) -> String:
	return JSON.stringify({"game": NAME, "version": VERSION, "state": data,
		"display": {"sound": Feedback.sound_on, "vibration": Feedback.haptics_on,
			"larger_text": Display.large_text, "high_contrast": Display.high_contrast}}, "  ")


## Applies the display settings of a backup made by backup(). Old backups without them change nothing.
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


## {} when the text is not a Mind the Piano backup, so nothing is replaced by mistake.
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
