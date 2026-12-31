extends RefCounted
## The Expert book: 300 boards from data/expert.json, gentler to harder. No cage is a single
## square, and every board needs the rule of 45 (dev/expert_gen.c deals them, dev/pick_expert.py
## chooses). Past the last board the book starts again with each board turned, mirrored or
## counted down (every number d becomes 10 - d), which keeps the reasoning and changes the board: no two of the first 4,800 are the same.

const R = preload("res://scripts/rules.gd")
const PATH := "res://data/expert.json"
const COUNT := 300
const VIEWS := 16

static var _raw: Array = []


static func _entries() -> Array:
	if _raw.is_empty():
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if data is Array:
			_raw = data
	return _raw


static func size() -> int:
	return _entries().size()


static func puzzle(n: int) -> Dictionary:
	var list := _entries()
	if n < 1 or list.size() != COUNT:
		return {}
	var at := (n - 1) % COUNT
	return _build(list[at], 1 + (at * 7 + (n - 1) / COUNT) % (VIEWS - 1) if n > COUNT else 0, n)


static func _build(entry: Dictionary, view: int, n: int) -> Dictionary:
	var sol: Array = []
	var cage: Array = []
	var sums: Array = []
	var ids := {}
	for i in R.CELLS:
		var from := _source(i, view)
		var d := int(str(entry["s"])[from])
		d = 10 - d if view >= 8 else d
		var letter := str(entry["c"])[from]
		if not ids.has(letter):
			ids[letter] = ids.size()
			sums.append(0)
		sol.append(d)
		cage.append(ids[letter])
		sums[ids[letter]] += d
	var p := {"cage": cage, "sums": sums, "solution": sol, "diff": 3, "seed": n, "book": "expert"}
	return p if R.valid_puzzle(p) else {}


## Where square `i` of a turned or mirrored board comes from.
static func _source(i: int, view: int) -> int:
	var r := i / 9
	var c := i % 9
	if view & 4:
		var t := r
		r = c
		c = t
	if view & 1:
		r = 8 - r
	if view & 2:
		c = 8 - c
	return r * 9 + c
