extends RefCounted
## Puts the line of thought of logic.gd into words, one sentence for each step.

const I18n = preload("res://scripts/i18n.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const REASONS := {
	"mistake": "This bead cannot stay here. Press again to untie it.",
	"basic": "The tied beads around it leave only %d for this place.",
	"single": "Now only %d is left for this place.",
	"line_row": "In this row only one place can still take %d.",
	"line_column": "In this column only one place can still take %d.",
	"pair_w": "The white pearl means one apart. That rules out %s here.",
	"pair_b": "The black pearl means double. That rules out %s here.",
	"pair_.": "No pearl: not one apart, not double. That rules out %s here.",
	"trio": "These three places must fit together. That rules out %s here.",
	"group_row": "These places share %s. No other place in the row can have them.",
	"group_column": "These places share %s. No other place in the column can have them.",
}
## A longer line of thought than MOST is cut to its last steps, and the hint says so.
const LONG := "A long line of thought leads here. These are its last steps."
const MOST := 6


## What to say and show, first thought first: [{"text", "cells", "area"}, ...]. The last one also has
## "cell" and "value": the bead that belongs there, or 0 to untie. [] when the board is done.
static func thoughts(level: Dictionary, entries: Array, knots: Array, solution: Array) -> Array:
	for cell in entries.size():
		if int(knots[cell]) > 0 and int(entries[cell]) != int(solution[cell]):
			return [{"text": I18n.t(REASONS["mistake"]), "cells": [cell], "area": [], "cell": cell, "value": 0}]
	var known := Logic.known_of(level, entries, knots)
	var steps := Logic.explain(level, known, entries)
	if steps.size() == 1 and steps[0]["kind"] == "single":  # show the beads that say so
		var n: int = level["size"]
		steps[0]["area"] = range(known.size()).filter(func(c: int) -> bool: return known[c] > 0 and Rules.same_line(c, steps[0]["cell"], n))
	var out: Array = []
	if steps.size() > MOST:
		out.append({"text": I18n.t(LONG), "cells": [steps[-1]["cell"]], "area": []})
		steps = steps.slice(1 - MOST)
	for step in steps:
		var cells: Array = [step["cell"]] if step.has("cell") else step["cuts"].map(func(cut: Array) -> int: return cut[0])
		var thought := {"text": _say(level, step, steps.size()), "cells": cells,
			"area": step["area"].filter(func(c: int) -> bool: return not cells.has(c))}
		if step["kind"] == "group":  # the sentence speaks of the places that share; the others lie in the shade
			thought["area"] = cells
			thought["cells"] = step["area"]
		if step.has("cell"):
			thought["cell"] = step["cell"]
			thought["value"] = step["value"]
		out.append(thought)
	return out


static func _say(level: Dictionary, step: Dictionary, steps: int) -> String:
	var way := "row" if int(step["line"]) < int(level["size"]) else "column"
	match step["kind"]:
		"single":
			return I18n.t(REASONS["basic" if steps == 1 else "single"]) % step["value"]
		"line":
			return I18n.t(REASONS["line_" + way]) % step["value"]
		"pair":
			return I18n.t(REASONS["pair_" + step["dot"]]) % list(step["cuts"][0][1])
		"trio":
			return I18n.t(REASONS["trio"]) % list(step["cuts"][0][1])
	return I18n.t(REASONS["group_" + way]) % list(step["mask"])


static func list(mask: int) -> String:
	return ", ".join(Logic.digits(mask).map(func(d: int) -> String: return str(d)))
