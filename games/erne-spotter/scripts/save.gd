extends RefCounted
## The notebook on disk: finished corners, each word's record and the corner in progress.
## Writes go to a second file first, so a full phone keeps the old notebook.

const Spotter = preload("res://scripts/spotter.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const PATH := "user://notebook.json"
const DAMAGED := "user://notebook.damaged.json"
const BEFORE_RESTORE := "user://notebook.before-restore.json"
const KIND := "erne-spotter-notebook"
const LOOKS := ["day", "night"]
const MAX_CORNER := 1000000


static func fresh() -> Dictionary:
	return {"version": 1, "corner": 0, "records": {}, "board": {}, "lang": "", "look": "day",
		"reduced_motion": false, "finished": 0}


## Keeps only what has the right shape, so a damaged or hand-made file never breaks the game.
static func clean(raw: Variant) -> Dictionary:
	var out := fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	out["corner"] = _count(raw.get("corner"))
	out["finished"] = _count(raw.get("finished"))
	if typeof(raw.get("lang")) == TYPE_STRING:
		out["lang"] = raw["lang"]
	if LOOKS.has(raw.get("look")):
		out["look"] = raw["look"]
	if typeof(raw.get("reduced_motion")) == TYPE_BOOL:
		out["reduced_motion"] = raw["reduced_motion"]
	if typeof(raw.get("board")) == TYPE_DICTIONARY:
		out["board"] = raw["board"]
	var records: Variant = raw.get("records")
	if typeof(records) == TYPE_DICTIONARY:
		for word in records:
			var r: Variant = records[word]
			if typeof(word) != TYPE_STRING or not Words.has(word) or typeof(r) != TYPE_DICTIONARY:
				continue
			out["records"][word] = {"box": mini(_count(r.get("box")), Spotter.TOP), "due": _count(r.get("due")),
				"seen": _count(r.get("seen")), "clean": _count(r.get("clean"))}
	return out


static func _count(v: Variant) -> int:
	return clampi(int(v), 0, MAX_CORNER) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) else 0


static func read() -> Dictionary:
	for path in [PATH, PATH + ".tmp"]:
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) == OK and typeof(json.data) == TYPE_DICTIONARY:
			return clean(json.data)
	keep_copy(DAMAGED)  # a notebook that cannot be read is set aside, not written over
	return fresh()


## Sets the notebook file aside under another name, if there is one.
static func keep_copy(name: String) -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(name))


static func write(data: Dictionary) -> bool:
	var text := JSON.stringify(data)
	var file := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	if FileAccess.get_file_as_string(PATH + ".tmp") != text:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"),
		ProjectSettings.globalize_path(PATH)) == OK


## The whole notebook and the reading settings, as text the player can keep anywhere.
static func backup(data: Dictionary) -> String:
	Display.load_settings()
	Feedback.load_settings()
	return JSON.stringify({"kind": KIND, "notebook": data,
		"large_text": Display.large_text, "high_contrast": Display.high_contrast,
		"sound": Feedback.sound_on, "haptics": Feedback.haptics_on})


## The notebook inside a backup, or {} when the text is not one of ours.
static func restore(text: String) -> Dictionary:
	var json := JSON.new()
	if text.length() > 2000000 or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = json.data
	if d.get("kind") != KIND or typeof(d.get("notebook")) != TYPE_DICTIONARY:
		return {}
	var notebook: Dictionary = d["notebook"]
	# An empty or half notebook would wipe the words met: refused.
	if typeof(notebook.get("records")) != TYPE_DICTIONARY or typeof(notebook.get("corner")) not in [TYPE_INT, TYPE_FLOAT]:
		return {}
	return clean(notebook)


static func apply_settings(text: String) -> void:
	var d: Variant = JSON.parse_string(text)
	if typeof(d) != TYPE_DICTIONARY:
		return
	if typeof(d.get("large_text")) == TYPE_BOOL:
		Display.set_large_text(d["large_text"])
	if typeof(d.get("high_contrast")) == TYPE_BOOL:
		Display.set_high_contrast(d["high_contrast"])
	if typeof(d.get("sound")) == TYPE_BOOL:
		Feedback.set_sound(d["sound"])
	if typeof(d.get("haptics")) == TYPE_BOOL:
		Feedback.set_haptics(d["haptics"])


## The field notes as plain text: every word met, its clue and how well it is known.
static func notes_text(data: Dictionary, labels: Array) -> String:
	var lines: PackedStringArray = ["Erne Spotter"]
	var words: Array = data["records"].keys()
	words.sort()
	for w in words:
		var box := Spotter.level(data["records"], w)
		var label: String = labels[2] if box >= Spotter.KNOWN else (labels[1] if int(data["records"][w]["clean"]) > 0 else labels[0])
		lines.append("%s: %s (%s)" % [w, Words.clue(w), label])
	return "\n".join(lines)
