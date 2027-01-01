extends RefCounted
## Progress on this device: the open board, its lines, the lines of unfinished boards ("kept") and how
## far the boards of version 1.0 had been opened ("unlocked"). A save of 1.0 (format 2) loads with
## everything done in it and the board that was open. Bad parts are dropped, never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const VERSION := 3
const FILE_PATH := "user://numberlink_paths_v2.json"
const OLD_COUNT := 110


static func fresh() -> Dictionary:
	return board_state(Boards.START)


## A state with one board open and nothing else known; today's board uses it too.
static func board_state(index: int) -> Dictionary:
	return {"version": VERSION, "level": index, "unlocked": 1, "lines": Rules.blank(Boards.make(index)), "kept": {}}


static func _whole(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and floorf(value) == value and value >= low and value <= high


## `last` is the highest board allowed: today's boards have numbers of their own.
static func validated(raw: Variant, last: int = Boards.COUNT - 1) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	if _whole(raw.get("version"), 2, 2):
		return _from_first_version(raw)
	if not _whole(raw.get("version"), VERSION, VERSION):
		return fresh()
	var out := board_state(int(raw["level"])) if _whole(raw.get("level"), 0, last) else fresh()
	if _whole(raw.get("unlocked"), 1, OLD_COUNT):
		out["unlocked"] = int(raw["unlocked"])
	out["kept"] = _kept(raw.get("kept"))
	var lines := Rules.checked(Boards.make(out["level"]), raw.get("lines"))
	if not lines.is_empty():
		out["lines"] = lines
	return out


static func _kept(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for key in raw:
		if str(key).is_valid_int() and int(str(key)) >= 0 and int(str(key)) < Boards.COUNT:
			var lines := Rules.checked(Boards.make(int(str(key))), raw[key])
			if not lines.is_empty():
				out[str(int(str(key)))] = lines
	return out


## Version 1.0 kept a number for each painted square: follow each from its stops while the way is plain.
static func _from_first_version(raw: Dictionary) -> Dictionary:
	var out := fresh()
	if _whole(raw.get("unlocked"), 1, OLD_COUNT):
		out["unlocked"] = int(raw["unlocked"])
	if not _whole(raw.get("level"), 0, OLD_COUNT - 1) or int(raw["level"]) == 0 and out["unlocked"] == 1:
		return out  # nothing was solved yet: begin with the new books
	out["level"] = int(raw["level"])
	var level := Boards.make(out["level"])
	out["lines"] = Rules.blank(level)
	var painted: Variant = raw.get("entries")
	if typeof(painted) != TYPE_ARRAY or painted.size() != int(level["w"]) * int(level["h"]):
		return out
	for k in level["stops"].size():
		for arm in 2:
			if Rules.is_joined(out["lines"][k]):
				continue
			var path: Array = out["lines"][k][arm]
			while true:
				var here: int = path[-1]
				var ways: Array = level["near"][here].filter(func(q: int) -> bool:
					return painted[q] is float and int(painted[q]) == k + 1 and not q in path)
				if ways.size() != 1 or ways[0] in out["lines"][k][1 - arm] and ways[0] != level["stops"][k][1 - arm]:
					break
				path = path + [ways[0]]
				if ways[0] == level["stops"][k][1 - arm]:
					break
			if path.size() > 1:
				out["lines"] = Rules.draw(level, out["lines"], k, arm, path)
	return out


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var json := JSON.new()
	return validated(json.data) if json.parse(FileAccess.get_file_as_string(FILE_PATH)) == OK else fresh()


static func save(state: Dictionary) -> bool:
	return SafeFile.write_text(FILE_PATH, JSON.stringify(state))


static func is_empty(state: Dictionary) -> bool:
	return state["lines"].all(func(l: Array) -> bool: return l[0].size() == 1 and l[1].size() == 1)


## The state with another board open. The board one leaves keeps its lines unless it is empty or
## finished; the board one opens gets its own back.
static func with_level(state: Dictionary, index: int) -> Dictionary:
	var here := int(state["level"])
	var kept: Dictionary = state["kept"].duplicate()
	kept.erase(str(here))
	if not is_empty(state) and not Rules.complete(Boards.make(here), state["lines"]):
		kept[str(here)] = state["lines"]
	var next := clampi(index, 0, Boards.COUNT - 1)
	var lines: Array = kept.get(str(next), Rules.blank(Boards.make(next)))
	kept.erase(str(next))
	return state.merged({"level": next, "lines": lines, "kept": kept}, true)


static func with_lines(state: Dictionary, lines: Array) -> Dictionary:
	return state.merged({"lines": lines}, true)


## Done on this device, or passed in version 1.0, where a board opened when the one before was done.
static func is_done(state: Dictionary, index: int) -> bool:
	if index < OLD_COUNT and index + 1 < int(state["unlocked"]):
		return true
	Milestones.solved_count()
	return Milestones._solved.has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	return not is_empty(state) if index == int(state["level"]) else state["kept"].has(str(index))


static func done_in_book(state: Dictionary, book: int) -> int:
	var first := Boards.first_of(book)
	return range(first, first + Boards.size_of(book)).filter(func(i: int) -> bool: return is_done(state, i)).size()


## The board to go on with in a book: the first after `index` that is not done, going round once;
## -1 when the whole book is done.
static func next_open(state: Dictionary, index: int) -> int:
	var book := Boards.book_of(index)
	var first := Boards.first_of(book)
	var count := Boards.size_of(book)
	for step in range(1, count + 1):
		var at := first + (index - first + step) % count
		if not is_done(state, at):
			return at
	return -1
