extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup. An unfinished
## game is stored as sim.gd packs it, in the middle of a rally if need be. Every field is checked;
## anything wrong falls back to its default, and unreadable data loads as a fresh start.

const Sim = preload("res://scripts/sim.gd")
const Pier = preload("res://scripts/pier.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://puffin_pier_v1.json"
const NAME := "Puffin Pier"
const VERSION := 1
const MAX_BYTES := 1000000


const PACES := ["calm", "middle", "brisk"]
const TO_WIN := [3, 5, 7]


## `won` holds the best margin at each table with a lamp, by its number as text; `open` the unfinished
## games, "one12" against the bird of table 12 and "two12" for two people at that table.
static func defaults() -> Dictionary:
	return {"table": 0, "two": false, "won": {}, "open": {}, "finished": 0, "pace": "middle", "to_win": 5,
		"help_near": 0, "help_far": 0, "reduced_motion": false, "look": "auto", "lang": ""}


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
	out["table"] = _whole(raw.get("table"), 0, Pier.count() - 1, 0)
	out["two"] = raw.get("two") is bool and raw["two"]
	out["finished"] = _whole(raw.get("finished"), 0, 9999999, 0)
	out["pace"] = _pick(raw.get("pace"), PACES, "middle")
	out["to_win"] = _whole(raw.get("to_win"), 3, 7, 5)
	if not out["to_win"] in TO_WIN:
		out["to_win"] = 5
	out["help_near"] = _whole(raw.get("help_near"), 0, 2, 0)
	out["help_far"] = _whole(raw.get("help_far"), 0, 2, 0)
	out["reduced_motion"] = raw.get("reduced_motion") is bool and raw["reduced_motion"]
	out["look"] = _pick(raw.get("look"), Palette.LOOKS, "auto")
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	var won: Variant = raw.get("won")
	var open: Variant = raw.get("open")
	for i in Pier.count():
		if won is Dictionary:
			var margin := _whole(won.get(str(i)), 1, 7, 0)
			if margin > 0:
				out["won"][str(i)] = margin
		for who in ["one", "two"]:
			if open is Dictionary:
				var game := _game(i, open.get(who + str(i)))
				if not game.is_empty():
					out["open"][who + str(i)] = game
	return out


## An unfinished game, as sim.gd understands it; {} when it does not.
static func _game(i: int, raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var sim := Sim.new()
	sim.setup(Pier.layout(i), 230.0)
	return sim.pack() if sim.unpack(raw, 6) else {}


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


## {} when the text is not a Puffin Pier backup, so nothing is replaced by mistake.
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
