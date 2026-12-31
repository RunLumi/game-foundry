extends RefCounted
## Pure hint logic for Akari Evening (contract in hint_log.gd).
## Mistakes first: a lamp off the solution, or a cross note on a solution lamp.
## Otherwise the next named deduction from Logic (logic.gd): a lamp or a cross, with
## the house or dark square it is about. Every text is one of the fixed strings below.

const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")

const LAMP := 1
const CROSS := 2


static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	var n: int = Rules.size_of(level)
	var answer := {}
	for index in solution:
		answer[int(index)] = true
	for i in range(entries.size()):
		var value := int(entries[i])
		if value == LAMP and not answer.has(i):
			return _mistake(i, "This lamp does not belong here.")
		if value == CROSS and answer.has(i):
			return _mistake(i, "A lamp belongs under this cross.")
	var known := Logic.known_from(level, entries)
	var step := Logic.next_step(level, known)
	if step.is_empty():
		return _none()
	return _reveal(level, known, step, n)


static func _mistake(cell: int, text: String) -> Dictionary:
	return {"kind": "mistake", "cells": [cell], "area": [cell], "text": str(TranslationServer.translate(text)),
		"value": 0, "rule": "", "reveal_text": ""}


static func _none() -> Dictionary:
	return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every lamp is in place.")),
		"value": 0, "rule": "", "reveal_text": ""}


static func _reveal(level: Dictionary, known: Dictionary, step: Dictionary, n: int) -> Dictionary:
	var cell := int(step["cell"])
	var value := int(step["value"])
	var rule := str(step["rule"])
	var anchor := int(step["house"]) if int(step["house"]) >= 0 else int(step["square"])
	var area: Array = []
	if anchor >= 0 and anchor != cell:
		area.append(anchor)
	area.append(cell)
	var reveal_text := "A lamp goes here."
	if value == CROSS:
		reveal_text = "No lamp goes here, so a cross marks it."
	return {"kind": "reveal", "cells": [cell], "value": value, "area": area,
		"text": str(TranslationServer.translate(_reason(level, known, step, n))), "rule": rule,
		"reveal_text": str(TranslationServer.translate(reveal_text))}


static func _reason(level: Dictionary, known: Dictionary, step: Dictionary, n: int) -> String:
	var rule := str(step["rule"])
	var cell := int(step["cell"])
	var value := int(step["value"])
	if rule == "sides":
		var walls := Rules.wall_map(level)
		var free := 0
		for q in Rules.neighbors(int(step["house"]), n):
			if not walls.has(q) and not known.has(q):
				free += 1
		if free == 1:
			return "This house has one free side left, and it still needs a lamp."
		return "This house needs a lamp on every free side it has left."
	if rule == "only":
		if int(step["square"]) == cell:
			return "No other square can light this one."
		return "Only one square can still light this dark one."
	if rule == "short":
		return "A lamp here would leave this house without enough lamps."
	if rule == "cut":
		return "A lamp here would leave that square dark for good."
	if value == CROSS:
		return "Suppose a lamp stood here: the lamps after it would not fit."
	return "Suppose this square stayed empty: the lamps after it would not fit."
