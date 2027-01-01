extends RefCounted
## Solves a board the way a person does, one reason at a time, for any size from 4 to 7.
## No guessing: every step is one of the reasons in KINDS and can be said in a sentence, so a
## board this file finishes has exactly one answer and never needs trial and error.
## explain() returns the shortest line of thought it finds to the next number.
##
## A set of numbers is a bit mask: bit (d - 1) stands for the number d.

const Rules = preload("res://scripts/rules.gd")
## place: given (a cage of one square), single, line (the only place in a row or column)
## cut:   clue (no way to fill the cage uses it), lock (the cage keeps it in one line), group (two
##        or three squares share as many numbers)
const KINDS := ["given", "single", "line", "clue", "lock", "group"]

static var _memo_level: Dictionary = {}
static var _memo: Dictionary = {}


## What never changes on a board: its lines, its cages and every way to fill each cage.
static func prepare(level: Dictionary) -> Dictionary:
	if not _memo.is_empty() and is_same(level, _memo_level):
		return _memo
	var n := int(level["size"])
	var cages: Array = []
	var cage_of: Array = []
	cage_of.resize(n * n)
	for i in level["cages"].size():
		var cage: Dictionary = level["cages"][i]
		cages.append({"cells": cage["cells"], "fills": fills(cage, n)})
		for cell in cage["cells"]:
			cage_of[int(cell)] = i
	_memo = {"n": n, "full": (1 << n) - 1, "lines": Rules.lines(n), "cages": cages, "cage_of": cage_of}
	_memo_level = level
	return _memo


## Every way to fill a cage: the clue is met and no number repeats in a row or column.
static func fills(cage: Dictionary, n: int) -> Array:
	var out: Array = []
	_fill(cage, n, [], out)
	return out


static func _fill(cage: Dictionary, n: int, so_far: Array, out: Array) -> void:
	var cells: Array = cage["cells"]
	var at := so_far.size()
	if at == cells.size():
		if Rules.meets(cage, so_far):
			out.append(so_far.duplicate())
		return
	for d in range(1, n + 1):
		var clash := false
		for k in at:
			if so_far[k] == d and Rules.same_line(int(cells[k]), int(cells[at]), n):
				clash = true
				break
		if clash:
			continue
		so_far.append(d)
		_fill(cage, n, so_far, out)
		so_far.pop_back()


## The different sets of numbers that fill a cage, smallest first, for the tray: [[1, 5], [2, 4]].
static func sets(cage: Dictionary, n: int) -> Array:
	var out: Array = []
	for fill in fills(cage, n):
		var sorted: Array = fill.duplicate()
		sorted.sort()
		if not out.has(sorted):
			out.append(sorted)
	out.sort()
	return out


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


# ── state ───────────────────────────────────────────────────────────────────
## cands: what is left for each square. by: "cell * 16 + number" -> the step that took it away
## (missing when the row or column took it: that needs no words).
static func _start(level: Dictionary, entries: Array) -> Dictionary:
	var p := prepare(level)
	var s := {"p": p, "grid": entries.duplicate(), "cands": [], "steps": [], "by": {}}
	for cell in entries.size():
		s["cands"].append(p["full"])
	for cell in entries.size():
		if int(entries[cell]) > 0:
			_put(s, cell, int(entries[cell]))
	return s


static func _put(s: Dictionary, cell: int, value: int) -> void:
	var bit := 1 << (value - 1)
	s["grid"][cell] = value
	s["cands"][cell] = bit
	var n: int = s["p"]["n"]
	for line in [s["p"]["lines"][cell / n], s["p"]["lines"][n + cell % n]]:
		for other in line:
			if other != cell:
				s["cands"][other] &= ~bit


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
	var n: int = p["n"]
	var out: Array = []
	for cage in p["cages"]:
		if cage["cells"].size() == 1 and int(s["grid"][int(cage["cells"][0])]) == 0:
			out.append({"kind": "given", "cell": int(cage["cells"][0]), "value": int(cage["fills"][0][0]), "line": -1})
	if not out.is_empty():
		return out
	for cell in s["grid"].size():
		if int(s["grid"][cell]) == 0 and count(s["cands"][cell]) == 1:
			out.append({"kind": "single", "cell": cell, "value": int(digits(s["cands"][cell])[0]), "line": -1})
	for index in p["lines"].size():
		var line: Array = p["lines"][index]
		for d in range(1, n + 1):
			var bit := 1 << (d - 1)
			var spot := -1
			var many := false
			for cell in line:
				if s["cands"][cell] & bit:
					many = spot >= 0
					spot = cell
					if many:
						break
			if not many and spot >= 0 and int(s["grid"][spot]) == 0:
				out.append({"kind": "line", "cell": spot, "value": d, "line": index})
	return out


