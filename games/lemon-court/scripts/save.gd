extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The round is saved
## after every play and every step of the player's turn. A round with a missing or doubled tile is not
## loaded. Every field is checked; anything wrong falls back to its default.

const Tiles = preload("res://scripts/tiles.gd")
const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://lemon_court_v1.json"
const NAME := "Lemon Court"
const VERSION := 1
const MAX_BYTES := 1000000


## `round`: see round.gd; `seats`: who sits at that table; `work`: the table with the player's unfinished
## turn, or []; `who`: who is invited to the next round; `dealt` moves the seat
## that begins; `seen`: the results of a finished round have been shown; `fresh`: tiles laid since the last turn.
static func defaults() -> Dictionary:
	return {"round": {}, "seats": [], "work": [], "who": ["hen"], "first": 30, "look_twice": true, "by_number": false,
		"played": 0, "won": 0, "points": 0, "dealt": 0, "seen": false, "fresh": [], "reduced_motion": false, "look": "auto", "lang": ""}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## One to three different players, in the order of seat.gd.
static func _company(v: Variant) -> Array:
	return Seat.WHO.filter(func(w: String) -> bool: return v is Array and w in v)


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	if not _company(raw.get("who")).is_empty():
		out["who"] = _company(raw["who"])
	var r = Round.from_dict(raw.get("round"))
	if r != null and _company(raw.get("seats")).size() == r.seats - 1:
		out["round"] = r.to_dict()
		out["seats"] = _company(raw["seats"])
		out["work"] = unfinished(raw.get("work"), r).get("work", [])
		out["seen"] = bool_of(raw.get("seen"), false)
		if raw.get("fresh") is Array:
			for v in raw["fresh"]:
				var id := _whole(v, 0, Tiles.COUNT - 1, -1)
				if id >= 0 and not id in out["fresh"] and r.table.any(func(g: Array) -> bool: return id in g):
					out["fresh"].append(id)
	out["first"] = 0 if _whole(raw.get("first"), 0, 30, 30) == 0 else 30
	out["look_twice"] = bool_of(raw.get("look_twice"), true)
	out["by_number"] = bool_of(raw.get("by_number"), false)
	out["played"] = _whole(raw.get("played"), 0, 9999999, 0)
	out["won"] = mini(_whole(raw.get("won"), 0, 9999999, 0), out["played"])
	out["points"] = _whole(raw.get("points"), -99999999, 99999999, 0)
	out["dealt"] = _whole(raw.get("dealt"), 0, 9999999, 0)
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	return out


## The player's unfinished turn: {"work", "mine"}, or {} when it does not fit the round.
static func unfinished(raw: Variant, r) -> Dictionary:
	if not raw is Array or (raw as Array).is_empty() or r.turn != 0 or r.is_over():
		return {}
	var on := {}
	for g in r.table:
		for id in g:
			on[id] = true
	var seen := {}
	var work: Array = []
	for g in raw:
		if not g is Array or (g as Array).is_empty():
			return {}
		var group: Array = []
		for v in g:
			var id := _whole(v, 0, Tiles.COUNT - 1, -1)
			if seen.has(id) or not (on.has(id) or id in r.hands[0]):
				return {}
			seen[id] = true
			group.append(id)
		work.append(group)
	for id in on:
		if not seen.has(id):
			return {}
	return {"work": work, "mine": r.hands[0].filter(func(id: int) -> bool: return not seen.has(id))}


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


## {} when the text is not a Lemon Court backup, so nothing is replaced by mistake.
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
