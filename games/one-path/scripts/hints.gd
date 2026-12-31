extends RefCounted
## What the hint says (contract in hint_log.gd): how far to go back when the sign can no longer be
## finished, otherwise the next line and why it, not another, comes next. Every text is one of the
## fixed sentences below, and each is true of the board it is said about (tests/test_rules.gd).

const Rules = preload("res://scripts/rules.gd")

const START_ANY := "Every dot here has an even number of lines. Start anywhere."
const START_ODD := "Two dots have an odd number of lines. One is the start, the other the end."
const START_THIS := "From this dot every line can be lit."
const WRONG_START := "This start cannot light every line. Begin at another dot."
const GO_BACK := "From here some lines stay dark. Go back to the ringed dot."
const ONLY := "Only one free line is left at this dot."
const FREE := "Every free line works here. This is one of them."
const CUT := "Lines with a cross have to wait. Take one now and there is no way back to the rest."
const WAIT := "Lines with a cross have to wait. Take one now and some lines stay dark."
const STARTED := "Good. Now go on from this dot."
const STEPPED := "This line is lit. Go on from here."


## {"kind": "mistake"|"reveal"|"none", "cells": [dot], "crossed": lines, "keep": dots of the path that
## stay, "text", "reveal_text"}
static func next_hint(level: Dictionary, path: Array) -> Dictionary:
	if Rules.complete(level, path):
		return _hint("none", [], [], path.size(), "", "")
	if path.is_empty():
		var starts := Rules.starts(level)
		var text := START_THIS
		if starts.size() == level["points"].size():
			text = START_ANY if Rules.odd_dots(level).is_empty() else START_THIS
		elif starts.size() == 2 and starts.all(func(v: int) -> bool: return v in Rules.odd_dots(level)):
			text = START_ODD
		return _hint("reveal", [level["path"][0]], [], 0, text, STARTED)
	if not Rules.can_finish(level, path):
		var keep := path.size() - 1
		while keep > 0 and not Rules.can_finish(level, path.slice(0, keep)):
			keep -= 1
		if keep == 0:
			return _hint("mistake", [path[0]], [], 0, WRONG_START, "")
		return _hint("mistake", [path[keep - 1]], [], keep, GO_BACK, "")
	return _step(level, path)


static func _step(level: Dictionary, path: Array) -> Dictionary:
	var rest := Rules.left(level, path)
	var good: Array = []
	var bad: Array = []
	var all_cut := true
	for way in Rules.ways(level, rest, path[-1]):
		if Rules.can_finish(level, path + [way[1]]):
			good.append(way)
		else:
			bad.append(way[0])
			all_cut = all_cut and _cuts(level, rest, way)
	var text := FREE
	if good.size() + bad.size() == 1:
		text = ONLY
	elif not bad.is_empty():
		text = CUT if all_cut else WAIT
	return _hint("reveal", [good[0][1]], bad, path.size(), text, STEPPED)


## True when taking a line leaves lines behind that nothing joins to where one then stands.
static func _cuts(level: Dictionary, rest: PackedInt32Array, way: Array) -> bool:
	var after := rest.duplicate()
	after[way[0]] -= 1
	var seen := Rules.reached(level, after, way[1])
	for i in after.size():
		if after[i] > 0 and not seen.has(level["edges"][i][0]):
			return true
	return false


static func _hint(kind: String, cells: Array, crossed: Array, keep: int, text: String, after: String) -> Dictionary:
	return {"kind": kind, "cells": cells, "crossed": crossed, "keep": keep,
		"text": str(TranslationServer.translate(text)) if text != "" else "",
		"reveal_text": str(TranslationServer.translate(after)) if after != "" else ""}
