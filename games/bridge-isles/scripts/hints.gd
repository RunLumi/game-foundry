extends RefCounted
## What the hint says (contract in hint_log.gd). A wrong bridge or buoy is named first; otherwise
## the next step of logic.gd with its reason. Every text is one of the fixed sentences below.

const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")

const REASONS := {
	"all": "This island needs every bridge it can still get.",
	"some": "Its other neighbors cannot take enough bridges, so one goes here.",
	"some2": "Its other neighbors cannot take enough bridges, so two go here.",
	"some_many": "Its other neighbors cannot take enough bridges. Build where the hint points.",
	"close": "A bridge here would cut these islands off from the rest.",
	"close2": "A second bridge here would cut these islands off from the rest.",
	"exit": "This is the only way from these islands to the rest.",
	"leave": "Without a bridge here, these islands would be cut off from the rest.",
}


## {"kind": "mistake"|"reveal"|"none", "cells": pairs, "area": islands, "entries": after the step,
##  "rule", "text", "reveal_text"}
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	for e in entries.size():
		var value := int(entries[e])
		var goal := int(solution[e])
		var fixed := entries.duplicate()
		if Rules.BUILT[value] > goal:
			fixed[e] = Rules.entry(goal, Rules.LIMIT[value])
			var text := "One bridge is enough here." if goal == 1 else "This bridge does not belong here."
			return _hint("mistake", [e], level["edges"][e], fixed, "", text, "")
		if Rules.LIMIT[value] < goal:
			fixed[e] = Rules.BUILT[value]
			var wrong := "This buoy is wrong: a second bridge goes here." if Rules.BUILT[value] > 0 else "This buoy is wrong: a bridge goes here."
			return _hint("mistake", [e], level["edges"][e], fixed, "", wrong, "")
	var step := Logic.next_step(level, entries)
	if step.is_empty():
		return _hint("none", [], [], entries, "", "Every island is joined", "")
	var rule: String = step["rule"]
	var after := "The step is made."
	if rule == "some" and step["add"].size() > 1:
		rule = "some_many"
	elif rule == "some" and step["add"].values()[0] == 2:
		rule = "some2"
	elif rule == "close":
		var most: int = step["limit"].values()[0]
		after = "The buoy means: no second bridge here." if most == 1 else "The buoy means: no bridge here."
		if most == 1:
			rule = "close2"
	var pairs: Array = step["add"].keys() + step["limit"].keys()
	return _hint("reveal", pairs, step["isles"], Logic.apply(entries, step), step["rule"], REASONS[rule], after)


static func _hint(kind: String, cells: Array, area: Array, after: Array, rule: String, text: String, said: String) -> Dictionary:
	return {"kind": kind, "cells": cells, "area": area.duplicate(), "entries": after, "rule": rule,
		"text": str(TranslationServer.translate(text)), "reveal_text": str(TranslationServer.translate(said)) if said != "" else ""}
