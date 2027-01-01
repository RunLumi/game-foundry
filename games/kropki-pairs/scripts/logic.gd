extends RefCounted
## Solves a board the way a person does, one reason at a time. Only tied beads are known; the others
## hang anywhere. No guessing: every step is one of KINDS and can be said in a sentence, so a board
## this file finishes has exactly one answer. explain() gives a short line of thought to the next bead.
##
## A set of numbers is a bit mask: bit (d - 1) stands for the number d. `known` has 0 where nothing
## is known yet.

const Rules = preload("res://scripts/rules.gd")
## place: single (one number left), line (the only place of a row or column)
## cut:   pair (a mark between two places), trio (two marks in one line together), group (two or
##        three places share as many numbers)
const KINDS := ["single", "line", "pair", "trio", "group"]

static var _memo_level: Dictionary = {}
static var _memo: Dictionary = {}


## What never changes on a board: lines, marks as masks, and three places in a row with their marks.
static func prepare(level: Dictionary) -> Dictionary:
	if not _memo.is_empty() and is_same(level, _memo_level):
		return _memo
	var n: int = level["size"]
	var partners := {}  # dot -> for every number the mask of numbers that may stand beside it
	for dot in ["w", "b", "."]:
		partners[dot] = []
		for a in range(1, n + 1):
			var mask := 0
			for b in range(1, n + 1):
				if Rules.fits(dot, a, b):
					mask |= 1 << (b - 1)
			partners[dot].append(mask)
	var at := {}
	for edge in level["edges"]:
		at[Vector2i(edge[0], edge[1])] = edge[2]
	var trios: Array = []
	var lines := Rules.lines(n)
	for index in lines.size():
		var line: Array = lines[index]
		for i in n - 2:
			trios.append([line[i], line[i + 1], line[i + 2], at[Vector2i(line[i], line[i + 1])], at[Vector2i(line[i + 1], line[i + 2])], index])
	_memo = {"n": n, "full": (1 << n) - 1, "lines": lines, "partners": partners, "edges": level["edges"], "trios": trios}
	_memo_level = level
	return _memo


static func count(mask: int) -> int:
	var c := 0
	while mask:
		mask &= mask - 1
		c += 1
	return c


static func digits(mask: int) -> Array:
	var out: Array = []
	for d in range(1, 10):
		if mask & (1 << (d - 1)):
			out.append(d)
	return out


## What is known for sure: beads tied from the start or by the player.
static func known_of(level: Dictionary, entries: Array, knots: Array) -> Array:
	var out: Array = []
	for cell in entries.size():
		out.append(int(entries[cell]) if int(knots[cell]) > 0 or level["tied"].has(cell) else 0)
	return out


# ── state ───────────────────────────────────────────────────────────────────
## cands: what is left for each place. by: "cell * 16 + number" -> the step that took it away
## (missing when a tied bead of the row or column took it: that needs no words).
static func _start(level: Dictionary, known: Array) -> Dictionary:
	var p := prepare(level)
	var s := {"p": p, "grid": known.duplicate(), "cands": [], "steps": [], "by": {}}
	for cell in known.size():
		s["cands"].append(p["full"])
	for cell in known.size():
		if int(known[cell]) > 0:
			_put(s, cell, int(known[cell]))
	return s


static func _put(s: Dictionary, cell: int, value: int) -> void:
	var bit := 1 << (value - 1)
	s["grid"][cell] = value
	var n: int = s["p"]["n"]
	for line in [s["p"]["lines"][cell / n], s["p"]["lines"][n + cell % n]]:
		for other in line:
			if other != cell:
				s["cands"][other] &= ~bit
	s["cands"][cell] = bit


static func _cut(s: Dictionary, step: Dictionary, cuts: Array) -> bool:
	var real: Array = []
	for pair in cuts:
		var gone: int = s["cands"][pair[0]] & int(pair[1])
		if gone:
			real.append([pair[0], gone])
	if real.is_empty():
		return false
	step["cuts"] = real
	var index: int = s["steps"].size()
	s["steps"].append(step)
	for pair in real:
		s["cands"][pair[0]] &= ~int(pair[1])
		for d in digits(pair[1]):
			s["by"][int(pair[0]) * 16 + d] = index
	return true


