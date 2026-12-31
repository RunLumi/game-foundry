extends RefCounted
## The rules of Hashi: straight bridges between islands that see each other, at most two for a pair,
## none across another; every island gets exactly its number, and all islands end up joined.
##
## A board: {"cols", "rows", "nodes": [[row, column]], "clues": [number], "edges": [[a, b]]}.
## Entries: one number for every pair in "edges". 0, 1, 2 bridges; with a buoy (a note that no
## further bridge goes there) 3 is none, 4 is one, and 5 is none yet but one at most.

const MOST := 2
const CLOSED := 3
const LAST := 5
const BUILT := [0, 1, 2, 0, 1, 0]
const LIMIT := [2, 2, 2, 0, 1, 1]


static func blank(level: Dictionary) -> Array:
	var out: Array = []
	out.resize(level["edges"].size())
	out.fill(0)
	return out


static func valid_entries(level: Dictionary, raw: Variant) -> bool:
	if typeof(raw) != TYPE_ARRAY or raw.size() != level["edges"].size():
		return false
	for value in raw:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		var number := float(value)
		if not is_finite(number) or floorf(number) != number or number < 0.0 or number > LAST:
			return false
	return true


## How many bridges every pair has.
static func built(entries: Array) -> Array:
	return entries.map(func(v: Variant) -> int: return BUILT[int(v)])


## How many bridges every pair may have at most, by the buoys.
static func limits(entries: Array) -> Array:
	return entries.map(func(v: Variant) -> int: return LIMIT[int(v)])


## The entry for `bridges` bridges under a limit.
static func entry(bridges: int, limit: int = MOST) -> int:
	match limit:
		0:
			return CLOSED
		1:
			return 4 if bridges == 1 else 5
	return bridges


static func edge_crosses(level: Dictionary, a: int, b: int) -> bool:
	var p: Array = level["nodes"][level["edges"][a][0]]
	var q: Array = level["nodes"][level["edges"][a][1]]
	var s: Array = level["nodes"][level["edges"][b][0]]
	var t: Array = level["nodes"][level["edges"][b][1]]
	if p[0] == q[0] and s[1] == t[1]:
		return _between(s[1], p[1], q[1]) and _between(p[0], s[0], t[0])
	if p[1] == q[1] and s[0] == t[0]:
		return _between(p[1], s[1], t[1]) and _between(s[0], p[0], q[0])
	return false


static func _between(x: int, a: int, b: int) -> bool:
	return mini(a, b) < x and x < maxi(a, b)


## For every pair the pairs that would cross it.
static func crossings(level: Dictionary) -> Array:
	var count: int = level["edges"].size()
	return range(count).map(func(e: int) -> Array:
		return range(count).filter(func(f: int) -> bool: return e != f and edge_crosses(level, e, f)))


## The pair with a bridge that lies across pair `edge`, or -1.
static func in_the_way(level: Dictionary, entries: Array, edge: int) -> int:
	for f in entries.size():
		if f != edge and BUILT[int(entries[f])] > 0 and edge_crosses(level, edge, f):
			return f
	return -1


## Entries without bridges that lie across an earlier one (version 1.0 allowed them).
static func uncrossed(level: Dictionary, entries: Array) -> Array:
	var out := blank(level)
	for e in entries.size():
		if BUILT[int(entries[e])] == 0 or in_the_way(level, out, e) < 0:
			out[e] = int(entries[e])
	return out


static func find_edge(level: Dictionary, a: int, b: int) -> int:
	for i in level["edges"].size():
		var edge: Array = level["edges"][i]
		if (edge[0] == a and edge[1] == b) or (edge[0] == b and edge[1] == a):
			return i
	return -1


static func edges_at(level: Dictionary, island: int) -> Array:
	return range(level["edges"].size()).filter(func(e: int) -> bool: return level["edges"][e].has(island))


static func other_end(level: Dictionary, edge: int, island: int) -> int:
	var pair: Array = level["edges"][edge]
	return int(pair[1]) if int(pair[0]) == island else int(pair[0])


## Bridges on every island.
static func degrees(level: Dictionary, entries: Array) -> Array:
	var out: Array = []
	out.resize(level["nodes"].size())
	out.fill(0)
	for e in entries.size():
		for island in level["edges"][e]:
			out[island] += BUILT[int(entries[e])]
	return out


## One word for every island: "done", "over" or "open".
static func island_states(level: Dictionary, entries: Array) -> Array:
	var have := degrees(level, entries)
	return range(have.size()).map(func(i: int) -> String:
		var clue := int(level["clues"][i])
		return "done" if have[i] == clue else ("over" if have[i] > clue else "open"))


## The islands one can walk to from `start`, itself included.
static func group(level: Dictionary, entries: Array, start: int) -> Array:
	var seen := {start: true}
	var stack: Array = [start]
	while not stack.is_empty():
		var here: int = stack.pop_back()
		for e in entries.size():
			if BUILT[int(entries[e])] > 0 and level["edges"][e].has(here):
				var there := other_end(level, e, here)
				if not seen.has(there):
					seen[there] = true
					stack.append(there)
	return seen.keys()


static func connected(level: Dictionary, entries: Array) -> bool:
	return group(level, entries, 0).size() == level["nodes"].size()


static func crossing_free(level: Dictionary, entries: Array) -> bool:
	return uncrossed(level, entries) == entries.map(func(v: Variant) -> int: return int(v))


static func complete(level: Dictionary, entries: Array) -> bool:
	return valid_entries(level, entries) and degrees(level, entries) == level["clues"] \
		and connected(level, entries) and crossing_free(level, entries)


## What a tap on pair `edge` makes of it: none, one, two, none. A second bridge is left out where an
## island wants only one or a buoy says so; a tap on closed water lifts the buoy and builds.
static func next_value(level: Dictionary, entries: Array, edge: int) -> int:
	var value := int(entries[edge])
	match value:
		CLOSED:
			return 1
		4:
			return 0
		5:
			return 4
		1:
			var pair: Array = level["edges"][edge]
			return 2 if mini(int(level["clues"][pair[0]]), int(level["clues"][pair[1]])) > 1 else 0
	return 1 if value == 0 else 0


## What holding a finger on a pair makes of it: the buoy comes or goes. Two bridges need no note.
static func with_buoy(value: int) -> int:
	return [CLOSED, 4, 2, 0, 1, 0][value]


static func valid_level(level: Dictionary) -> bool:
	var spots := {}
	for spot in level["nodes"]:
		if spots.has(str(spot)) or spot[0] < 0 or spot[1] < 0 or spot[0] >= level["rows"] or spot[1] >= level["cols"]:
			return false
		spots[str(spot)] = true
	if level["clues"].size() != level["nodes"].size() or level["nodes"].size() < 5:
		return false
	for clue in level["clues"]:
		if clue < 1 or clue > 8:
			return false
	for pair in level["edges"]:
		var a: Array = level["nodes"][pair[0]]
		var b: Array = level["nodes"][pair[1]]
		if pair[0] >= pair[1] or (a[0] != b[0] and a[1] != b[1]):
			return false
		for mid in level["nodes"]:
			if (a[0] == b[0] and mid[0] == a[0] and _between(mid[1], a[1], b[1])) \
					or (a[1] == b[1] and mid[1] == a[1] and _between(mid[0], a[0], b[0])):
				return false
	return true
