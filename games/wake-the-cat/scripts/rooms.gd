extends RefCounted
## The 180 rooms of data/rooms.json (made by tools/rooms/make_rooms.sh), thirty in each room of the house, and what
## each part of the house brings that is new.

const PATH := "res://data/rooms.json"
const EACH := 30
const PARTS := ["Kitchen", "Sunroom", "Hallway", "Nursery", "Porch", "Attic"]
## Said while nothing stands in one of the first three rooms of a part.
const NEW := [
	"Tap a square in the light. The mirror should send it to the cat.",
	"Flowers want sun too. The light goes right through them.",
	"Mirrors with nails stay as they are.",
	"The baby is asleep. Keep the light away from the cradle.",
	"Glass lets the light through and turns it as well.",
	"Two windows, so there are two beams.",
]

static var _all: Array = []


static func all() -> Array:
	if _all.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not data is Array:
			push_error("rooms.json cannot be read")
			return [{"w": 5, "h": 5, "n": 1, "rows": [".....", ".....", ".C...", ".....", "....."], "sun": [[2, 0, 1]], "answer": [[2, 2, 1]]}]
		_all = data.map(_whole)
	return _all


## JSON knows no whole numbers; a square needs them.
static func _whole(raw: Dictionary) -> Dictionary:
	var triples := func(list: Array) -> Array: return list.map(func(m: Array) -> Array: return [int(m[0]), int(m[1]), int(m[2])])
	return {"w": int(raw["w"]), "h": int(raw["h"]), "n": int(raw["n"]), "rows": raw["rows"], "sun": triples.call(raw["sun"]), "answer": triples.call(raw["answer"])}


static func count() -> int:
	return all().size()


static func part_of(i: int) -> int:
	return clampi(i / EACH, 0, PARTS.size() - 1)


static func number(i: int) -> int:
	return i % EACH + 1