# ── finding steps ───────────────────────────────────────────────────────────
static func _placements(s: Dictionary) -> Array:
	var p: Dictionary = s["p"]
	var out: Array = []
	for cell in s["grid"].size():
		if int(s["grid"][cell]) == 0 and count(s["cands"][cell]) == 1:
			out.append({"kind": "single", "cell": cell, "value": int(digits(s["cands"][cell])[0]), "line": -1})
	for index in p["lines"].size():
		for d in range(1, int(p["n"]) + 1):
			var spot := -1
			var spots := 0
			for cell in p["lines"][index]:
				if s["cands"][cell] & (1 << (d - 1)):
					spot = cell
					spots += 1
			if spots == 1 and int(s["grid"][spot]) == 0:
				out.append({"kind": "line", "cell": spot, "value": d, "line": index})
	return out


static func _cut_by_pairs(s: Dictionary) -> bool:
	var changed := false
	for edge in s["p"]["edges"]:
		for way in [[edge[0], edge[1]], [edge[1], edge[0]]]:
			if int(s["grid"][way[0]]) > 0:
				continue
			var can := 0
			for d in digits(s["cands"][way[1]]):
				can |= s["p"]["partners"][edge[2]][d - 1]
			if _cut(s, {"kind": "pair", "dot": edge[2], "line": -1, "area": way}, [[way[0], s["cands"][way[0]] & ~can]]):
				changed = true
	return changed


## Three places in a row, two marks: the numbers that no way to fill all three uses.
static func _cut_by_trios(s: Dictionary) -> bool:
	var changed := false
	for trio in s["p"]["trios"]:
		var used := [0, 0, 0]
		for way in _ways(s["p"], trio, s["cands"]):
			for k in 3:
				used[k] |= 1 << (way[k] - 1)
		for k in 3:
			if int(s["grid"][trio[k]]) == 0 and _cut(s, {"kind": "trio", "trio": trio, "line": trio[5], "area": trio.slice(0, 3)}, [[trio[k], s["cands"][trio[k]] & ~used[k]]]):
				changed = true
	return changed


static func _ways(p: Dictionary, trio: Array, cands: Array) -> Array:
	var out: Array = []
	for b in digits(cands[trio[1]]):
		for a in digits(cands[trio[0]] & p["partners"][trio[3]][b - 1]):
			for c in digits(cands[trio[2]] & p["partners"][trio[4]][b - 1]):
				if a != c:
					out.append([a, b, c])
	return out


static func _cut_by_groups(s: Dictionary) -> bool:
	var changed := false
	for index in s["p"]["lines"].size():
		var open: Array = s["p"]["lines"][index].filter(func(c: int) -> bool: return int(s["grid"][c]) == 0)
		for a in open.size():
			for b in range(a + 1, open.size()):
				changed = _group(s, index, open, [open[a], open[b]]) or changed
				for c in range(b + 1, open.size()):
					changed = _group(s, index, open, [open[a], open[b], open[c]]) or changed
	return changed


static func _group(s: Dictionary, index: int, open: Array, cells: Array) -> bool:
	if open.size() <= cells.size():
		return false
	var mask := 0
	for cell in cells:
		mask |= s["cands"][cell]
	if count(mask) != cells.size():
		return false
	var cuts: Array = []
	for cell in open:
		if not cells.has(cell):
			cuts.append([cell, mask])
	return _cut(s, {"kind": "group", "line": index, "mask": mask, "area": cells}, cuts)


## The beads that are sure now, after as few cuts as possible; [] when no reason is left.
static func _advance(s: Dictionary) -> Array:
	while true:
		var ready := _placements(s)
		if not ready.is_empty():
			return ready
		if not (_cut_by_pairs(s) or _cut_by_trios(s) or _cut_by_groups(s)):
			return []
	return []


# ── the line of thought ─────────────────────────────────────────────────────
## Steps to the next bead, the last one names it; [] when all is known or no reason is left.
## `entries` are the beads as they hang: a bead that still has to move comes before one that is
## already in its place.
static func explain(level: Dictionary, known: Array, entries: Array = []) -> Array:
	var s := _start(level, known)
	var ready := _advance(s)
	if not entries.is_empty():
		var moving := ready.filter(func(p: Dictionary) -> bool: return int(entries[p["cell"]]) != p["value"])
		if not moving.is_empty():
			ready = moving
	var best: Array = []
	for place in ready:
		var chain := _chain(s, place)
		if best.is_empty() or chain.size() < best.size():
			best = chain
		if best.size() == 1:
			break
	return best


