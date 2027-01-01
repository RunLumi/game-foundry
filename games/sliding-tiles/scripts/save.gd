extends RefCounted
## Saved progress for Sliding Tiles 1.1. One versioned file; every part is checked on the way in, and a bad
## part is dropped alone while the rest is kept. Version 1.0 files are migrated when no version 2 file exists
## and are never changed or removed. Nothing here touches the scene tree.

const SafeFile = preload("res://scripts/safe_file.gd")
const Trays = preload("res://scripts/trays.gd")
const Rules = preload("res://scripts/rules.gd")
const Daily = preload("res://scripts/daily.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Display = preload("res://scripts/display.gd")
const Feedback = preload("res://scripts/feedback.gd")

const PATH := "user://sliding_tiles_v2.json"
const OLD_PATH := "user://sliding_tiles_v1.json"
const MILESTONES_PATH := "user://milestones.json"
const OLD_DAY_PATH := "user://daily_board.json"
const BEST_PATH := "user://best_moves.json"
const SETTINGS_PATH := "user://settings.json"
const GAME := "Sliding Tiles"
const VERSION := 2
const MAX_TEXT := 8000000  # the fullest backup, 540 boards with 400 steps back each, has 3 million
const MOST_BACK := 400
const MANY := 99999999
const FACES := ["numbers", "picture", "both"]
const OLD_COUNT := 180


## A new player's state: the first board, nothing begun, no day board.
static func defaults() -> Dictionary:
	return {"level": 0, "boards": {}, "done": {}, "best": {}, "earned": 0, "day": _day_defaults(),
		"face": "both", "reduced_motion": false, "lang": ""}


static func _day_defaults() -> Dictionary:
	return {"date": "", "entries": [], "moves": 0, "back": [], "open": false}


## Validates every part of a saved state and returns a complete new state. A bad part falls back alone.
static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	out["level"] = _whole(data.get("level"), 0, Trays.COUNT - 1, 0)
	out["boards"] = _clean_boards(data.get("boards"))
	out["done"] = _clean_done(data.get("done"))
	out["best"] = _clean_best(data.get("best"))
	out["earned"] = _whole(data.get("earned"), 0, MANY, 0)
	out["day"] = _clean_day(data.get("day"))
	out["face"] = _pick(data.get("face"), FACES, "both")
	out["reduced_motion"] = _flag(data.get("reduced_motion"), false)
	out["lang"] = _clean_lang(data.get("lang"))
	return out


static func _clean_boards(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	for key in data:
		var index := _index_of(key)
		var board := _clean_board(index, data[key]) if index >= 0 else {}
		if not board.is_empty():
			out[str(index)] = board
	return out


## One begun board, or {} when its entries are not a solvable position of that board.
static func _clean_board(index: int, raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = raw
	var board := Trays.make(index)
	var entries := _entries_of(board, data.get("entries"))
	if entries.is_empty():
		return {}
	var moves := _whole(data.get("moves"), 0, MANY, 0)
	var back := _clean_back(board, entries, data.get("back"))
	if entries == board["start"] and moves == 0 and back.is_empty():
		return {}
	return {"entries": entries, "moves": moves, "back": back}


## The entries as plain ints when they form a valid, solvable position of `board`; otherwise [].
static func _entries_of(board: Dictionary, raw: Variant) -> Array:
	var n: int = board["n"]
	if not Rules.valid(n, raw):
		return []
	var out := _ints(raw)
	return out if Rules.solvable(n, out, board["goal"]) else []


## The steps back (newest last, at most MOST_BACK) when every one can be undone from `entries`; otherwise [].
static func _clean_back(board: Dictionary, entries: Array, raw: Variant) -> Array:
	if typeof(raw) != TYPE_ARRAY:
		return []
	var cells: Array = []
	for value in raw:
		var cell := _whole(value, 0, entries.size() - 1, -1)
		if cell < 0:
			return []
		cells.append(cell)
	var kept := capped(cells)
	return kept if _replayable(board["n"], entries, kept) else []


## Keeps only the newest MOST_BACK steps. The oldest are dropped; the rest still replay from the current board.
static func capped(cells: Array) -> Array:
	return cells.slice(maxi(0, cells.size() - MOST_BACK))


## True when undoing every step of `back`, newest first, from `entries` is a legal slide each time.
static func _replayable(n: int, entries: Array, back: Array) -> bool:
	var at := entries
	for i in range(back.size() - 1, -1, -1):
		at = Rules.push(n, at, back[i])
		if at.is_empty():
			return false
	return true


static func _clean_done(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	for key in data:
		var index := _index_of(key)
		if index >= 0 and typeof(data[key]) == TYPE_BOOL and bool(data[key]):
			out[str(index)] = true
	return out


static func _clean_best(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	for key in data:
		var index := _index_of(key)
		var moves := _whole(data[key], 1, MANY, -1)
		if index >= 0 and moves > 0:
			out[str(index)] = moves
	return out


## The day board: its date must be a real calendar day, and its entries a solvable position of that day's board.
static func _clean_day(raw: Variant) -> Dictionary:
	var out := _day_defaults()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	if not _valid_date(data.get("date")):
		return out
	var date: String = data["date"]
	var board := Trays.day(date)
	var entries := _entries_of(board, data.get("entries"))
	out["date"] = date
	out["entries"] = entries
	if not entries.is_empty():
		out["moves"] = _whole(data.get("moves"), 0, MANY, 0)
		out["back"] = _clean_back(board, entries, data.get("back"))
	out["open"] = _flag(data.get("open"), false) and not entries.is_empty()
	return out


static func _valid_date(value: Variant) -> bool:
	if typeof(value) != TYPE_STRING:
		return false
	var text: String = value
	if text.length() != 10:
		return false
	var parts := text.split("-")
	if parts.size() != 3 or parts[0].length() != 4 or parts[1].length() != 2 or parts[2].length() != 2:
		return false
	if not (parts[0].is_valid_int() and parts[1].is_valid_int() and parts[2].is_valid_int()):
		return false
	var month := int(parts[1])
	var day := int(parts[2])
	return month >= 1 and month <= 12 and day >= 1 and day <= _days_in(int(parts[0]), month)


static func _days_in(year: int, month: int) -> int:
	if month == 2:
		return 29 if (year % 4 == 0 and year % 100 != 0) or year % 400 == 0 else 28
	return 30 if month in [4, 6, 9, 11] else 31


## The board index a key names, or -1 unless the key is the exact text of a board index.
static func _index_of(key: Variant) -> int:
	if typeof(key) != TYPE_STRING:
		return -1
	var text: String = key
	if not text.is_valid_int():
		return -1
	var index := int(text)
	return index if index >= 0 and index < Trays.COUNT and str(index) == text else -1


## `value` as a whole number within lo..hi, else `fallback`. 3.0 counts; NaN, infinity and out-of-range values do not.
static func _whole(value: Variant, lo: int, hi: int, fallback: int) -> int:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return fallback
	var number := float(value)
	if is_nan(number) or floorf(number) != number or number < lo or number > hi:
		return fallback
	return int(number)


static func _flag(value: Variant, fallback: bool) -> bool:
	return bool(value) if typeof(value) == TYPE_BOOL else fallback


static func _pick(value: Variant, allowed: Array, fallback: String) -> String:
	return str(value) if typeof(value) == TYPE_STRING and str(value) in allowed else fallback


static func _clean_lang(value: Variant) -> String:
	if typeof(value) != TYPE_STRING:
		return ""
	var text: String = value
	return text if text.length() <= 16 else ""


## Plain ints from an array of numbers; anything that is not an array gives [].
static func _ints(values: Variant) -> Array:
	var out: Array = []
	if typeof(values) == TYPE_ARRAY:
		for value in values:
			out.append(int(value))
	return out


## Writes the state as version 2, flat beside "version". False, with a warning, when it could not be written.
static func write(state: Dictionary) -> bool:
	var saved := {"version": VERSION}
	for key in state:
		if key != "version":
			saved[key] = state[key]
	var ok := SafeFile.write_text(PATH, JSON.stringify(saved))
	if not ok:
		push_warning("Sliding Tiles progress could not be saved.")
	return ok


## The saved state, validated. With no version 2 file the version 1.0 files are migrated. An unreadable
## version 2 file is moved aside to *.damaged, then the migration (or a new start) is used.
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return migrate()
	var data := _saved_dict(_read_text(PATH))
	if data.is_empty():
		_keep_aside()
		return migrate()
	data.erase("version")
	return clean(data)


## The parsed object of a version 2 file, or {} when the text is not one.
static func _saved_dict(text: String) -> Dictionary:
	var json := JSON.new()
	if text.is_empty() or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = json.data
	return data if _whole(data.get("version"), VERSION, VERSION, -1) == VERSION else {}


## The whole text of a file, or "" when it is missing, too long or cannot be opened.
static func _read_text(path: String) -> String:
	if not FileAccess.file_exists(path):
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() > MAX_TEXT:
		return ""
	return file.get_as_text()


## A JSON object from a file, or {} when it is missing, broken or not an object.
static func _json_dict(path: String) -> Dictionary:
	var json := JSON.new()
	var text := _read_text(path)
	if text.is_empty() or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	return json.data


## Moves an unreadable version 2 file aside so that it is never written over.
static func _keep_aside() -> void:
	var from := ProjectSettings.globalize_path(PATH)
	if DirAccess.rename_absolute(from, from + ".damaged") != OK:
		push_warning("Unreadable Sliding Tiles progress could not be moved aside.")


## The state from the version 1.0 files. Each old file is optional: a missing or broken one contributes
## nothing and stays where it is. Nothing is written here; the caller saves the result when it chooses.
static func migrate() -> Dictionary:
	var state := defaults()
	var old := _json_dict(OLD_PATH)
	if _whole(old.get("version"), 1, 1, -1) == 1:
		_from_version_one(state, old)
	_from_old_day(state)
	var solved := _solved_keys()
	for key in solved:
		var index := _index_of(key)
		if index >= 0:
			state["done"][str(index)] = true
	state["best"] = _old_best()
	state["reduced_motion"] = _flag(_json_dict(SETTINGS_PATH).get("reduced_motion"), false)
	state["earned"] = maxi(solved.size(), state["done"].size())
	return clean(state)


## Version 1.0: the level, its open board, and every board before the unlocked one as done.
static func _from_version_one(state: Dictionary, old: Dictionary) -> void:
	var level := _whole(old.get("level"), 0, OLD_COUNT - 1, -1)
	var unlocked := _whole(old.get("unlocked"), 1, OLD_COUNT, -1)
	if level < 0 or unlocked < 1:
		return
	state["level"] = level
	state["face"] = "numbers"  # what the player knows
	for index in range(unlocked - 1):
		state["done"][str(index)] = true
	state["boards"][str(level)] = {"entries": old.get("entries"), "moves": 0, "back": []}


## The day board of 1.0 was one of its 180 boards: its tiles stay on that board, unless it is open already.
static func _from_old_day(state: Dictionary) -> void:
	var open: Variant = _json_dict(OLD_DAY_PATH).get("state")
	if typeof(open) != TYPE_DICTIONARY:
		return
	var index := _whole(open.get("level"), 0, OLD_COUNT - 1, -1)
	if index >= 0 and not state["boards"].has(str(index)):
		state["boards"][str(index)] = {"entries": open.get("entries"), "moves": 0, "back": []}


## The distinct keys of the old milestones file. Boards solved before 1.1 are listed there by index.
static func _solved_keys() -> Array:
	var keys := {}
	var raw: Variant = _json_dict(MILESTONES_PATH).get("solved")
	if typeof(raw) == TYPE_ARRAY:
		for key in raw:
			if typeof(key) == TYPE_STRING:
				keys[key] = true
	return keys.keys()


## Version 1.0 personal bests for boards 0 to 179, under the same keys. clean() checks the values.
static func _old_best() -> Dictionary:
	var out := {}
	var raw := _json_dict(BEST_PATH)
	for key in raw:
		var index := _index_of(key)
		if index >= 0 and index < OLD_COUNT:
			out[str(index)] = raw[key]
	return out


## The board as it stands: what was kept, or the start of that board when nothing was kept.
static func board(state: Dictionary, index: int) -> Dictionary:
	var boards: Dictionary = state.get("boards", {})
	var kept: Dictionary = boards.get(str(index), {})
	if kept.is_empty():
		return {"entries": _ints(Trays.make(index)["start"]), "moves": 0, "back": []}
	return {"entries": _ints(kept["entries"]), "moves": kept["moves"], "back": _ints(kept["back"])}


## A new state with one board's part replaced. A board back at its start with no moves is forgotten.
static func with_board(state: Dictionary, index: int, part: Dictionary) -> Dictionary:
	var boards: Dictionary = state["boards"].duplicate()
	if part["entries"] == Trays.make(index)["start"] and int(part["moves"]) == 0 and part["back"].is_empty():
		boards.erase(str(index))
	else:
		boards[str(index)] = {"entries": part["entries"].duplicate(), "moves": mini(int(part["moves"]), MANY), "back": capped(part["back"])}
	return state.merged({"boards": boards}, true)


## The state when the open board is left for another: a finished board is put away. A begun one keeps
## its tiles and all its steps back.
static func leave(state: Dictionary, index: int) -> Dictionary:
	var kept: Dictionary = state["boards"].get(str(index), {})
	if kept.is_empty() or not Rules.complete(kept["entries"], Trays.make(index)["goal"]):
		return state
	var boards: Dictionary = state["boards"].duplicate()
	boards.erase(str(index))
	return state.merged({"boards": boards}, true)


## Marks a board done. A `fresh` solve (every slide counted, no hint) may lower its best.
static func with_done(state: Dictionary, index: int, moves: int, fresh: bool) -> Dictionary:
	var done: Dictionary = state["done"].merged({str(index): true})
	var best: Dictionary = state["best"].duplicate()
	var old := int(best.get(str(index), 0))
	if fresh and moves >= 1 and (old == 0 or moves < old):
		best[str(index)] = mini(moves, MANY)
	return state.merged({"done": done, "best": best}, true)


## The next board after `index` in its book that is not done, going round the book. -1 when the book is finished.
static func next_open(state: Dictionary, index: int) -> int:
	var book: int = Trays.book_of(index)
	var first: int = Trays.FIRST[book]
	var length: int = Trays.LENGTH[book]
	var done: Dictionary = state.get("done", {})
	for step in range(1, length + 1):
		var candidate := first + posmod(index - first + step, length)
		if not done.has(str(candidate)):
			return candidate
	return -1


## How many boards of `book` are done.
static func done_in(state: Dictionary, book: int) -> int:
	var done: Dictionary = state.get("done", {})
	var first: int = Trays.FIRST[book]
	var count := 0
	for index in range(first, first + Trays.LENGTH[book]):
		if done.has(str(index)):
			count += 1
	return count


## A readable JSON copy of the state and of today's daily record ({} when there is none).
static func backup(state: Dictionary) -> String:
	Feedback.load_settings()
	Display.load_settings()
	return JSON.stringify({"game": GAME, "version": VERSION, "state": state,
		"days": _json_dict(Daily.PATH), "hints": _json_dict(HintLog.PATH),
		"settings": {"larger_text": Display.large_text, "high_contrast": Display.high_contrast,
			"sound": Feedback.sound_on, "vibration": Feedback.haptics_on}}, "  ")


## The state and daily record from a backup text, or {} for anything that is not this game's backup.
static func restore(text: String) -> Dictionary:
	if text.length() > MAX_TEXT:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = json.data
	if data.get("game") != GAME or _whole(data.get("version"), VERSION, VERSION, -1) != VERSION:
		return {}
	if typeof(data.get("state")) != TYPE_DICTIONARY:
		return {}
	var out := {"state": clean(data["state"])}
	for name in ["days", "hints", "settings"]:
		out[name] = data[name] if typeof(data.get(name)) == TYPE_DICTIONARY else {}
	return out


## Puts a backup's solved days in place. daily.gd checks them when it reads them again.
static func write_days(days: Dictionary) -> void:
	if days.is_empty():
		return
	if not SafeFile.write_text(Daily.PATH, JSON.stringify(days)):
		push_warning("The days of the Sliding Tiles backup could not be saved.")
	Daily._loaded = false


## The sound and display settings and the hint counts of a backup. What it does not name stays.
static func write_settings(found: Dictionary) -> void:
	var settings: Dictionary = found["settings"]
	for pair in [["larger_text", Display.set_large_text], ["high_contrast", Display.set_high_contrast],
			["sound", Feedback.set_sound], ["vibration", Feedback.set_haptics]]:
		if typeof(settings.get(pair[0])) == TYPE_BOOL:
			pair[1].call(settings[pair[0]])
	if not found["hints"].is_empty() and not SafeFile.write_text(HintLog.PATH, JSON.stringify(found["hints"])):
		push_warning("The hint counts of the Sliding Tiles backup could not be saved.")
	HintLog._loaded = false


## The state with boards that another file knows as solved.
static func with_solved(state: Dictionary, keys: Array) -> Dictionary:
	var done: Dictionary = state["done"].duplicate()
	for key in keys:
		if _index_of(key) >= 0:
			done[key] = true
	return state.merged({"done": done}, true)