static func _live(s: Dictionary, cage: Dictionary) -> Array:
	var out: Array = []
	var cells: Array = cage["cells"]
	for fill in cage["fills"]:
		var ok := true
		for k in cells.size():
			if not (s["cands"][int(cells[k])] & (1 << (int(fill[k]) - 1))):
				ok = false
				break
		if ok:
			out.append(fill)
	return out


static func _cut_by_clues(s: Dictionary) -> bool:
	var changed := false
	for i in s["p"]["cages"].size():
		var cage: Dictionary = s["p"]["cages"][i]
		var cells: Array = cage["cells"]
		if cells.size() == 1:
			continue
		var live := _live(s, cage)
		for k in cells.size():
			var cell := int(cells[k])
			if int(s["grid"][cell]) > 0:
				continue
			var used := 0
			for fill in live:
				used |= 1 << (int(fill[k]) - 1)
			if _cut(s, {"kind": "clue", "cage": i, "line": -1, "area": cells}, [[cell, s["cands"][cell] & ~used]]):
				changed = true
	return changed


static func _cut_by_locks(s: Dictionary) -> bool:
	var p: Dictionary = s["p"]
	var n: int = p["n"]
	var changed := false
	for i in p["cages"].size():
		var cage: Dictionary = p["cages"][i]
		var cells: Array = cage["cells"]
		if cells.size() == 1:
			continue
		var live := _live(s, cage)
		for index in 2 * n:
			var inside: Array = []
			for k in cells.size():
				if (int(cells[k]) / n if index < n else int(cells[k]) % n + n) == index:
					inside.append(k)
			if inside.size() < 2:
				continue
			var always: int = p["full"]
			for fill in live:
				var here := 0
				for k in inside:
					here |= 1 << (int(fill[k]) - 1)
				always &= here
			for d in digits(always):
				var cuts: Array = []
				for cell in p["lines"][index]:
					if not cells.has(cell) and int(s["grid"][cell]) == 0:
						cuts.append([cell, 1 << (d - 1)])
				if _cut(s, {"kind": "lock", "cage": i, "line": index, "digit": d, "area": cells}, cuts):
					changed = true
	return changed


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
	return _cut(s, {"kind": "group", "cage": -1, "line": index, "mask": mask, "area": cells}, cuts)


## The numbers that can go down now, after as few cuts as possible; [] when no reason is left.
static func _advance(s: Dictionary) -> Array:
	while true:
		var ready := _placements(s)
		if not ready.is_empty():
			return ready
		if _cut_by_clues(s):
			continue
		if _cut_by_locks(s):
			continue
		if not _cut_by_groups(s):
			return []
	return []


# ── the line of thought ─────────────────────────────────────────────────────
## Steps to the next number, the last one places it; [] when the board is full or no reason is left.
static func explain(level: Dictionary, entries: Array) -> Array:
	var s := _start(level, entries)
	var best: Array = []
	for place in _advance(s):
		var chain := _chain(s, place)
		if best.is_empty() or chain.size() < best.size():
			best = chain
		if best.size() == 1:
			break
	return best


## Only the cuts this number needs, each with only the numbers it needs, in the order they were made.
static func _chain(s: Dictionary, place: Dictionary) -> Array:
	var need := {}  # step index -> {cell: mask}
	var now: int = s["steps"].size()
	if place["kind"] == "single":
		for d in range(1, int(s["p"]["n"]) + 1):
			if d != place["value"]:
				_want(s, need, place["cell"], d, now)
	elif place["kind"] == "line":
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
		var cuts: Array = []
		for cell in need[index]:
			cuts.append([cell, need[index][cell]])
		step["cuts"] = cuts
		out.append(step)
	var last := place.duplicate()
	last["area"] = _area(s, place)
	out.append(last)
	return out


