extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The hand is saved after every
## play. Every field is checked; anything wrong falls back to its default.

const Deal = preload("res://scripts/deal.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://rooftop_two_v1.json"
const NAME := "Rooftop Two"
const VERSION := 1
const MAX_BYTES := 200000
const MANY := 99999999
const TARGETS := [15, 30, 60]
const LEVELS := ["easy", "steady", "sharp"]
const RULES := ["hk", "manila"]


## `hand`: see deal.gd; `target`: the match ends when somebody has that many points, `next_target`: in the next one;
## `totals`: points so far by seat, fewest wins; `counted`: the hand as dealt has been added up; `chairs`: the
## player's points in this deal with each hand of it, -1 when not tried; `dealt`, `first`: see logged();
## `played` and `won`: matches.
static func defaults() -> Dictionary:
	return {"hand": {}, "target": 30, "next_target": 30, "totals": [0, 0, 0, 0], "counted": false, "chairs": [-1, -1, -1, -1], "level": "steady", "rules": "hk",
		"locks": false, "four_colors": false, "played": 0, "won": 0, "reduced_motion": false, "look": "auto", "lang": "", "dealt": [0, 0, 0, 0, 0, 0, 0], "first": [0, 0]}


## `dealt` counts every deal made by chance: [deals, twos dealt to the player, and to the other three, aces to the
## player, and to the others, fours of a kind to the player, and to the others].
static func logged(before: Array, g) -> Array:
	var out := before.duplicate()
	out[0] += 1
	for s in 4:
		var at := 0 if s == 0 else 1
		var of := {}
		for c in g.dealt[s]:
			of[c >> 2] = of.get(c >> 2, 0) + 1
		out[1 + at] += of.get(12, 0)
		out[3 + at] += of.get(11, 0)
		out[5 + at] += of.values().count(4)
	return out


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


static func _pick(v: Variant, allowed: Array, fallback: String) -> String:
	return str(v) if v is String and str(v) in allowed else fallback


## A row of `n` counts, or zeros when one of them is not a count.
static func _counts(v: Variant, n: int, lo: int = 0) -> Array:
	var out: Array = []
	var good: bool = v is Array and v.size() == n
	for i in n:
		out.append(_whole(v[i], lo, MANY, MANY + 1) if good else MANY + 1)
	if MANY + 1 in out:
		out.fill(0)
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	for k in ["target", "next_target"]:
		var n := _whole(raw.get(k), 1, 99, 30)
		out[k] = n if n in TARGETS else 30
	var g = Deal.from_dict(raw.get("hand"))
	var totals := _counts(raw.get("totals"), 4)
	var counted: bool = g != null and (g.is_over() or g.chair > 0) and bool_of(raw.get("counted"), false)
	# A match that is over waits for its result to be seen; otherwise nobody has reached the target yet.
	if g != null and (counted or g.chair == 0 and totals.max() < out["target"]):
		out["hand"] = g.to_dict()
		out["totals"] = totals
		out["counted"] = counted
		if counted:
			out["chairs"] = _counts(raw.get("chairs"), 4, -1)
			if out["chairs"][0] < 0 or out["chairs"].max() > 39:
				out["chairs"] = [0, -1, -1, -1]
	for k in ["locks", "four_colors", "reduced_motion"]:
		out[k] = bool_of(raw.get(k), out[k])
	out["level"] = _pick(raw.get("level"), LEVELS, "steady")
	out["rules"] = _pick(raw.get("rules"), RULES, "hk")
	out["played"] = _whole(raw.get("played"), 0, 9999999, 0)
	out["won"] = mini(_whole(raw.get("won"), 0, 9999999, 0), out["played"])
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	out["dealt"] = _counts(raw.get("dealt"), 7)
	out["first"] = _counts(raw.get("first"), 2)
	out["first"][0] = mini(out["first"][0], out["first"][1])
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
