extends RefCounted
## What the hint says (contract in hint_log.gd). A wrong queen or cross is named first; otherwise
## the next step of logic.gd with its reason. Every text is one of the fixed sentences below.

const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")

const SINGLE := {
	"row": "This row has only one square left for its queen.",
	"column": "This column has only one square left for its queen.",
	"region": "This color has only one square left for its queen.",
}
const CUT := {
	"row": "A queen here would leave this row without a square.",
	"column": "A queen here would leave this column without a square.",
	"region": "A queen here would leave this color without a square.",
}
const INSIDE := {
	"region>row": "This color only has room in this row. The rest of the row is out.",
	"region>column": "This color only has room in this column. The rest of the column is out.",
	"row>region": "This row only has room in this color. The rest of the color is out.",
	"column>region": "This column only has room in this color. The rest of the color is out.",
}
const PAIR := {
	"region>row": "Two colors fill these two rows. The rest of these rows is out.",
	"region>column": "Two colors fill these two columns. The rest of these columns is out.",
	"row>region": "Two rows fill these two colors. The rest of these colors is out.",
	"column>region": "Two columns fill these two colors. The rest of these colors is out.",
}
const TRIPLE := {
	"region>row": "Three colors fill these three rows. The rest of these rows is out.",
	"region>column": "Three colors fill these three columns. The rest of these columns is out.",
	"row>region": "Three rows fill these three colors. The rest of these colors is out.",
	"column>region": "Three columns fill these three colors. The rest of these colors is out.",
}


## {"kind": "mistake"|"reveal"|"none", "cells", "area", "value", "rule", "text", "reveal_text"}
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	for i in entries.size():
		var value := int(entries[i])
		if value == Rules.QUEEN and not solution.has(i):
			return _hint("mistake", [i], [i], 0, "", "This queen does not belong here.", "")
		if value == Rules.CROSS and solution.has(i):
			return _hint("mistake", [i], [i], 0, "", "This cross is wrong: a queen goes here.", "")
	var step := Logic.next_step(level, entries)
	if step.is_empty():
		return _hint("none", [], [], 0, "", "Every queen is in place", "")
	var area: Array = []
	for unit in step["from"]:
		area.append_array(unit["cells"].filter(func(i: int) -> bool: return not area.has(i)))
	for unit in step["to"]:
		area.append_array(unit["cells"].filter(func(i: int) -> bool: return not area.has(i)))
	for i in step["cells"]:
		if not area.has(i):
			area.append(i)
	var after := "A queen goes here." if step["value"] == Rules.QUEEN else "Crosses mark the squares that are out."
	return _hint("reveal", step["cells"], area, step["value"], step["rule"], reason(step), after)


static func reason(step: Dictionary) -> String:
	var from: String = step["from"][0]["kind"]
	match step["rule"]:
		"single":
			return SINGLE[from]
		"cut":
			return CUT[from]
	var way: String = from + ">" + str(step["to"][0]["kind"])
	return {"inside": INSIDE, "pair": PAIR, "triple": TRIPLE}[step["rule"]][way]


static func _hint(kind: String, cells: Array, area: Array, value: int, rule: String, text: String, after: String) -> Dictionary:
	return {"kind": kind, "cells": cells, "area": area, "value": value, "rule": rule,
		"text": str(TranslationServer.translate(text)), "reveal_text": str(TranslationServer.translate(after)) if after != "" else ""}
