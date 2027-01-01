extends RefCounted
## The 180 field maps of data/fields.json: six parishes of thirty. Read once; a map is a rules.gd board.
## Also says which crop grows in each field, so that no two fields with a hedge between them look alike.

const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")

const PARISHES := ["Low Meadow", "Orchard End", "Mill Bottom", "Long Furlong", "High Common", "Far Acres"]
const EACH := 30
const PATH := "res://data/fields.json"

static var _raw: Array = []
static var _boards := {}
static var _crops := {}


static func _read() -> void:
	if not _raw.is_empty():
		return
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d is Dictionary and d.get("boards") is Array:
		_raw = d["boards"]


static func count() -> int:
	_read()
	return _raw.size()


## The names in the data file, to hold against PARISHES in the tests.
static func names_in_file() -> Array:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return d.get("parishes", []) if d is Dictionary else []


static func board(i: int):
	_read()
	if not _boards.has(i):
		_boards[i] = Rules.read(_raw[i])
	return _boards[i]


static func parish_of(i: int) -> int:
	return i / EACH


static func number(i: int) -> int:
	return i % EACH + 1


## The square of each field that carries its milestone: the first in reading order, so the hedge runs along
## its top and its left side.
static func stone_square(b, f: int) -> int:
	return b.squares[f][0]


## Fields that share a hedge, per field.
static func neighbours(b) -> Array:
	var out: Array = []
	for f in b.number.size():
		out.append({})
	for pair in b.hedges:
		var a: int = b.field[pair.x]
		var c: int = b.field[pair.y]
		out[a][c] = true
		out[c][a] = true
	return out


## A crop (0..Palette.CROPS-1) for every field of map `i`; two fields with a hedge between them never get the
## same one. The same map always gets the same crops.
static func crops(i: int) -> PackedInt32Array:
	if _crops.has(i):
		return _crops[i]
	var b = board(i)
	var k: int = b.number.size()
	var near := neighbours(b)
	var order: Array = range(k)
	order.sort_custom(func(x: int, y: int) -> bool:
		return near[x].size() > near[y].size() or (near[x].size() == near[y].size() and x < y))
	var got := PackedInt32Array()
	got.resize(k)
	got.fill(-1)
	_plant(0, order, near, got, i)
	_crops[i] = got
	return got


static func _plant(at: int, order: Array, near: Array, got: PackedInt32Array, salt: int) -> bool:
	if at == order.size():
		return true
	var f: int = order[at]
	for step in Palette.CROPS:
		var crop := (f * 5 + salt * 7 + step) % Palette.CROPS
		var free := true
		for other in near[f]:
			if got[other] == crop:
				free = false
				break
		if free:
			got[f] = crop
			if _plant(at + 1, order, near, got, salt):
				return true
			got[f] = -1
	return false
