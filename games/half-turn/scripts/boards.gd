extends RefCounted
## The 180 boards of data/boards.json (made by tools/boards/make_boards.py), thirty of each size, and what the
## first boards say while nothing is pinned up.

const Board = preload("res://scripts/board.gd")

const PATH := "res://data/boards.json"
const EACH := 30
const PARTS := ["Tickets", "Postcards", "Letters", "Posters", "Maps", "Plans"]
## Said on the first three boards while nothing has been added.
const FIRST := [
	"Tap a pin, then an empty square beside it. Watch its twin.",
	"Each paper must look the same after half a turn round its pin.",
	"Cover the whole board. Every paper keeps one pin and stays in one piece.",
]

static var _all: Array = []


static func all() -> Array:
	if _all.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not data is Array:
			push_error("boards.json cannot be read")
			data = [{"w": 2, "h": 1, "pins": [[2, 1]], "answer": ["aa"]}]
		_all = data.map(whole)
	return _all


## JSON knows no whole numbers and no squares.
static func whole(raw: Dictionary) -> Dictionary:
	var board := {"w": int(raw["w"]), "h": int(raw["h"]), "pins": [], "answer": {}, "home": {}, "tint": []}
	for p in raw["pins"]:
		board["pins"].append(Vector2i(int(p[0]), int(p[1])))
	for y in board["h"]:
		for x in board["w"]:
			board["answer"][Vector2i(x, y)] = (raw["answer"][y] as String).unicode_at(x) - 97
	for pin in board["pins"].size():
		for sq in Board.under(board["pins"][pin]):
			board["home"][sq] = pin
	board["tint"] = _tints(board)
	return board


## A paper for each pin, so that two that touch in the answer are never the same. Searched, not just taken in
## order: six papers are always enough for a flat map, but the first free one is not always the right one.
static func _tints(board: Dictionary) -> Array:
	var n: int = board["pins"].size()
	var touch: Array = []
	for _i in n:
		touch.append({})
	for sq in board["answer"]:
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			var a: int = board["answer"][sq]
			var b: int = board["answer"].get(sq + d, a)
			if a != b:
				touch[a][b] = true
				touch[b][a] = true
	var out: Array = []
	out.resize(n)
	out.fill(-1)
	if not _tint_from(0, touch, out):
		for pin in n:  # never seen; better two alike than none
			out[pin] = pin % Board.PAPERS
	return out


static func _tint_from(pin: int, touch: Array, out: Array) -> bool:
	if pin == out.size():
		return true
	for k in Board.PAPERS:
		var pick := (pin + k) % Board.PAPERS
		if touch[pin].keys().all(func(other: int) -> bool: return out[other] != pick):
			out[pin] = pick
			if _tint_from(pin + 1, touch, out):
				return true
	out[pin] = -1
	return false


static func count() -> int:
	return all().size()


static func part_of(i: int) -> int:
	return clampi(i / EACH, 0, PARTS.size() - 1)


static func number(i: int) -> int:
	return i % EACH + 1
