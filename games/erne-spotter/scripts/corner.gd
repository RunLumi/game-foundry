extends RefCounted
## One corner being filled: the grid, what is typed, the word in hand and how each word was
## solved. Pure, so every rule can be tested without a screen.

const Grid = preload("res://scripts/grid.gd")
const Spotter = preload("res://scripts/spotter.gd")

var size := Vector2i.ZERO
var words: Array = []  # {"word", "x", "y", "across", "found", "wrong", "peeked", "gifted", "cells": [Vector2i]}
var cells := {}  # Vector2i -> {"answer", "typed", "locked", "peeked", "by": word index or -1}
var active := 0  # index of the word in hand
var cursor := Vector2i.ZERO


func setup(built: Dictionary) -> void:
	size = Vector2i(built["w"], built["h"])
	words.clear()
	cells.clear()
	for p in built["words"]:
		var step := Grid.ACROSS if p["across"] else Grid.DOWN
		var list: Array = []
		for i in String(p["word"]).length():
			var c: Vector2i = Vector2i(p["x"], p["y"]) + step * i
			list.append(c)
			if not cells.has(c):
				cells[c] = {"answer": String(p["word"])[i], "typed": "", "locked": false, "peeked": false, "by": -1}
		words.append({"word": p["word"], "x": p["x"], "y": p["y"], "across": p["across"],
			"found": false, "wrong": false, "peeked": false, "gifted": false, "cells": list})
	active = 0
	cursor = words[0]["cells"][0] if not words.is_empty() else Vector2i.ZERO


func done() -> bool:
	return not words.is_empty() and words.all(func(w: Dictionary) -> bool: return w["found"])


func found_count() -> int:
	return words.filter(func(w: Dictionary) -> bool: return w["found"]).size()


func word() -> Dictionary:
	return words[active]


func words_at(cell: Vector2i) -> Array:
	var out: Array = []
	for i in words.size():
		if (words[i]["cells"] as Array).has(cell):
			out.append(i)
	return out


## A tap on a square: its word takes over. Tapping the square in hand again, where two words
## cross, turns to the other one.
func select_cell(cell: Vector2i) -> void:
	var here := words_at(cell)
	if here.is_empty():
		return
	if cell == cursor and here.size() > 1 and here.has(active):
		var other: int = here[(here.find(active) + 1) % here.size()]
		# A found word takes no letters: the second tap never strands the keys on one.
		if not words[other]["found"] or words[active]["found"]:
			active = other
	elif not here.has(active) or (words[active]["found"] and here.any(func(i: int) -> bool: return not words[i]["found"])):
		var open: Array = here.filter(func(i: int) -> bool: return not words[i]["found"])
		active = open[0] if not open.is_empty() else here[0]
	cursor = cell


func select_word(index: int) -> void:
	active = posmod(index, words.size())
	cursor = _first_gap(active)


## The next (or previous) word still to be found; stays put when none is.
func step_word(direction: int) -> void:
	for k in range(1, words.size() + 1):
		var i := posmod(active + direction * k, words.size())
		if not words[i]["found"]:
			select_word(i)
			return


func _first_gap(index: int) -> Vector2i:
	var list: Array = words[index]["cells"]
	for c in list:
		if not cells[c]["locked"] and cells[c]["typed"] == "":
			return c
	for c in list:
		if not cells[c]["locked"]:
			return c
	return list[0]


## Puts a letter at the cursor (or the next open square of the word). Returns what happened:
## {"cell": where it went or null, "found": [word indexes], "wrong": true when the word in
## hand is now full and not right}.
func type_letter(letter: String) -> Dictionary:
	var out := {"cell": null, "found": [], "wrong": false}
	var w := word()
	if w["found"]:
		return out
	var list: Array = w["cells"]
	var i := list.find(cursor)
	if i < 0:
		i = 0
	while i < list.size() and cells[list[i]]["locked"]:
		i += 1
	if i >= list.size():
		cursor = _first_gap(active)
		i = list.find(cursor)
		if cells[cursor]["locked"]:
			return out
	var cell: Vector2i = list[i]
	cells[cell]["typed"] = letter.to_upper()
	cells[cell]["by"] = active
	out["cell"] = cell
	# Move on to the next open square.
	var j := i + 1
	while j < list.size() and cells[list[j]]["locked"]:
		j += 1
	cursor = list[j] if j < list.size() else cell
	_check(out, cell)
	return out