## Only the cuts this bead needs, each with only the numbers it needs, in the order they were made.
static func _chain(s: Dictionary, place: Dictionary) -> Array:
	var need := {}  # step index -> {cell: mask}
	var now: int = s["steps"].size()
	if place["kind"] == "single":
		for d in range(1, int(s["p"]["n"]) + 1):
			if d != place["value"]:
				_want(s, need, place["cell"], d, now)
	else:
		for cell in s["p"]["lines"][place["line"]]:
			if cell != place["cell"]:
				_want(s, need, cell, place["value"], now)
	for index in range(now - 1, -1, -1):
		if need.has(index):
			_need_of_step(s, need, index)
	var out: Array = []
	var order: Array = need.keys()
	order.sort()
	for index in order:
		var step: Dictionary = s["steps"][index].duplicate()
		step["cuts"] = need[index].keys().map(func(c: int) -> Array: return [c, need[index][c]])
		out.append(step)
	var last := place.duplicate()
	last["area"] = s["p"]["lines"][place["line"]] if place["kind"] == "line" else [place["cell"]]
	out.append(last)
	return out


static func _want(s: Dictionary, need: Dictionary, cell: int, d: int, before: int) -> void:
	var index := int(s["by"].get(cell * 16 + d, -1))
	if index >= 0 and index < before:
		var row: Dictionary = need.get_or_add(index, {})
		row[cell] = int(row.get(cell, 0)) | (1 << (d - 1))


## The earlier cuts that a cut stands on.
static func _need_of_step(s: Dictionary, need: Dictionary, index: int) -> void:
	var step: Dictionary = s["steps"][index]
	var p: Dictionary = s["p"]
	match step["kind"]:
		"pair":
			for cell in need[index].keys():
				for d in digits(need[index][cell]):
					for other in digits(p["partners"][step["dot"]][d - 1]):
						_want(s, need, step["area"][1], other, index)
		"trio":
			var trio: Array = step["trio"]
			var all := {trio[0]: p["full"], trio[1]: p["full"], trio[2]: p["full"]}
			for cell in need[index].keys():
				for d in digits(need[index][cell]):
					# every way with d here is blocked by a number some earlier cut took away
					var only := all.duplicate()
					only[cell] = 1 << (d - 1)
					for b in digits(only[trio[1]]):
						for a in digits(only[trio[0]] & p["partners"][trio[3]][b - 1]):
							for c in digits(only[trio[2]] & p["partners"][trio[4]][b - 1]):
								if a != c:
									_block(s, need, {trio[0]: a, trio[1]: b, trio[2]: c}, cell, index)
		"group":
			for cell in step["area"]:
				for d in digits(p["full"] & ~int(step["mask"])):
					_want(s, need, cell, d, index)


## One reason is enough to block a way: a tied bead if there is one, else one cut, best one that is
## needed anyway.
static func _block(s: Dictionary, need: Dictionary, way: Dictionary, from: int, index: int) -> void:
	var pick: Array = []
	for cell in way:
		if cell == from:
			continue
		var d: int = way[cell]
		if int(s["grid"][cell]) == d:
			continue
		var by := int(s["by"].get(cell * 16 + d, -1))
		if by < 0:
			if not (s["cands"][cell] & (1 << (d - 1))):
				return  # a tied bead says so
			continue
		if by < index and (pick.is_empty() or need.has(by) and not need.has(pick[2])):
			pick = [cell, d, by]
	if not pick.is_empty():
		_want(s, need, pick[0], pick[1], index)


## Plays all reasons to the end: {"solved", "grid"}.
static func solve(level: Dictionary) -> Dictionary:
	var blank: Array = []
	blank.resize(int(level["size"]) ** 2)
	blank.fill(0)
	var s := _start(level, known_of(level, level["start"], blank))
	while s["grid"].has(0):
		var ready := _advance(s)
		if ready.is_empty():
			break
		for place in ready:
			if int(s["grid"][place["cell"]]) == 0:
				_put(s, place["cell"], place["value"])
	return {"solved": not s["grid"].has(0), "grid": s["grid"]}
