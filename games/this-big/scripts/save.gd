extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The game is saved
## after everything that is said. Every field is checked; anything wrong falls back to its default.

const Round = preload("res://scripts/round.gd")
const Seat = preload("res://scripts/seat.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://this_big_v1.json"
const NAME := "This Big"
const VERSION := 1
const MAX_BYTES := 200000
const MANY := 99999999


## `round`: see round.gd; `seats`: who sits at that table; `pick`: the claim being put together; `who`: who is
## invited to the next game; `wild` and `spot`: the rules of the next game; `likely`: the board shows how big a
## claim probably is; `seen`: the result of a finished game has been shown; `log`: see logged().
static func defaults() -> Dictionary:
	return {"round": {}, "seats": [], "pick": [1, 2], "who": ["maud", "rita"], "wild": true, "spot": true, "likely": true,
		"played": 0, "won": 0, "seen": false, "reduced_motion": false, "look": "auto", "lang": "", "log": _empty_log()}


## `mine` and `theirs`: how often each number lay under the player's mug and under the others' when mugs went up.
## `big`: for the player and each of the others, [claims, claims that were too big]. `doubts`, `exact`: the player's
## own calls, [made, right].
static func _empty_log() -> Dictionary:
	return {"mine": [0, 0, 0, 0, 0, 0], "theirs": [0, 0, 0, 0, 0, 0], "big": {"you": [0, 0], "maud": [0, 0], "olaf": [0, 0], "rita": [0, 0]}, "doubts": [0, 0], "exact": [0, 0]}


## The log book after the mugs of `r` have gone up.
static func logged(before: Dictionary, r, who: Array) -> Dictionary:
	var out := before.duplicate(true)
	for s in r.seats:
		for d in r.dice(s):
			out["mine" if s == 0 else "theirs"][d - 1] += 1
	for c in r.claims:
		var row: Array = out["big"]["you" if c[0] == 0 else who[c[0] - 1]]
		row[0] += 1
		row[1] += 1 if r.actual(c[2]) < c[1] else 0
	if r.result["caller"] == 0:
		var call_: Array = out["doubts" if r.result["kind"] == "doubt" else "exact"]
		call_[0] += 1
		call_[1] += 0 if 0 in r.result["losers"] else 1
	return out


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## One to three different players, in the order of seat.gd.
static func _company(v: Variant) -> Array:
	return Seat.WHO.filter(func(w: String) -> bool: return v is Array and w in v)


## A row of `n` counts, or zeros when one of them is not a count.
static func _counts(v: Variant, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append(_whole(v[i], 0, MANY, -1) if v is Array and v.size() == n else -1)
	if -1 in out:
		out.fill(0)
	return out


## [made, part of them]
static func _part(v: Variant) -> Array:
	var out := _counts(v, 2)
	return [out[0], mini(out[1], out[0])]


static func _clean_log(v: Variant) -> Dictionary:
	var out := _empty_log()
	if not v is Dictionary:
		return out
	for k in ["mine", "theirs"]:
		out[k] = _counts(v.get(k), 6)
	for k in ["doubts", "exact"]:
		out[k] = _part(v.get(k))
	for k in out["big"]:
		out["big"][k] = _part(v["big"].get(k) if v.get("big") is Dictionary else null)
	return out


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
		out["seen"] = r.is_over() and bool_of(raw.get("seen"), false)
		var p := _counts(raw.get("pick"), 2)
		if r.turn == 0 and r.may_claim(p[0], p[1]):
			out["pick"] = p
	for k in ["wild", "spot", "likely"]:
		out[k] = bool_of(raw.get(k), true)
	out["played"] = _whole(raw.get("played"), 0, 9999999, 0)
	out["won"] = mini(_whole(raw.get("won"), 0, 9999999, 0), out["played"])
	out["reduced_motion"] = bool_of(raw.get("reduced_motion"), false)
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	out["log"] = _clean_log(raw.get("log"))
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


## {} when the text is not a This Big backup, so nothing is replaced by mistake.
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