func _full(index: int) -> bool:
	return (words[index]["cells"] as Array).all(func(c: Vector2i) -> bool: return cells[c]["typed"] != "")


func _right(index: int) -> bool:
	return (words[index]["cells"] as Array).all(func(c: Vector2i) -> bool: return cells[c]["typed"] == cells[c]["answer"])


## Looks at the words through `cell`. The word in hand is marked wrong when it is full, not right
## and at least one of its wrong letters was typed for it: a letter left by a neighbour's wrong
## guess is shown, but not held against this word. A crossing word filled by accident is not
## marked either.
func _check(out: Dictionary, cell: Vector2i) -> void:
	for i in words_at(cell):
		if words[i]["found"] or not _full(i):
			continue
		if _right(i):
			words[i]["found"] = true
			for c in words[i]["cells"]:
				cells[c]["locked"] = true
			out["found"].append(i)
		elif i == active:
			out["wrong"] = true
			if (words[i]["cells"] as Array).any(func(c: Vector2i) -> bool: return cells[c]["typed"] != cells[c]["answer"] and cells[c]["by"] == i):
				words[i]["wrong"] = true


## True while the word in hand is full and not right.
func shows_wrong() -> bool:
	var w := word()
	return not w["found"] and _full(active) and not _right(active)


## Clears the square at the cursor, or steps back and clears the one before.
func erase() -> bool:
	var w := word()
	if w["found"]:
		return false
	var list: Array = w["cells"]
	var i := list.find(cursor)
	if i >= 0 and not cells[cursor]["locked"] and cells[cursor]["typed"] != "":
		cells[cursor]["typed"] = ""
		cells[cursor]["by"] = -1
		return true
	var j := i - 1
	while j >= 0 and cells[list[j]]["locked"]:
		j -= 1
	if j < 0:
		return false
	cursor = list[j]
	cells[cursor]["typed"] = ""
	cells[cursor]["by"] = -1
	return true


## Shows one letter of the word in hand: the square at the cursor if it is not right yet,
## else the first that is not. The word then counts as helped and comes back soon.
func peek() -> Dictionary:
	var out := {"cell": null, "found": [], "wrong": false}
	var w := word()
	if w["found"]:
		return out
	var list: Array = w["cells"]
	var target := cursor
	if not list.has(target) or cells[target]["typed"] == cells[target]["answer"]:
		var open: Array = list.filter(func(c: Vector2i) -> bool: return cells[c]["typed"] != cells[c]["answer"])
		if open.is_empty():
			return out
		target = open[0]
	var entry: Dictionary = cells[target]
	entry["typed"] = entry["answer"]
	entry["locked"] = true
	entry["peeked"] = true
	entry["by"] = -1
	words[active]["peeked"] = true
	out["cell"] = target
	var i := list.find(target)
	var j := i + 1
	while j < list.size() and cells[list[j]]["locked"]:
		j += 1
	cursor = list[j] if j < list.size() else _first_gap(active)
	_check(out, target)
	# A crossing word the peek happened to finish was not typed to the end by the player.
	for k in out["found"]:
		if k != active:
			words[k]["gifted"] = true
	return out


## How word `index` was solved. Without help and at least half typed while it was in hand:
## clean. With a peek or a wrong fill: missed. Otherwise its crossings, or a peek in another
## word, did the work.
func outcome(index: int) -> String:
	var w: Dictionary = words[index]
	if w["peeked"] or w["wrong"]:
		return Spotter.MISSED
	if w["gifted"]:
		return Spotter.PASSED
	var own := (w["cells"] as Array).filter(func(c: Vector2i) -> bool: return cells[c]["by"] == index).size()
	return Spotter.CLEAN if own * 2 >= (w["cells"] as Array).size() else Spotter.PASSED


