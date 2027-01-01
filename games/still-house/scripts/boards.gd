extends RefCounted
## The 180 floor plans of data/boards.json (made by tools/boards/make_boards.py), thirty of each size, and what
## the first boards say while nothing stands on them.

const PATH := "res://data/boards.json"
const EACH := 30
const PARTS := ["Cottages", "Lodges", "Farmhouses", "Inns", "Manors", "Halls"]
## Said on the first three boards while nothing has been put down.
const FIRST := [
	"Tap a square to stand a screen there. Stop every wind.",
	"A wind is open floor in a straight line through three rooms.",
	"Each number counts the screens in its room. Screens never stand side by side.",
]

static var _all: Array = []


static func all() -> Array:
	if _all.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not data is Array:
			push_error("boards.json cannot be read")
			data = [{"w": 3, "h": 1, "rooms": [[0, 0, 1, 1, 0], [1, 0, 1, 1, 1], [2, 0, 1, 1, 0]], "answer": [".#."]}]
		_all = data.map(whole)
	return _all


## JSON knows no whole numbers and no squares.
static func whole(raw: Dictionary) -> Dictionary:
	var board := {"w": int(raw["w"]), "h": int(raw["h"]), "rooms": [], "room": {}, "answer": {}}
	for r in raw["rooms"]:
		var rect := Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				board["room"][Vector2i(x, y)] = board["rooms"].size()
		board["rooms"].append({"at": rect, "n": int(r[4])})
	for y in board["h"]:
		for x in board["w"]:
			if (raw["answer"][y] as String)[x] == "#":
				board["answer"][Vector2i(x, y)] = true
	return board


static func count() -> int:
	return all().size()


static func part_of(i: int) -> int:
	return clampi(i / EACH, 0, PARTS.size() - 1)


static func number(i: int) -> int:
	return i % EACH + 1
