extends RefCounted
## Progress on this device: the open board with its beads, knots and number of swaps, the same for
## unfinished boards ("kept"), and the finished boards ("done"). A save of 1.0 (numbers typed into
## 4x4 boards, file kropki_pairs_v1.json) is read once and left where it is. A bad part of a file is
## dropped, never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Books = preload("res://scripts/level_books.gd")
const Rules = preload("res://scripts/rules.gd")
const VERSION := 2
const FILE_PATH := "user://kropki_pairs_v2.json"
const OLD_PATH := "user://kropki_pairs_v1.json"
const OLD_BADGES := "user://milestones.json"
const MOST_MOVES := 99999


static func fresh() -> Dictionary:
	return open_at(0)


static func open_at(index: int) -> Dictionary:
	return _untouched(index).merged({"version": VERSION, "level": index, "kept": {}, "done": {}, "earned": 0})


## A board as it hangs at the start.
static func _untouched(index: int) -> Dictionary:
	var knots: Array = []
	knots.resize(int(Boards.make(index)["size"]) ** 2)
	knots.fill(0)
	return {"entries": Rules.blank(Boards.make(index)), "knots": knots, "moves": 0}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return false
	var number := float(value)
	return is_finite(number) and floorf(number) == number and number >= low and number <= high


## `last` is the highest board allowed: today's boards have numbers of their own.
static func validated(raw: Variant, last: int = Boards.COUNT - 1) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not _whole(raw.get("version"), VERSION, VERSION):
		return fresh()
	var known := _whole(raw.get("level"), 0, last)
	var out := open_at(int(raw["level"]) if known else 0)
	if known:
		out.merge(_part(out["level"], raw), true)
	if typeof(raw.get("kept")) == TYPE_DICTIONARY:
		for key in raw["kept"]:
			if _is_board(key) and typeof(raw["kept"][key]) == TYPE_DICTIONARY:
				out["kept"][str(int(str(key)))] = _part(int(str(key)), raw["kept"][key])
	if typeof(raw.get("done")) == TYPE_DICTIONARY:
		for key in raw["done"]:
			if _is_board(key):
				out["done"][str(int(str(key)))] = true
	if _whole(raw.get("earned"), 0, Books.MOVED.size()):
		out["earned"] = int(raw["earned"])
	return out


static func _is_board(key: Variant) -> bool:
	return str(key).is_valid_int() and _whole(int(str(key)), 0, Boards.COUNT - 1)


static func _part(index: int, raw: Dictionary) -> Dictionary:
	var out := _untouched(index)
	if not Rules.valid_entries(Boards.make(index), raw.get("entries")):
		return out
	out["entries"] = raw["entries"].map(func(v: Variant) -> int: return int(v))
	var knots: Variant = raw.get("knots")
	if typeof(knots) == TYPE_ARRAY and knots.size() == out["knots"].size() and knots.all(func(v: Variant) -> bool: return _whole(v, 0, 1)):
		out["knots"] = knots.map(func(v: Variant) -> int: return int(v))
	if _whole(raw.get("moves"), 0, MOST_MOVES):
		out["moves"] = int(raw["moves"])
	return out


static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null


static func load_saved() -> Dictionary:
	if FileAccess.file_exists(FILE_PATH):
		var data: Variant = _read(FILE_PATH)
		if data != null:
			return validated(data)
		return _from_badges(_read(OLD_BADGES))
	return from_old(_read(OLD_PATH), _read(OLD_BADGES))


## The save cannot be read at all: the badge file still knows the finished boards.
static func _from_badges(badges: Variant) -> Dictionary:
	var out := fresh()
	if typeof(badges) == TYPE_DICTIONARY and badges.get("solved") is Array:
		for key in badges["solved"]:
			if _is_board(key):
				out["done"][str(int(str(key)))] = true
	return out


## What 1.0 left behind. Its 120 boards held 58 different ones (see dev/make_boards.py); a new board
## is done when one of the old boards it stands for was done. The open board is opened again from its start.
static func from_old(raw: Variant, badges: Variant) -> Dictionary:
	var out := fresh()
	var old: Array = Books.MOVED
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	if _whole(raw.get("unlocked"), 1, old.size()):
		for i in int(raw["unlocked"]) - 1:
			out["done"][str(old[i])] = true
	if typeof(badges) == TYPE_DICTIONARY and badges.get("solved") is Array:
		for key in badges["solved"]:
			if str(key).is_valid_int() and _whole(int(str(key)), 0, old.size() - 1):
				out["done"][str(old[int(str(key))])] = true
		out["earned"] = mini(badges["solved"].size(), old.size())  # badges are never lost
	if _whole(raw.get("level"), 0, old.size() - 1):
		out.merge(_untouched(old[int(raw["level"])]).merged({"level": old[int(raw["level"])]}), true)
	return out


static func save(state: Dictionary) -> bool:
	return SafeFile.write_text(FILE_PATH, JSON.stringify(state))


static func is_touched(part: Dictionary, index: int) -> bool:
	return part["entries"] != Rules.blank(Boards.make(index)) or part["knots"].has(1)


## The state with another board open. The board one leaves is kept unless it is untouched or
## finished; the board one opens gets its beads and knots back.
static func with_level(state: Dictionary, index: int) -> Dictionary:
	var here := int(state["level"])
	var kept: Dictionary = state["kept"].duplicate()
	kept.erase(str(here))
	if is_touched(state, here) and not Rules.complete(Boards.make(here), state["entries"]):
		kept[str(here)] = {"entries": state["entries"].duplicate(), "knots": state["knots"].duplicate(), "moves": state["moves"]}
	var next := clampi(index, 0, Boards.COUNT - 1)
	var part: Dictionary = kept.get(str(next), _untouched(next))
	kept.erase(str(next))
	return state.merged(part.duplicate(true).merged({"level": next, "kept": kept}), true)


## The same state with the open board changed.
static func with_board(state: Dictionary, entries: Array, knots: Array, moves: int) -> Dictionary:
	return state.merged({"entries": entries.duplicate(), "knots": knots.duplicate(), "moves": clampi(moves, 0, MOST_MOVES)}, true)


static func with_done(state: Dictionary, index: int) -> Dictionary:
	return state.merged({"done": state["done"].merged({str(index): true})}, true)


static func is_done(state: Dictionary, index: int) -> bool:
	return state["done"].has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	return is_touched(state, index) if index == int(state["level"]) else state["kept"].has(str(index))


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