static func _area(s: Dictionary, place: Dictionary) -> Array:
	return s["p"]["lines"][place["line"]] if place["kind"] == "line" else [place["cell"]]


static func _want(s: Dictionary, need: Dictionary, cell: int, d: int, before: int) -> void:
	var index := int(s["by"].get(cell * 16 + d, -1))
	if index >= 0 and index < before:
		var row: Dictionary = need.get_or_add(index, {})
		row[cell] = int(row.get(cell, 0)) | (1 << (d - 1))


static func _need_of_step(s: Dictionary, need: Dictionary, index: int) -> void:
	var step: Dictionary = s["steps"][index]
	match step["kind"]:
		"clue":
			var cage: Dictionary = s["p"]["cages"][step["cage"]]
			for cell in need[index].keys():
				var k: int = cage["cells"].find(cell)
				for d in digits(need[index][cell]):
					for fill in cage["fills"]:
						if int(fill[k]) == d:
							_kill(s, need, cage, fill, index, cell)
		"lock":
			var cage: Dictionary = s["p"]["cages"][step["cage"]]
			var n: int = s["p"]["n"]
			for fill in cage["fills"]:
				var kept := false
				for k in fill.size():
					var cell := int(cage["cells"][k])
					if int(fill[k]) == step["digit"] and (cell / n if step["line"] < n else cell % n + n) == step["line"]:
						kept = true
				if not kept:
					_kill(s, need, cage, fill, index, -1)
		"group":
			for cell in step["area"]:
				for d in range(1, int(s["p"]["n"]) + 1):
					if not (int(step["mask"]) & (1 << (d - 1))):
						_want(s, need, cell, d, index)


## Why this way to fill the cage was impossible when step `index` was made: a row or column if one
## says so, then a cut that is needed anyway, then the earliest cut.
static func _kill(s: Dictionary, need: Dictionary, cage: Dictionary, fill: Array, index: int, skip: int) -> void:
	var best := index
	var best_cell := -1
	var best_digit := 0
	for k in fill.size():
		var cell := int(cage["cells"][k])
		var d := int(fill[k])
		if cell == skip or _basic_allows(s, cell, d) == false:
			if cell != skip:
				return
			continue
		var by := int(s["by"].get(cell * 16 + d, -1))
		if by < 0 or by >= index:
			continue
		if need.has(by) and int(need[by].get(cell, 0)) & (1 << (d - 1)):
			return
		if by < best:
			best = by
			best_cell = cell
			best_digit = d
	if best_cell >= 0:
		_want(s, need, best_cell, best_digit, index)


## Whether the numbers on the board, by row and column alone, still allow d here.
static func _basic_allows(s: Dictionary, cell: int, d: int) -> bool:
	if int(s["grid"][cell]) > 0:
		return int(s["grid"][cell]) == d
	var n: int = s["p"]["n"]
	for line in [s["p"]["lines"][cell / n], s["p"]["lines"][n + cell % n]]:
		for other in line:
			if int(s["grid"][other]) == d:
				return false
	return true


# ── whole boards ────────────────────────────────────────────────────────────
## {"solved", "grid", "score", "clue", "lock", "group"}: how a whole board goes, for the generator
## and the tests. The score counts the reasons, the harder ones more.
static func solve(level: Dictionary, entries: Array = []) -> Dictionary:
	var s := _start(level, Rules.blank(level) if entries.is_empty() else entries)
	var rounds := 0
	while s["grid"].has(0):
		var ready := _advance(s)
		if ready.is_empty():
			break
		rounds += 1
		for place in ready:
			if int(s["grid"][place["cell"]]) == 0:
				_put(s, place["cell"], place["value"])
	var out := {"solved": not s["grid"].has(0), "grid": s["grid"], "rounds": rounds, "clue": 0, "lock": 0, "group": 0}
	for step in s["steps"]:
		out[step["kind"]] += 1
	out["score"] = out["clue"] + 4 * out["lock"] + 7 * out["group"] + 2 * rounds
	return out
