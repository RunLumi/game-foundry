extends RefCounted
## What is saved on this device: the open board with its squares, the squares of other begun boards, and how
## far the boards of version 1.0 had been opened. A save of 1.0 loads with everything in it. A bad part is
## dropped, never the whole save.

const SafeFile = preload("res://scripts/safe_file.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const VERSION := 2
const FILE_PATH := "user://nonogram_canvas_v1.json"  # the name of 1.0, so nothing is left behind
const OLD_COUNT := 130
const OLD_DAY_PATH := "user://daily_board.json"


static func fresh() -> Dictionary:
	return on_board(Boards.START)


static func on_board(index: int) -> Dictionary:
	return {"version": VERSION, "level": index, "unlocked": 1, "marks": Rules.blank(Boards.make(index)), "kept": {}}


static func _whole(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(value) and floorf(value) == value and value >= low and value <= high


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY or not _whole(raw.get("version"), 1, VERSION):
		return fresh()
	var old := int(raw["version"]) == 1
	var out := on_board(int(raw["level"])) if _whole(raw.get("level"), 0, (OLD_COUNT if old else Boards.COUNT) - 1) else fresh()
	if _whole(raw.get("unlocked"), 1, OLD_COUNT):
		out["unlocked"] = int(raw["unlocked"])
	var marks := Rules.checked(Boards.make(out["level"]), raw.get("entries" if old else "marks"))
	if not marks.is_empty():
		out["marks"] = marks
	if raw.get("kept") is Dictionary:
		for key in raw["kept"]:
			if str(key).is_valid_int() and _whole(int(str(key)), 0, Boards.COUNT - 1):
				var kept := Rules.checked(Boards.make(int(str(key))), raw["kept"][key])
				if not kept.is_empty():
					out["kept"][int(str(key))] = kept
	return out


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var json := JSON.new()
	return _with_old_day(validated(json.data) if json.parse(FileAccess.get_file_as_string(FILE_PATH)) == OK else fresh())


## In 1.0 the board of the day was one of the 130 and had a file of its own. What was painted there goes to
## that board on the shelf, unless it has squares already.
static func _with_old_day(state: Dictionary) -> Dictionary:
	if not FileAccess.file_exists(OLD_DAY_PATH):
		return state
	var json := JSON.new()
	var raw: Variant = json.data if json.parse(FileAccess.get_file_as_string(OLD_DAY_PATH)) == OK else null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_DAY_PATH))
	var day: Variant = raw.get("state") if raw is Dictionary else null
	if not day is Dictionary or not _whole(day.get("level"), 0, OLD_COUNT - 1):
		return state
	var index := int(day["level"])
	var marks := Rules.checked(Boards.make(index), day.get("entries"))
	if marks.is_empty() or Rules.is_blank(marks) or Rules.complete(Boards.make(index), marks) or is_done(state, index) or is_begun(state, index):
		return state
	if index == int(state["level"]):
		return with_marks(state, marks)
	return state.merged({"kept": state["kept"].merged({index: marks})}, true)


static func save(state: Dictionary) -> bool:
	var out := state.duplicate()
	if out.has("marks"):
		out["marks"] = Rules.packed(out["marks"])
	if out.has("kept"):
		out["kept"] = {}
		for key in state["kept"]:
			out["kept"][str(key)] = Rules.packed(state["kept"][key])
	return SafeFile.write_text(FILE_PATH, JSON.stringify(out))


static func with_marks(state: Dictionary, marks: Array) -> Dictionary:
	return state.merged({"marks": marks}, true)


## Another board is opened. The one left keeps its squares unless it is empty or finished.
static func with_level(state: Dictionary, index: int) -> Dictionary:
	var here := int(state["level"])
	var kept: Dictionary = state["kept"].duplicate()
	kept.erase(here)
	if not Rules.is_blank(state["marks"]) and not Rules.complete(Boards.make(here), state["marks"]):
		kept[here] = state["marks"]
	var marks: Array = kept.get(index, Rules.blank(Boards.make(index)))
	kept.erase(index)
	return state.merged({"level": index, "marks": marks, "kept": kept}, true)


## Done on this device, or passed in version 1.0, where a board opened when the one before was done.
static func is_done(state: Dictionary, index: int) -> bool:
	if index < OLD_COUNT and index + 1 < int(state["unlocked"]):
		return true
	Milestones.solved_count()
	return Milestones._solved.has(str(index))


static func is_begun(state: Dictionary, index: int) -> bool:
	return not Rules.is_blank(state["marks"]) if index == int(state["level"]) else state["kept"].has(index)


static func done_between(state: Dictionary, first: int, count: int) -> int:
	return range(first, first + count).filter(func(i: int) -> bool: return is_done(state, i)).size()


## The next board of the same shelf or mural that is not done, going round once; -1 when all are. The very
## first board is a welcome: after it the pictures of Medium begin, for those who have not begun them.
static func next_open(state: Dictionary, index: int) -> int:
	var shelf := Boards.shelf_of(index)
	var first := Boards.first_of(shelf)
	var count: int = Boards.SIZES[shelf]
	if index == Boards.START and int(state["unlocked"]) == 1 and done_between(state, Boards.first_of(Boards.MEDIUM), Boards.SIZES[Boards.MEDIUM]) == 0:
		return Boards.first_of(Boards.MEDIUM)
	if shelf == Boards.MURALS:
		first = Boards.mural_first(Boards.mural_of(index))
		count = Boards.PER_MURAL
	for step in range(1, count + 1):
		var at := first + (index - first + step) % count
		if not is_done(state, at):
			return at
	return -1
