extends RefCounted
## The five reasons that solve every board of the game without a guess, easiest first. The same
## five, in the same order, are in tools/levelgen/star_atlas_books.py, which made the boards.
##
##   single  a row, column or region has one square left: the queen goes there
##   inside  a region has room in one line only, so the rest of the line is out (or a line has
##           room in one region only)
##   cut     a queen here would leave a row, column or region without a square
##   pair    two regions share two lines, so the rest of the lines is out (or the other way round)
##   triple  the same with three

const Rules = preload("res://scripts/rules.gd")
const NAMES := ["single", "inside", "cut", "pair", "triple"]


## Rows, then columns, then regions: {"kind": "row"|"column"|"region", "cells": Array}
static func units(level: Dictionary) -> Array:
	var n := Rules.side(level)
	var out: Array = []
	for r in n:
		out.append({"kind": "row", "cells": range(r * n, r * n + n)})
	for c in n:
		out.append({"kind": "column", "cells": range(c, n * n, n)})
	for id in n:
		out.append({"kind": "region", "cells": range(n * n).filter(func(i: int) -> bool: return int(level["regions"][i]) == id)})
	return out


## Squares that can still take a queen: no cross and not ruled out by a queen.
static func open_squares(level: Dictionary, entries: Array) -> Dictionary:
	var gone := Rules.ruled_out(level, entries)
	var out := {}
	for i in entries.size():
		if int(entries[i]) == 0 and not gone.has(i):
			out[i] = true
	return out


## The next step, or {} when a unit has no square left or no reason applies.
## {"rule", "value" (1 queen, 2 crosses), "cells" to change, "from": units it follows from,
##  "to": units it is about}
static func next_step(level: Dictionary, entries: Array) -> Dictionary:
	var n := Rules.side(level)
	var open := open_squares(level, entries)
	var need: Array = []
	for unit in units(level):
		if unit["cells"].any(func(i: int) -> bool: return int(entries[i]) == Rules.QUEEN):
			continue
		unit["open"] = unit["cells"].filter(func(i: int) -> bool: return open.has(i))
		if unit["open"].is_empty():
			return {}
		need.append(unit)
	for unit in need:
		if unit["open"].size() == 1:
			return {"rule": "single", "value": Rules.QUEEN, "cells": unit["open"], "from": [unit], "to": []}
	var step := _groups(level, need, 1)
	if step.is_empty():
		step = _cut(level, need, open, n)
	for k in [2, 3]:
		if step.is_empty():
			step = _groups(level, need, k)
	return step


static func _cut(level: Dictionary, need: Array, open: Dictionary, n: int) -> Dictionary:
	for x in open:
		for unit in need:
			if x in unit["cells"]:
				continue
			var left: bool = unit["open"].any(func(i: int) -> bool: return Rules.clash_kind(level, x, i) == "")
			if not left:
				return {"rule": "cut", "value": Rules.CROSS, "cells": [x], "from": [unit], "to": []}
	return {}


## k units of one kind whose open squares lie in only k units of the other kind.
static func _groups(level: Dictionary, need: Array, k: int) -> Dictionary:
	var by := {"row": [], "column": [], "region": []}
	for unit in need:
		by[unit["kind"]].append(unit)
	for way in [["region", "row"], ["row", "region"], ["region", "column"], ["column", "region"]]:
		var some: Array = by[way[0]]
		var other: Array = by[way[1]]
		if some.size() <= k:
			continue
		var where := {}  # square -> index in `other`
		for v in other.size():
			for i in other[v]["open"]:
				where[i] = v
		var reach: Array = []
		for unit in some:
			var bits := 0
			for i in unit["open"]:
				bits |= 1 << int(where[i])
			reach.append(bits)
		var step := _choose(some, other, reach, k, 0, [], 0)
		if not step.is_empty():
			return step
	return {}


static func _choose(some: Array, other: Array, reach: Array, k: int, start: int, chosen: Array, bits: int) -> Dictionary:
	if chosen.size() == k:
		if _count(bits) != k:
			return {}
		var inside := {}
		for u in chosen:
			for i in some[u]["open"]:
				inside[i] = true
		var gone: Array = []
		var about: Array = []
		for v in other.size():
			if (bits >> v) & 1:
				about.append(other[v])
				gone.append_array(other[v]["open"].filter(func(i: int) -> bool: return not inside.has(i)))
		if gone.is_empty():
			return {}
		gone.sort()
		return {"rule": ["", "inside", "pair", "triple"][k], "value": Rules.CROSS, "cells": gone,
			"from": chosen.map(func(u: int) -> Dictionary: return some[u]), "to": about}
	for u in range(start, some.size()):
		var both := bits | int(reach[u])
		if _count(both) <= k:
			var step := _choose(some, other, reach, k, u + 1, chosen + [u], both)
			if not step.is_empty():
				return step
	return {}


static func _count(bits: int) -> int:
	var total := 0
	while bits:
		bits &= bits - 1
		total += 1
	return total


## Solves from an empty board by reasons alone:
## {"complete": bool, "entries": Array, "hardest": index in NAMES, "steps": int}
static func solve(level: Dictionary) -> Dictionary:
	var entries := Rules.blank(level)
	var hardest := 0
	var steps := 0
	while Rules.stars(entries).size() < Rules.side(level):
		var step := next_step(level, entries)
		if step.is_empty():
			break
		steps += 1
		hardest = maxi(hardest, NAMES.find(step["rule"]))
		for i in step["cells"]:
			entries[i] = step["value"]
	return {"complete": Rules.complete(level, entries), "entries": entries, "hardest": hardest, "steps": steps}
