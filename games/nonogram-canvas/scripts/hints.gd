extends RefCounted
## The next step a person could find, with its reason. One row or column at a time: every way of placing its
## numbers is tried, and what all of them agree on is certain. Every board can be finished like this.
## Returns {"kind": "mistake" | "reveal" | "none", "cells", "value", "line", "down", "text", "reveal_text"}.

const Rules = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

static var _ways := {}


## Every placement of the numbers on n squares, each as the list of where its numbers begin.
static func ways(numbers: Array, n: int) -> Array:
	var key := "%s/%d" % [str(numbers), n]
	if not _ways.has(key):
		_ways[key] = _place(numbers, 0, 0, n)
	return _ways[key]


static func _place(numbers: Array, i: int, from: int, n: int) -> Array:
	if i == numbers.size():
		return [[]]
	var rest := 0
	for k in range(i + 1, numbers.size()):
		rest += int(numbers[k]) + 1
	var out := []
	for at in range(from, n - rest - int(numbers[i]) + 1):
		for more in _place(numbers, i + 1, at + int(numbers[i]) + 1, n):
			out.append([at] + more)
	return out


## What is certain in one line: {"on": places to paint, "off": places that stay empty, "count": ways that
## fit, "by": for each place to paint the one number that always covers it, or -1}. {} when nothing fits.
static func read_line(numbers: Array, line_state: Array) -> Dictionary:
	var n := line_state.size()
	var hits := []
	hits.resize(n)
	hits.fill(0)
	var by := []
	by.resize(n)
	by.fill(-2)
	var count := 0
	for way in ways(numbers, n):
		var cover := []
		cover.resize(n)
		cover.fill(-1)
		for i in numbers.size():
			for p in range(way[i], way[i] + int(numbers[i])):
				cover[p] = i
		var fits := true
		for p in n:
			if line_state[p] == Rules.PAINT and cover[p] < 0 or line_state[p] == Rules.MARK and cover[p] >= 0:
				fits = false
				break
		if not fits:
			continue
		count += 1
		for p in n:
			if cover[p] >= 0:
				hits[p] += 1
				by[p] = cover[p] if by[p] in [-2, cover[p]] else -1
	if count == 0:
		return {}
	var open := range(n).filter(func(p: int) -> bool: return line_state[p] == 0)
	return {"on": open.filter(func(p: int) -> bool: return hits[p] == count), "off": open.filter(func(p: int) -> bool: return hits[p] == 0),
		"count": count, "by": by}


static func wrong_squares(board: Dictionary, state: Array) -> Array:
	return range(state.size()).filter(func(i: int) -> bool:
		return state[i] == Rules.PAINT and board["answer"][i] == 0 or state[i] == Rules.MARK and board["answer"][i] == 1)


static func next_hint(board: Dictionary, state: Array) -> Dictionary:
	var wrong := wrong_squares(board, state)
	if not wrong.is_empty():
		return {"kind": "mistake", "cells": wrong, "value": 0, "line": -1, "down": false,
			"text": I18n.t("The ringed squares are not right. Press again to clear them."), "reveal_text": I18n.t("Cleared. Go on from here.")}
	if Rules.complete(board, state):
		return {"kind": "none"}
	state = Rules.understood(board, state)
	var best := {}
	for down in [false, true]:
		for k in int(board["n"]):
			var step := _step(board, state, k, down)
			if not step.is_empty() and (best.is_empty() or step["rank"] < best["rank"]):
				best = step
	return best if not best.is_empty() else {"kind": "none"}


## The best step in one line, or {}. Lower rank: easier to see.
static func _step(board: Dictionary, state: Array, k: int, down: bool) -> Dictionary:
	var n: int = board["n"]
	var numbers: Array = board["cols" if down else "rows"][k]
	var line_state := Rules.line(state, k, down, n)
	if Rules.runs(line_state) == numbers:
		return {}  # the rest stays empty, and no mark is needed for that
	var seen := read_line(numbers, line_state)
	if seen.is_empty() or seen["on"].is_empty() and seen["off"].is_empty():
		return {}
	var known := line_state.count(0) < n
	if seen["count"] == 1 and not seen["on"].is_empty():
		return _hint(board, k, down, seen["on"], Rules.PAINT, 1.0 if known else 0.0, _say(down, "Row %d: the numbers fit in only one way.", "Column %d: the numbers fit in only one way.") % (k + 1))
	var groups := {}
	for p in seen["on"]:
		if seen["by"][p] >= 0:
			groups.get_or_add(seen["by"][p], []).append(p)
	if not groups.is_empty():
		var keys := groups.keys()
		keys.sort_custom(func(a: int, b: int) -> bool: return groups[a].size() > groups[b].size())
		var places: Array = groups[keys[0]]
		return _hint(board, k, down, places, Rules.PAINT, (3.0 if known else 2.0) - places.size() * 0.01,
			_say(down, "Row %d: wherever the %d goes, it covers these squares.", "Column %d: wherever the %d goes, it covers these squares.") % [k + 1, numbers[keys[0]]])
	if not seen["on"].is_empty():
		return _hint(board, k, down, seen["on"], Rules.PAINT, 5.0, _say(down, "Row %d: these squares are painted whichever way the numbers go.", "Column %d: these squares are painted whichever way the numbers go.") % (k + 1))
	return _hint(board, k, down, seen["off"], Rules.MARK, 4.0 - seen["off"].size() * 0.01,
		_say(down, "Row %d: no number reaches these squares. They stay empty.", "Column %d: no number reaches these squares. They stay empty.") % (k + 1))


static func _say(down: bool, row: String, column: String) -> String:
	return I18n.t(column) if down else I18n.t(row)


static func _hint(board: Dictionary, k: int, down: bool, places: Array, value: int, rank: float, text: String) -> Dictionary:
	var at := Rules.squares(k, down, board["n"])
	return {"kind": "reveal", "cells": places.map(func(p: int) -> int: return at[p]), "value": value, "line": k, "down": down, "rank": rank,
		"text": text, "reveal_text": I18n.t("Painted. Go on from here.") if value == Rules.PAINT else I18n.t("Marked. Go on from here.")}