## What a save file keeps of a corner in progress.
func to_dict() -> Dictionary:
	var typed := {}
	for c in cells:
		var e: Dictionary = cells[c]
		if e["typed"] != "":
			typed["%d,%d" % [c.x, c.y]] = [e["typed"], e["locked"], e["peeked"], e["by"]]
	var list: Array = []
	for w in words:
		list.append({"word": w["word"], "x": w["x"], "y": w["y"], "across": w["across"],
			"found": w["found"], "wrong": w["wrong"], "peeked": w["peeked"], "gifted": w["gifted"]})
	return {"w": size.x, "h": size.y, "words": list, "typed": typed, "active": active,
		"cursor": [cursor.x, cursor.y]}


## Restores a corner from to_dict(). False when the data does not make a whole corner.
func from_dict(data: Variant, known: Callable) -> bool:
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("words")) != TYPE_ARRAY or data["words"].is_empty():
		return false
	var built := {"w": _number(data.get("w")), "h": _number(data.get("h")), "words": []}
	if built["w"] < 1 or built["h"] < 1 or built["w"] > 12 or built["h"] > 12:
		return false
	for p in data["words"]:
		if typeof(p) != TYPE_DICTIONARY or typeof(p.get("word")) != TYPE_STRING or not known.call(p["word"]):
			return false
		var across := _yes(p.get("across"))
		var at := Vector2i(_number(p.get("x")), _number(p.get("y")))
		var end: Vector2i = at + (Grid.ACROSS if across else Grid.DOWN) * (String(p["word"]).length() - 1)
		if at.x < 0 or at.y < 0 or end.x >= built["w"] or end.y >= built["h"]:
			return false
		built["words"].append({"word": p["word"], "x": at.x, "y": at.y, "across": across})
	var letters := Grid.letters(built)
	for p in built["words"]:
		var step := Grid.ACROSS if p["across"] else Grid.DOWN
		for i in String(p["word"]).length():
			if letters[Vector2i(p["x"], p["y"]) + step * i] != String(p["word"])[i]:
				return false
	setup(built)
	var typed: Variant = data.get("typed", {})
	if typeof(typed) == TYPE_DICTIONARY:
		for key in typed:
			var parts := String(key).split(",")
			var v: Variant = typed[key]
			if parts.size() != 2 or typeof(v) != TYPE_ARRAY or v.size() != 4:
				continue
			var c := Vector2i(int(parts[0]), int(parts[1]))
			if cells.has(c) and typeof(v[0]) == TYPE_STRING:
				cells[c]["typed"] = String(v[0]).left(1).to_upper()
				cells[c]["locked"] = _yes(v[1])
				cells[c]["peeked"] = _yes(v[2])
				cells[c]["by"] = _number(v[3])
				if cells[c]["locked"]:
					cells[c]["typed"] = cells[c]["answer"]
	for i in words.size():
		var p: Dictionary = data["words"][i]
		words[i]["wrong"] = _yes(p.get("wrong"))
		words[i]["peeked"] = _yes(p.get("peeked"))
		words[i]["gifted"] = _yes(p.get("gifted"))
		if _full(i) and _right(i):
			words[i]["found"] = true
			for c in words[i]["cells"]:
				cells[c]["locked"] = true
	active = clampi(_number(data.get("active")), 0, words.size() - 1)
	var at_cursor: Variant = data.get("cursor", [])
	cursor = words[active]["cells"][0]
	if typeof(at_cursor) == TYPE_ARRAY and at_cursor.size() == 2:
		var c := Vector2i(_number(at_cursor[0]), _number(at_cursor[1]))
		if (words[active]["cells"] as Array).has(c):
			cursor = c
	return true


static func _yes(v: Variant) -> bool:
	return typeof(v) == TYPE_BOOL and v


static func _number(v: Variant) -> int:
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(v)) and absf(float(v)) < 1000000.0 else -1
