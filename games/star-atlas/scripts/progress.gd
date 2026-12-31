extends RefCounted
## Progress on this device: the open board, its entries, the entries of unfinished boards ("kept")
## and, from version 1.0, how far the first hundred boards had been opened ("unlocked"). Saves of
## 1.0 load with everything done in them. Bad parts of a file are dropped, never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const VERSION := 1
const FILE_PATH := "user://star_atlas_v1.json"
## Boards of the first hundred that needed a guess and are other boards since 1.1.0 (index from 0).
const REPLACED := [15, 35, 45, 49, 52, 68, 87, 90, 93, 94]


static func fresh() -> Dictionary:
	return _open(0)


static func _open(index: int) -> Dictionary:
	return {"version": VERSION, "level": index, "unlocked": 1, "entries": Rules.blank(Boards.make(index)), "kept": {}}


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
	if _whole(raw.get("unlocked"), 1, Boards.PER_BOOK):
		out["unlocked"] = int(raw["unlocked"])
	out["kept"] = _kept(raw.get("kept"))
	if _whole(raw.get("level"), 0, last):
		var index := int(raw["level"])
		out["level"] = index
		var board := Boards.make(index)
		# Saves of 1.0 have no "kept": marks for a board that was replaced do not fit the new one.
		var other: bool = index in REPLACED and not raw.has("kept")
		var good := not other and Rules.valid_entries(board, raw.get("entries"))
		out["entries"] = _whole_numbers(raw["entries"]) if good else Rules.blank(board)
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
		if index >= 0 and index < Boards.COUNT and Rules.valid_entries(Boards.make(index), raw[key]):
			out[str(index)] = _whole_numbers(raw[key])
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


## Done on this device, or passed in version 1.0, where a board opened when the one before was done.
static func is_done(state: Dictionary, index: int) -> bool:
	if index + 1 < int(state["unlocked"]):
		return true
	Milestones.solved_count()
	return Milestones._solved.has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	if index == int(state["level"]):
		return Rules.stars(state["entries"]).size() > 0 or state["entries"].has(Rules.CROSS)
	return state["kept"].has(str(index))


static func done_in_book(state: Dictionary, book: int) -> int:
	var first := book * Boards.PER_BOOK
	return range(first, first + Boards.PER_BOOK).filter(func(i: int) -> bool: return is_done(state, i)).size()


static func done_count(state: Dictionary) -> int:
	var total := 0
	for book in Boards.NAMES.size():
		total += done_in_book(state, book)
	return total


## The board to continue with in a book: the first after `index` that is not done, going round once;
## -1 when the whole book is done.
static func next_open(state: Dictionary, index: int) -> int:
	var first := Boards.book_of(index) * Boards.PER_BOOK
	for step in range(1, Boards.PER_BOOK + 1):
		var at := first + (index - first + step) % Boards.PER_BOOK
		if not is_done(state, at):
			return at
	return -1
