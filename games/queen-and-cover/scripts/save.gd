extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The board is saved after every
## stroke, and before one with the stroke itself. Every field is checked; anything wrong falls back to its default.

const Table = preload("res://scripts/table.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://queen_and_cover_v1.json"
const NAME := "Queen & Cover"
const VERSION := 1
const MAX_BYTES := 1000000
const MANY := 99999999
const TARGETS := [1, 12, 25]  # points that end a match; every board gives at least one
const RIVALS := ["nilu", "homi", "tara"]
const WHO := ["nilu", "homi", "tara", "two", "alone"]
const GUIDES := ["long", "short", "none"]


## `board`: see table.gd; `shot`: a stroke that was under way, [place, angle, strength]; `back`: boards before the last
## strokes, with the line that was played; `who` is played against, `next_who` in the next match, the same for `target`;
## `points` of both sides; `laid`: boards of this match; `counted`: the board has been added up; `power`: the strength as
## it was left; `record`: for each regular matches won and played; `best`: fewest strokes alone, 0 for none.
static func defaults() -> Dictionary:
	return {"board": {}, "shot": [], "back": [], "who": "nilu", "next_who": "nilu", "target": 1, "next_target": 1, "points": [0, 0], "laid": 0,
		"counted": false, "power": 0.85, "guide": "long", "record": {"nilu": [0, 0], "homi": [0, 0], "tara": [0, 0]}, "best": 0, "boards": 0,
		"reduced_motion": false, "look": "auto", "lang": ""}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _share(v: Variant, lo: float, hi: float, fallback: float) -> float:
	return float(v) if (v is int or v is float) and is_finite(float(v)) and float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## A row of `n` counts, or zeros when one of them is not a count.
static func _counts(v: Variant, n: int, hi: int = MANY) -> Array:
	var out: Array = []
	var good: bool = v is Array and v.size() == n
	for i in n:
		out.append(_whole(v[i], 0, hi, -1) if good else -1)
	if -1 in out:
		out.fill(0)
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	for k in ["target", "next_target"]:
		var n := _whole(raw.get(k), 1, 99, 1)
		out[k] = n if n in TARGETS else 1
	for k in ["who", "next_who"]:
		out[k] = _pick(raw.get(k), WHO, "nilu")
	out["guide"] = _pick(raw.get("guide"), GUIDES, "long")
	out["power"] = exact(_share(raw.get("power"), 0.0, 1.0, 0.85))
	out["best"] = _whole(raw.get("best"), 0, 99999, 0)
	out["boards"] = _whole(raw.get("boards"), 0, MANY, 0)
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	for r in RIVALS:
		var row := _counts(raw["record"].get(r) if raw.get("record") is Dictionary else null, 2)
		out["record"][r] = [mini(row[0], row[1]), row[1]]
	_clean_board(raw, out)
	return out


## The match under way: it is kept whole or not at all.
static func _clean_board(raw: Dictionary, out: Dictionary) -> void:
	var t = Table.from_dict(raw.get("board"))
	var points := _counts(raw.get("points"), 2, 99)
	var counted: bool = t != null and t.over and bool_of(raw.get("counted"), false)
	if t == null or t.solo != (out["who"] == "alone") or (not counted and points.max() >= out["target"]) or (t.solo and points != [0, 0]):
		return
	out["board"] = t.to_dict()
	out["points"] = points
	out["counted"] = counted
	out["laid"] = _whole(raw.get("laid"), 1, MANY, 1)
	if not t.over:
		out["shot"] = _shot(raw.get("shot"))
	if raw.get("back") is Array:
		for b in raw["back"].slice(-12):
			var was := _before(b, t.solo)
			if was.is_empty():
				out["back"] = []
				return
			out["back"].append(was)


## Numbers of a stroke are kept to seven places, so that one that was saved is the same stroke to the last bit.
static func exact(v: float) -> float:
	return snappedf(v, 0.0000001)


static func _shot(v: Variant) -> Array:
	if not v is Array or v.size() != 3:
		return []
	var out := [_share(v[0], 0.0, 74.0, -1.0), _share(v[1], -7.0, 7.0, INF), _share(v[2], 0.0, 1.0, -1.0)]
	return [] if out[0] < 0.0 or out[1] == INF or out[2] < 0.0 else out.map(exact)


## A board that can be gone back to. The tracks are not saved.
static func _before(v: Variant, solo: bool) -> Dictionary:
	if not v is Dictionary:
		return {}
	var t = Table.from_dict(v.get("board"))
	var s := _shot([v.get("x"), v.get("angle"), v.get("power")])
	if t == null or t.over or t.solo != solo or s.is_empty():
		return {}
	return {"board": t.to_dict(), "x": s[0], "angle": s[1], "power": s[2]}


## What is written: everything but the tracks.
static func plain(data: Dictionary) -> Dictionary:
	var out := data.duplicate()
	out["back"] = data["back"].map(func(b: Dictionary) -> Dictionary: return {"board": b["board"], "x": b["x"], "angle": b["angle"], "power": b["power"]})
	return out


static func _is_version(v: Variant) -> bool:
	return (v is int or v is float) and float(v) == float(VERSION)


static func write(data: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"version": VERSION, "state": plain(data)}, "", true, true))
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return defaults()
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return defaults()
	var text := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary or not _is_version(json.data.get("version")):
		_keep_aside()
		return defaults()
	return clean(json.data.get("state"))


## A file that cannot be read is kept next to the new one instead of being written over.
static func _keep_aside() -> void:
	DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PATH + ".damaged"))


## The backup is plain JSON a person can read, with the sound and display settings.
static func backup(data: Dictionary) -> String:
	return JSON.stringify({"game": NAME, "version": VERSION, "state": plain(data),
		"display": {"sound": Feedback.sound_on, "vibration": Feedback.haptics_on,
			"larger_text": Display.large_text, "high_contrast": Display.high_contrast}}, " ", true, true)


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


## {} when the text is not a backup of this game, so nothing is replaced by mistake.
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
