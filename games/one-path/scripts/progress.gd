extends RefCounted
## Progress on this device: the open board, its path, the paths of unfinished boards ("kept") and,
## from version 1.0, how far the first 190 boards had been opened ("unlocked"). Saves of 1.0 load
## with everything done in them. Bad parts of a file are dropped, never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const VERSION := 1
const FILE_PATH := "user://one_path_v1.json"
const OLD_COUNT := 190


static func fresh() -> Dictionary:
	return _open(Boards.START)


static func _open(index: int) -> Dictionary:
	return {"version": VERSION, "level": index, "unlocked": 1, "path": [], "kept": {}}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and floorf(number) == number and number >= low and number <= high


## `last` is the highest board allowed: today's boards have numbers of their own.
static func validated(raw: Variant, last: int = Boards.COUNT - 1) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not _whole(raw.get("version"), VERSION, VERSION):
		return fresh()
	var out := fresh()
	if _whole(raw.get("unlocked"), 1, OLD_COUNT):
		out["unlocked"] = int(raw["unlocked"])
	out["kept"] = _kept(raw.get("kept"))
	if _whole(raw.get("level"), 0, last):
		out["level"] = int(raw["level"])
		if Rules.valid_path(Boards.make(out["level"]), raw.get("path")):
			out["path"] = _whole_numbers(raw["path"])
			if out["path"].is_empty() and Rules.valid_path(Boards.make(out["level"]), raw.get("cleared")):
				out["cleared"] = _whole_numbers(raw["cleared"])
	return out


static func _whole_numbers(raw: Array) -> Array:
	return raw.map(func(v: Variant) -> int: return int(v))


static func _kept(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for key in raw:
		if not str(key).is_valid_int():
			continue
		var index := int(str(key))
		if index >= 0 and index < Boards.COUNT and Rules.valid_path(Boards.make(index), raw[key]):
			out[str(index)] = _whole_numbers(raw[key])
	return out


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(FILE_PATH)) != OK:
		return fresh()
	return validated(json.data)


## `cleared` is the path that "Start again" took away: Undo brings it back after a restart too.
static func with_cleared(state: Dictionary, cleared: Array) -> Dictionary:
	var out := state.duplicate()
	out.erase("cleared")
	return out if cleared.is_empty() or not state["path"].is_empty() else out.merged({"cleared": cleared})


static func save(state: Dictionary) -> bool:
	return SafeFile.write_text(FILE_PATH, JSON.stringify(state))


## The state with another board open. The board one leaves keeps its path unless it is empty or
## finished; the board one opens gets its own back.
static func with_level(state: Dictionary, index: int) -> Dictionary:
	var here := int(state["level"])
	var kept: Dictionary = state["kept"].duplicate()
	kept.erase(str(here))
	if not state["path"].is_empty() and not Rules.complete(Boards.make(here), state["path"]):
		kept[str(here)] = state["path"].duplicate()
	var next := clampi(index, 0, Boards.COUNT - 1)
	var path: Array = kept.get(str(next), [])
	kept.erase(str(next))
	return state.merged({"level": next, "path": path.duplicate(), "kept": kept}, true)


## The same state with another path on the open board.
static func with_path(state: Dictionary, path: Array) -> Dictionary:
	return state.merged({"path": path.duplicate()}, true)


## A state for today's board; it never touches the books.
static func daily_state(index: int) -> Dictionary:
	return _open(index)


## Done on this device, or passed in version 1.0, where a board opened when the one before was done.
static func is_done(state: Dictionary, index: int) -> bool:
	if index < OLD_COUNT and index + 1 < int(state["unlocked"]):
		return true
	Milestones.solved_count()
	return Milestones._solved.has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	return not state["path"].is_empty() if index == int(state["level"]) else state["kept"].has(str(index))


static func done_in_book(state: Dictionary, book: int) -> int:
	var first := Boards.first_of(book)
	return range(first, first + Boards.size_of(book)).filter(func(i: int) -> bool: return is_done(state, i)).size()


## The board to continue with in a book: the first after `index` that is not done, going round once;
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
