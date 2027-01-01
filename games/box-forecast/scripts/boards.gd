extends RefCounted
## The 150 boxes with known rolls in content/boards.json (tools/boards/make_boards.py), thirty in each part.

const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")

const PATH := "res://content/boards.json"
const EACH := 30
const PARTS := ["Light Airs", "Sea Breeze", "Fresh Wind", "Near Gale", "Storm Force"]

static var _rows: Array = []


static func _load() -> void:
	if _rows.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Dictionary and data.get("boards") is Array and not data["boards"].is_empty():
			_rows = data["boards"]
		else:
			push_error("boards.json cannot be read")
			_rows = [{"n": 9, "rolls": [9, 9, 9, 9, 9]}]


static func count() -> int:
	_load()
	return _rows.size()


static func open(i: int) -> Dictionary:
	_load()
	return Box.open(int(_rows[i]["n"]), 0, _rows[i]["rolls"].map(func(r: Variant) -> int: return int(r)))


static func part_of(i: int) -> int:
	return clampi(i / EACH, 0, PARTS.size() - 1)


static func number(i: int) -> int:
	return i % EACH + 1


## Plates left out by the steps in `turns`, or the fresh board when they do not fit it.
static func resume(i: int, turns: Variant) -> Dictionary:
	var b := open(i)
	if turns is Array:
		var then := Box.revive({"size": b["size"], "seed": 0, "rolls": b["rolls"], "turns": turns})
		if not then.is_empty():
			return then
	return b


## How many of the ways through the first open roll keep the box shuttable, and how many there are.
static func safe_ways(b: Dictionary) -> Array[int]:
	var up := Box.standing(b)
	var step: int = b["turns"].size() - 1
	var all := Rules.ways(b["size"], up, Box.total(b))
	var safe := all.filter(func(g: int) -> bool: return Rules.routes(b["size"], up ^ g, b["rolls"], step + 1) > 0)
	return [safe.size(), all.size()]
