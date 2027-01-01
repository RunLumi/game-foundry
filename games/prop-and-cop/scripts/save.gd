extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. The hand is saved after every
## bid and every card. Every field is checked; anything wrong falls back to its default.

const Hand = preload("res://scripts/hand.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://prop_and_cop_v1.json"
const NAME := "Prop & Cop"
const VERSION := 1
const MAX_BYTES := 200000
const MANY := 99999999
const LENGTHS := [4, 8, 12]
const LEVELS := ["easy", "steady", "sharp"]


## `hand`: see hand.gd; `hand_no`: hands finished in this journey; `length`: hands in it, `next_length`: in the next
## one; `totals`: points so far by seat; `counted`: the hand on the table has been added up; `deals`, `bids`: see
## logged(); `played` and `won`: journeys.
static func defaults() -> Dictionary:
	return {"hand": {}, "hand_no": 0, "length": 8, "next_length": 8, "totals": [0, 0, 0, 0], "counted": false, "level": "steady", "stops": true,
		"four_colors": false, "played": 0, "won": 0, "reduced_motion": false, "look": "auto", "lang": "", "deals": [0, 0, 0, 0, 0], "bids": {"you": _no_bids(), "others": _no_bids()}}


## [said, made] for prop and cop, solo, misère, abundance, open misère and all thirteen.
static func _no_bids() -> Array:
	return [[0, 0], [0, 0], [0, 0], [0, 0], [0, 0], [0, 0]]


static func row_of(contract: int) -> int:
	return {Hand.COP: 0, Hand.SOLO: 1, Hand.MISERE: 2, Hand.ABUNDANCE: 3, Hand.ROYAL: 3, Hand.OPEN: 4, Hand.DECLARED: 5}.get(contract, -1)


## `deals` counts every deal, thrown in or not: [deals, cards of the turned-up suit dealt to the player, and to the
## other three, aces and kings dealt to the player, and to the other three].
static func dealt(before: Array, g) -> Array:
	var out := before.duplicate()
	out[0] += 1
	for s in 4:
		for c in g.dealt[s]:
			out[1 if s == 0 else 2] += 1 if Hand.suit(c) == Hand.suit(g.turned) else 0
			out[3 if s == 0 else 4] += 1 if Hand.rank(c) >= 11 else 0
	return out


static func logged(before: Dictionary, g) -> Dictionary:
	var out := before.duplicate(true)
	var row := row_of(g.contract)
	if row < 0:
		return out
	for s in [g.declarer, g.partner]:
		if s >= 0:
			var r: Array = out["you" if s == 0 else "others"][row]
			r[0] += 1
			r[1] += 1 if g.decided() == 1 else 0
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


static func _bids(v: Variant) -> Array:
	var out := _no_bids()
	if v is Array and v.size() == out.size():
		for i in out.size():
			var r := _counts(v[i], 2)
			out[i] = [r[0], mini(r[1], r[0])]
	return out


static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	for k in ["length", "next_length"]:
		var n := _whole(raw.get(k), 4, 12, 8)
		out[k] = n if n in LENGTHS else 8
	var totals := _counts(raw.get("totals"), 4, -MANY)
	var g = Hand.from_dict(raw.get("hand"))
	if g != null and totals.reduce(func(a: int, b: int) -> int: return a + b, 0) == 0:
		out["hand"] = g.to_dict()
		out["totals"] = totals
		out["counted"] = g.phase == "over" and bool_of(raw.get("counted"), false)
		out["hand_no"] = _whole(raw.get("hand_no"), 0, out["length"] - 1, 0)
	for k in ["stops", "four_colors", "reduced_motion"]:
		out[k] = bool_of(raw.get(k), out[k])
	out["level"] = _pick(raw.get("level"), LEVELS, "steady")
	out["played"] = _whole(raw.get("played"), 0, 9999999, 0)
	out["won"] = mini(_whole(raw.get("won"), 0, 9999999, 0), out["played"])
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	out["deals"] = _counts(raw.get("deals"), 5)
	if raw.get("bids") is Dictionary:
		for k in ["you", "others"]:
			out["bids"][k] = _bids(raw["bids"].get(k))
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
