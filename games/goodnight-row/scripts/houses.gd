extends RefCounted
## The 180 houses of the row, from data/houses.json (made by tools/make_houses.py): six streets of thirty.

const Lights = preload("res://scripts/lights.gd")

const PATH := "res://data/houses.json"
## The streets in order. The names are translated where they are shown.
const STREETS := ["Cottage Lane", "Mill Street", "Chapel Row", "Market Street", "Harbour Road", "Station Road"]
const EACH := 30

static var _all: Array = []


## Every house: {"front": lights.gd front(), "start": lights as bits, "par": fewest presses, "mask": String}.
static func all() -> Array:
	if _all.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		for rec in raw["houses"]:
			var f := Lights.front(str(rec["m"]))
			_all.append({"front": f, "start": Lights.bits_of(f, str(rec["l"])), "par": int(rec["p"]), "mask": str(rec["m"])})
	return _all


static func count() -> int:
	return all().size()


static func street_of(i: int) -> int:
	return i / EACH


## The number on the door, from 1.
static func number(i: int) -> int:
	return i % EACH + 1
