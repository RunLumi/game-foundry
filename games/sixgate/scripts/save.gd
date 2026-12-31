extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup.
## Of the game only its set-up and its log are stored; rules.gd rebuilds the board, the die
## that waits for a move and the dice record from them.

const R = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://sixgate_v1.json"
const NAME := "Sixgate"
const VERSION := 1
const MAX_BYTES := 400000


static func defaults() -> Dictionary:
	return {"seats": ["person", "steady", "steady", "steady"], "quick": true, "blocks": false, "head": true,
		"auto": true, "speed": "brisk", "game": {}, "game_no": 0, "counted": false, "coach": 0,
		"reduced_motion": false, "look": "auto", "lang": "", "finished": 0,
		"records": {"solo_played": 0, "solo_won": 0, "shared_played": 0}}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


## Seats must be four known words with at least two sides, one of them a person.
static func seats_ok(seats: Variant) -> bool:
	if not seats is Array or seats.size() != R.SIDES:
		return false
	for s in seats:
		if not s is String or not s in Palette.SEATS:
			return false
	return seats.count("off") <= 2 and seats.count("person") >= 1


## The set-up a new game with these settings has, apart from its seed and who starts.
static func matches(d: Dictionary, st: Dictionary) -> bool:
	if st.is_empty():
		return false
	for s in R.SIDES:
		if st["active"][s] != (d["seats"][s] != "off"):
			return false
	return st["n"] == (2 if d["quick"] else 4) and st["blocks"] == d["blocks"] and st["head"] == d["head"]


## Every field checked; anything wrong falls back to its default.
static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	if seats_ok(raw.get("seats")):
		out["seats"] = raw["seats"].duplicate()
	for k in ["quick", "head", "auto"]:
		out[k] = not (raw.get(k) is bool) or raw[k]
	for k in ["blocks", "counted", "reduced_motion"]:
		out[k] = raw.get(k) is bool and raw[k]
	out["speed"] = raw["speed"] if raw.get("speed") is String and raw["speed"] in Palette.SPEEDS else "brisk"
	out["game_no"] = _whole(raw.get("game_no"), 0, 9999999, 0)
	out["coach"] = _whole(raw.get("coach"), 0, Palette.COACH_DONE, 0)
	out["finished"] = _whole(raw.get("finished"), 0, 9999999, 0)
	out["look"] = raw["look"] if raw.get("look") is String and raw["look"] in Palette.LOOKS else "auto"
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	var g: Variant = raw.get("game")
	var st: Dictionary = R.replay(g.get("cfg"), g.get("log")) if g is Dictionary else {}
	if matches(out, st):
		out["game"] = {"cfg": R.config(st), "log": st["log"].duplicate()}
	# Only a finished game can have been counted.
	out["counted"] = out["counted"] and not out["game"].is_empty() and R.is_over(st)
	var recs: Variant = raw.get("records")
	if recs is Dictionary:
		var played := _whole(recs.get("solo_played"), 0, 9999999, 0)
		out["records"] = {"solo_played": played, "solo_won": _whole(recs.get("solo_won"), 0, played, 0),
			"shared_played": _whole(recs.get("shared_played"), 0, 9999999, 0)}
	return out


## The saved game, or {} when there is none.
static func game_of(d: Dictionary) -> Dictionary:
	var g: Dictionary = d["game"]
	return {} if g.is_empty() else R.replay(g["cfg"], g["log"])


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


## Applies the display settings of a backup made by backup(). Call only with text that
## restore() accepted.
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


## {} when the text is not a Sixgate backup, so nothing is replaced by mistake.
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
