extends RefCounted
## The 180 gardens of data/gardens.json (made by tools/gardens/make_gardens.sh), thirty in each part of the farm.

const Garden = preload("res://scripts/garden.gd")

const PATH := "res://data/gardens.json"
const EACH := 30
const PARTS := ["Kitchen Garden", "Orchard", "Stone Yard", "Potting Yard", "Barn", "Old Cellar"]

static var _rows: Array = []
static var _read := {}


static func _load() -> void:
	if _rows.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Array and not data.is_empty():
			_rows = data
		else:
			push_error("gardens.json cannot be read")
			_rows = [{"rows": ["b.p.o"], "pushes": 2}]


static func count() -> int:
	_load()
	return _rows.size()


static func open(i: int) -> Dictionary:
	_load()
	if not _read.has(i):
		var g := Garden.read(_rows[i]["rows"])
		g["pushes"] = int(_rows[i]["pushes"])
		_read[i] = g
	return _read[i]


static func part_of(i: int) -> int:
	return clampi(i / EACH, 0, PARTS.size() - 1)


static func number(i: int) -> int:
	return i % EACH + 1
