extends RefCounted
## Progress on this device: the open board with its numbers and notes, the same for unfinished
## boards ("kept"), and the finished boards. Saves of 1.0 ("unlocked", 4x4 only) load with
## everything done in them. A bad part of a file is dropped, never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const VERSION := 1
const FILE_PATH := "user://cage_hearth_v1.json"


static func fresh() -> Dictionary:
	return open_at(0)


static func open_at(index: int) -> Dictionary:
	var blank := Rules.blank(Boards.make(index))
	return {"version": VERSION, "level": index, "unlocked": 1, "entries": blank, "notes": blank.duplicate(), "kept": {}}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and floorf(number) == number and number >= low and number <= high


## `last` is the highest board allowed: today's boards have numbers of their own.
static func validated(raw: Variant, last: int = Boards.COUNT - 1) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not _whole(raw.get("version"), VERSION, VERSION):
		return fresh()
	var index := int(raw["level"]) if _whole(raw.get("level"), 0, last) else 0
	var out := open_at(index)
	if _whole(raw.get("unlocked"), 1, Boards.LENGTH[0]):
		out["unlocked"] = int(raw["unlocked"])
	if _whole(raw.get("level"), 0, last):
		out["entries"] = _entries(index, raw.get("entries"))
		out["notes"] = _notes(index, raw.get("notes"))
	if typeof(raw.get("kept")) == TYPE_DICTIONARY:
		for key in raw["kept"]:
			var part: Variant = raw["kept"][key]
			if str(key).is_valid_int() and _whole(int(str(key)), 0, Boards.COUNT - 1) and typeof(part) == TYPE_DICTIONARY:
				var at := int(str(key))
				out["kept"][str(at)] = {"entries": _entries(at, part.get("entries")), "notes": _notes(at, part.get("notes"))}
	return out


static func _entries(index: int, raw: Variant) -> Array:
	var level := Boards.make(index)
	return raw.map(func(v: Variant) -> int: return int(v)) if Rules.valid_entries(level, raw) else Rules.blank(level)


## Pencil notes: one bit mask for each square.
static func _notes(index: int, raw: Variant) -> Array:
	var level := Boards.make(index)
	var blank := Rules.blank(level)
	if typeof(raw) != TYPE_ARRAY or raw.size() != blank.size():
		return blank
	if raw.any(func(v: Variant) -> bool: return not _whole(v, 0, (1 << int(level["size"])) - 1)):
		return blank
	return raw.map(func(v: Variant) -> int: return int(v))


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(FILE_PATH)) != OK:
		return fresh()
	return validated(json.data)


static func save(state: Dictionary) -> bool:
	return SafeFile.write_text(FILE_PATH, JSON.stringify(state))


## The state with another board open. The board one leaves keeps its numbers and notes unless it is
## empty or finished; the board one opens gets its own back.
static func with_level(state: Dictionary, index: int) -> Dictionary:
	var here := int(state["level"])
	var kept: Dictionary = state["kept"].duplicate()
	kept.erase(str(here))
	var board := Boards.make(here)
	var blank := Rules.blank(board)
	if (state["entries"] != blank or state["notes"] != blank) and not Rules.complete(board, state["entries"]):
		kept[str(here)] = {"entries": state["entries"].duplicate(), "notes": state["notes"].duplicate()}
	var next := clampi(index, 0, Boards.COUNT - 1)
	var empty := Rules.blank(Boards.make(next))
	var part: Dictionary = kept.get(str(next), {"entries": empty, "notes": empty})
	kept.erase(str(next))
	return state.merged({"level": next, "entries": part["entries"].duplicate(), "notes": part["notes"].duplicate(), "kept": kept}, true)


## The same state with other numbers and notes on the open board.
static func with_board(state: Dictionary, entries: Array, notes: Array) -> Dictionary:
	return state.merged({"entries": entries.duplicate(), "notes": notes.duplicate()}, true)


## 1.0 had no list of its own: there a board opened when the one before was done.
static func is_done(state: Dictionary, index: int) -> bool:
	if index < int(state["unlocked"]) - 1:
		return true
	Milestones.solved_count()  # reads the file on first use
	return Milestones._solved.has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	if index == int(state["level"]):
		return state["entries"].any(func(v: int) -> bool: return v > 0)
	return state["kept"].has(str(index))


static func done_in_book(state: Dictionary, book: int) -> int:
	var first: int = Boards.FIRST[book]
	return range(first, first + Boards.LENGTH[book]).filter(func(i: int) -> bool: return is_done(state, i)).size()


## The first board after `index` in its book that is not done, going round once; -1 when all are done.
static func next_open(state: Dictionary, index: int) -> int:
	var book := Boards.book_of(index)
	var first: int = Boards.FIRST[book]
	var length: int = Boards.LENGTH[book]
	for step in range(1, length + 1):
		var at := first + (index - first + step) % length
		if not is_done(state, at):
			return at
	return -1
