extends RefCounted
## Puts the line of thought of logic.gd into words, one sentence for each step.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const REASONS := {
	"mistake": "This number does not belong here. Press again to take it out.",
	"given": "A cage of one square: its number is the clue.",
	"basic": "Its row and column already have every other number.",
	"single": "Only one number is left for this square.",
	"line_row": "In this row only one square can still take %d.",
	"line_column": "In this column only one square can still take %d.",
	"clue_never": "With the clue %s, this square can never be %s.",
	"clue_now": "With the numbers around it, the clue %s leaves no room for %s here.",
	"lock_row": "This cage needs %d in this row. No other square of the row can have it.",
	"lock_column": "This cage needs %d in this column. No other square of the column can have it.",
	"group_row": "These squares share %s. No other square of the row can have them.",
	"group_column": "These squares share %s. No other square of the column can have them.",
}


## What to say and show, first thought first: [{"text", "cells", "area"}, ...]. The last one also has
## "cell" and "value": the number that goes down. [] when the board is done.
static func thoughts(level: Dictionary, entries: Array, solution: Array) -> Array:
	for cell in entries.size():
		if int(entries[cell]) > 0 and int(entries[cell]) != int(solution[cell]):
			return [{"text": I18n.t(REASONS["mistake"]), "cells": [cell], "area": [], "cell": cell, "value": 0}]
	var steps := Logic.explain(level, entries)
	var out: Array = []
	for step in steps:
		var cells: Array = [step["cell"]] if step.has("cell") else step["cuts"].map(func(cut: Array) -> int: return cut[0])
		var thought := {"text": _say(level, step, steps.size()), "cells": cells,
			"area": step["area"].filter(func(c: int) -> bool: return not cells.has(c))}
		if step.has("cell"):
			thought["cell"] = step["cell"]
			thought["value"] = step["value"]
		out.append(thought)
	return out


static func _say(level: Dictionary, step: Dictionary, steps: int) -> String:
	var way := "row" if int(step["line"]) < int(level["size"]) else "column"
	match step["kind"]:
		"given":
			return I18n.t(REASONS["given"])
		"single":
			return I18n.t(REASONS["basic" if steps == 1 else "single"])
		"line":
			return I18n.t(REASONS["line_" + way]) % step["value"]
		"lock":
			return I18n.t(REASONS["lock_" + way]) % step["digit"]
		"group":
			return I18n.t(REASONS["group_" + way]) % list(step["mask"])
	var cage: Dictionary = level["cages"][step["cage"]]
	return I18n.t(REASONS["clue_never" if _never(level, cage, step["cuts"]) else "clue_now"]) % [I18n.clue(Rules.label(cage)), list(step["cuts"][0][1])]


static func list(mask: int) -> String:
	return ", ".join(Logic.digits(mask).map(func(d: int) -> String: return str(d)))


## Whether the clue alone rules these numbers out, whatever stands around the cage.
static func _never(level: Dictionary, cage: Dictionary, cuts: Array) -> bool:
	for fill in Logic.fills(cage, int(level["size"])):
		for cut in cuts:
			if int(cut[1]) & (1 << (int(fill[cage["cells"].find(cut[0])]) - 1)):
				return false
	return true
