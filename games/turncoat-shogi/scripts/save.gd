extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup.
## A game and a knot are stored as their move lists (rules.gd and problems.gd rebuild the board from
## them). Every field is checked; anything wrong falls back to its default, and unreadable data
## loads as a fresh game.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Problems = preload("res://scripts/problems.gd")

const PATH := "user://turncoat_shogi_v1.json"
const NAME := "Turncoat Shogi"
const VERSION := 1
const MAX_BYTES := 200000
const MAX_STEPS := 500
const FACES := ["pictures", "letters", "japanese"]


static func defaults() -> Dictionary:
	return {"level": "gentle", "two": false, "small": true, "head": 0, "me": 0, "game_no": 1,
		"log": [], "mode": "position", "pos": 0, "pos_log": [], "solved": [], "recorded": false,
		"face": "pictures", "stitches": true, "reduced_motion": false, "look": "auto", "lang": "",
		"finished": 0, "two_played": 0, "records": {}}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## A list of whole move numbers; [] if it is not one, or is longer than `limit`.
static func _moves(raw: Variant, limit: int) -> Array:
	var out: Array = []
	if not raw is Array or (raw as Array).size() > limit:
		return out
	for v in raw:
		var m := _whole(v, 0, 1 << 20, -1)
		if m < 0:
			return []
		out.append(m)
	return out


## Every field checked; anything wrong falls back to its default.
static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["level"] = _pick(raw.get("level"), AI.LEVELS, "gentle")
	out["head"] = _whole(raw.get("head"), 0, 3, 0)
	out["me"] = 0
	out["game_no"] = _whole(raw.get("game_no"), 1, 9999999, 1)
	out["finished"] = _whole(raw.get("finished"), 0, 9999999, 0)
	out["two_played"] = _whole(raw.get("two_played"), 0, 9999999, 0)
	for k in ["two", "small", "stitches", "reduced_motion", "recorded"]:
		out[k] = raw.get(k) is bool and raw[k]
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["face"] = _pick(raw.get("face"), FACES, "pictures")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	out["mode"] = "game" if raw.get("mode") == "game" else "position"
	out["log"] = _game_log(out, raw.get("log"))
	var total: int = Problems.count()
	out["pos"] = _whole(raw.get("pos"), 0, maxi(total - 1, 0), 0)
	out["solved"] = _solved(raw.get("solved"), total)
	out["pos_log"] = _position_log(out["pos"], raw.get("pos_log"))
	out["records"] = _records(raw.get("records"))
	return out


## The game's moves, kept only if they are legal from the start with its table and head start.
static func _game_log(out: Dictionary, raw: Variant) -> Array:
	var moves := _moves(raw, MAX_STEPS)
	var game: Dictionary = R.replay(5 if out["small"] else 9, out["head"], moves) if not moves.is_empty() else {}
	if moves.is_empty() or game.is_empty():
		out["recorded"] = false
		return []
	out["recorded"] = out["recorded"] and str(game["over"]) != ""
	return moves


static func _solved(raw: Variant, total: int) -> Array:
	var out: Array = []
	if raw is Array:
		for v in raw:
			var n := _whole(v, 0, total - 1, -1)
			if n >= 0 and not n in out:
				out.append(n)
	out.sort()
	return out


## A knot's log is kept only if it is legal in that knot.
static func _position_log(i: int, raw: Variant) -> Array:
	var moves := _moves(raw, MAX_STEPS)
	if moves.is_empty():
		return []
	return moves if not Problems.replay(i, moves).is_empty() else []


static func _records(raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for level in AI.LEVELS:
		var r: Variant = raw.get(level)
		if r is Dictionary:
			var played := _whole(r.get("played"), 0, 9999999, 0)
			var won := _whole(r.get("won"), 0, played, 0)
			out[level] = {"played": played, "won": won, "drawn": _whole(r.get("drawn"), 0, played - won, 0)}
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


## {} when the text is not a Turncoat Shogi backup, so nothing is replaced by mistake.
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
