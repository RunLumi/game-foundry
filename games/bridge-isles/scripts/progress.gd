extends RefCounted
## Progress on this device: the open board, its entries, the entries of unfinished boards ("kept")
## and, from version 1.0, the finished boards of the first book ("solved", or only how far it was
## "unlocked"). Saves of 1.0 load with everything done in them. Bad parts of a file are dropped,
## never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const VERSION := 1
const FILE_PATH := "user://bridge_isles_v1.json"


static func fresh() -> Dictionary:
	return _open(0)


static func _open(index: int) -> Dictionary:
	return {"version": VERSION, "level": index, "unlocked": 1, "solved": [], "entries": Rules.blank(Boards.make(index)), "kept": {}}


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
	if _whole(raw.get("unlocked"), 1, Boards.LENGTH[0]):
		out["unlocked"] = int(raw["unlocked"])
	out["solved"] = _solved(raw.get("solved"), out["unlocked"])
	out["kept"] = _kept(raw.get("kept"))
	if _whole(raw.get("level"), 0, last):
		out["level"] = int(raw["level"])
		out["entries"] = _entries(Boards.make(out["level"]), raw.get("entries"))
	return out


static func _entries(board: Dictionary, raw: Variant) -> Array:
	return Rules.uncrossed(board, raw) if Rules.valid_entries(board, raw) else Rules.blank(board)


## The first versions had no list: there a board opened when the one before was done.
static func _solved(raw: Variant, unlocked: int) -> Array:
	if typeof(raw) != TYPE_ARRAY:
		return range(unlocked - 1)
	var out: Array = []
	for value in raw:
		if _whole(value, 0, Boards.LENGTH[0] - 1) and not out.has(int(value)):
			out.append(int(value))
	return out


static func _kept(raw: Variant) -> Dictionary:
	var out := {}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	for key in raw:
		if not str(key).is_valid_int():
			continue
		var index := int(str(key))
		if index >= 0 and index < Boards.COUNT and Rules.valid_entries(Boards.make(index), raw[key]):
			out[str(index)] = _entries(Boards.make(index), raw[key])
	return out


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(FILE_PATH)) != OK:
		return fresh()
	return validated(json.data)


static func save(state: Dictionary) -> bool:
	return SafeFile.write_text(FILE_PATH, JSON.stringify(state))


## The state with another board open. The board one leaves keeps its entries unless it is empty or
## finished; the board one opens gets its own back.
static func with_level(state: Dictionary, index: int) -> Dictionary:
	var here := int(state["level"])
	var kept: Dictionary = state["kept"].duplicate()
	kept.erase(str(here))
	var board := Boards.make(here)
	if state["entries"] != Rules.blank(board) and not Rules.complete(board, state["entries"]):
		kept[str(here)] = state["entries"].duplicate()
	var next := clampi(index, 0, Boards.COUNT - 1)
	var entries: Array = kept.get(str(next), Rules.blank(Boards.make(next)))
	kept.erase(str(next))
	return state.merged({"level": next, "entries": entries.duplicate(), "kept": kept}, true)


## The same state with other entries on the open board.
static func with_entries(state: Dictionary, entries: Array) -> Dictionary:
	return state.merged({"entries": entries.duplicate()}, true)


## A state for today's board; it never touches the books.
static func daily_state(index: int) -> Dictionary:
	return _open(index)


static func is_done(state: Dictionary, index: int) -> bool:
	if state["solved"].has(index):
		return true
	Milestones.solved_count()
	return Milestones._solved.has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	if index == int(state["level"]):
		return state["entries"].any(func(v: int) -> bool: return v > 0)
	return state["kept"].has(str(index))


static func done_in_book(state: Dictionary, book: int) -> int:
	var first: int = Boards.FIRST[book]
	return range(first, first + Boards.LENGTH[book]).filter(func(i: int) -> bool: return is_done(state, i)).size()


## The board to continue with in a book: the first after `index` that is not done, going round once;
## -1 when the whole book is done.
static func next_open(state: Dictionary, index: int) -> int:
	var book := Boards.book_of(index)
	var first: int = Boards.FIRST[book]
	var length: int = Boards.LENGTH[book]
	for step in range(1, length + 1):
		var at := first + (index - first + step) % length
		if not is_done(state, at):
			return at
	return -1
