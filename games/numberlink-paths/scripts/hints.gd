extends RefCounted
## What the hint says (contract in hint_log.gd): which track has to go back, otherwise the next square
## of a line and why no other will do. The same three reasons chose the boards
## (tools/levelgen/numberlink_books.cpp), so they never run out. tests/test_hints.gd checks each
## sentence against the board it is said about.

const Rules = preload("res://scripts/rules.gd")
const AHEAD := 12  # forced squares looked ahead

const WRONG := "Line %d goes wrong after the ring. Take it back to there."
const ONE_WAY := "Line %d has only one way on."
const EMPTY := "Any other way for line %d leaves a square empty for good."
const SHUT := "Any other way for line %d shuts a line in."
const NEXT := "Any other way for line %d goes wrong at once."
const LATER := "Any other way for line %d gets stuck a few squares later."
const PLAIN := "Line %d goes this way."
const DRAWN := "Good. Line %d goes on from here."
const JOINED := "Line %d is joined."


## {"kind": "mistake"|"reveal"|"none", "cells": [ring], "crossed": squares that will not do,
##  "line", "arm", "path": the arm after the step, "text", "reveal_text"}
static func next_hint(level: Dictionary, lines: Array) -> Dictionary:
	if Rules.complete(level, lines):
		return {"kind": "none", "cells": [], "crossed": [], "line": -1, "arm": 0, "path": [], "text": "", "reveal_text": ""}
	var wrong := mistake(level, lines)
	if not wrong.is_empty() and not level.get("single", true):
		# A board of 1.0 with more than one answer: another right way is not a mistake.
		var other := finish(level, lines)
		if other.is_empty():
			wrong = _first_wrong(level, lines)
		else:
			level = level.merged({"answer": other.map(func(l: Array) -> Array: return l[0])}, true)
			wrong = {}
	if not wrong.is_empty():
		return _hint("mistake", wrong["line"], wrong["arm"], wrong["path"], [], WRONG, "")
	var found := reason(level, lines)
	var k: int = found["line"]
	var arm: int = found["arm"]
	var path: Array = lines[k][arm] + [found["to"]]
	var ring: int = found["to"]
	# The second press draws on for as long as this end has a single way.
	var after := Rules.draw(level, lines, k, arm, path)
	while not Rules.is_joined(after[k]):
		var state := _state(level, after)
		var ways := _ways(level, state, k, arm)
		if ways.size() != 1:
			break
		path = path + [ways[0]]
		after = Rules.draw(level, after, k, arm, path)
	var out := _hint("reveal", k, arm, path, found["crossed"], found["text"], JOINED if Rules.is_joined(after[k]) else DRAWN)
	out["cells"] = [ring]
	return out


static func _hint(kind: String, k: int, arm: int, path: Array, crossed: Array, text: String, after: String) -> Dictionary:
	return {"kind": kind, "cells": [path[-1]], "crossed": crossed, "line": k, "arm": arm, "path": path,
		"text": str(TranslationServer.translate(text)) % (k + 1),
		"reveal_text": "" if after == "" else str(TranslationServer.translate(after)) % (k + 1)}


## The first arm that leaves the one solution of the board, with the part of it that is right; {} when
## all is well. A joined line that is wrong keeps the part from its first stop.
static func mistake(level: Dictionary, lines: Array) -> Dictionary:
	for k in lines.size():
		for arm in 2:
			var right: Array = level["answer"][k].duplicate()
			if arm == 1:
				right.reverse()
			var drawn: Array = lines[k][arm]
			for i in drawn.size():
				if i >= right.size() or drawn[i] != right[i]:
					return {"line": k, "arm": arm, "path": drawn.slice(0, i)}
	return {}


# ── boards with more than one answer ────────────────────────────────────────
## The lines carried on to a finished board, [] when that cannot be.
static func finish(level: Dictionary, lines: Array) -> Array:
	if Rules.complete(level, lines):
		return lines
	var steps: Array = []
	var start := _state(level, lines)
	if broken(level, start) != "" or not _search(level, start, steps):
		return []
	var out := lines
	for step in steps:
		out = Rules.draw(level, out, step[0], step[1], out[step[0]][step[1]] + [step[2]])
	return out


static func _search(level: Dictionary, state: Dictionary, steps: Array) -> bool:
	var best: Array = []
	for k in state["ends"].size():
		if state["done"][k]:
			continue
		for arm in 2:
			var ways := _ways(level, state, k, arm)
			if best.is_empty() or ways.size() < best[2].size():
				best = [k, arm, ways]
	if best.is_empty():
		return not state["at"].has(-1)
	for to in best[2]:
		var next := {"at": state["at"].duplicate(), "ends": state["ends"].duplicate(true), "done": state["done"].duplicate()}
		_go(next, best[0], best[1], to)
		if broken(level, next) != "":
			continue
		steps.append([best[0], best[1], to])
		if _search(level, next, steps):
			return true
		steps.pop_back()
	return false


## Lays the drawn squares one by one, line after line, and finds the last moment at which the board
## could still be finished. A longer track never makes more possible, so halving finds it.
static func _first_wrong(level: Dictionary, lines: Array) -> Dictionary:
	var laid: Array = []
	for k in lines.size():
		for arm in 2:
			for size in range(2, lines[k][arm].size() + 1):
				laid.append([k, arm, size])
	var part := func(count: int) -> Array:
		var out := Rules.blank(level)
		for step in laid.slice(0, count):
			out = Rules.draw(level, out, step[0], step[1], lines[step[0]][step[1]].slice(0, step[2]))
		return out
	var good := 0
	var bad := laid.size()
	while bad - good > 1:
		var middle := (good + bad) / 2
		if finish(level, part.call(middle)).is_empty():
			bad = middle
		else:
			good = middle
	var step: Array = laid[bad - 1]
	return {"line": step[0], "arm": step[1], "path": lines[step[0]][step[1]].slice(0, step[2] - 1)}


# ── reasons ─────────────────────────────────────────────────────────────────
## The simplest step that can be justified: {"line", "arm", "to", "crossed", "text"}.
static func reason(level: Dictionary, lines: Array) -> Dictionary:
	var state := _state(level, lines)
	for depth in 3:
		for k in lines.size():
			if state["done"][k]:
				continue
			for arm in 2:
				var ways := _ways(level, state, k, arm)
				if depth == 0:
					if ways.size() == 1:
						return {"line": k, "arm": arm, "to": ways[0], "crossed": [], "text": ONE_WAY}
					continue
				var good: Array = []
				var bad: Array = []
				var kinds := {}
				for to in ways:
					var fault := _fault(level, state, k, arm, to, depth == 2)
					if fault == "":
						good.append(to)
						if good.size() > 1:
							break
					else:
						bad.append(to)
						kinds[fault] = true
				if good.size() == 1 and not bad.is_empty():
					var text := LATER
					if depth == 1:
						text = NEXT if kinds.size() > 1 else (EMPTY if kinds.has("empty") else SHUT)
					return {"line": k, "arm": arm, "to": good[0], "crossed": bad, "text": text}
	# Not met on any board from any right position tried in the tests; the answer is still right.
	for k in lines.size():
		if not state["done"][k]:
			return {"line": k, "arm": 0, "to": level["answer"][k][lines[k][0].size()], "crossed": [], "text": PLAIN}
	return {}


static func _state(level: Dictionary, lines: Array) -> Dictionary:
	return {"at": Rules.owners(level, lines),
		"ends": lines.map(func(l: Array) -> Array: return [l[0][-1], l[0][-1] if l[1].is_empty() else l[1][-1]]),
		"done": lines.map(Rules.is_joined)}


static func _ways(level: Dictionary, state: Dictionary, k: int, arm: int) -> Array:
	var ends: Array = state["ends"][k]
	var at: PackedInt32Array = state["at"]
	var out: Array = []
	for q in level["near"][ends[arm]]:
		if at[q] < 0 or q == ends[1 - arm]:
			out.append(q)
	return out


static func _go(state: Dictionary, k: int, arm: int, to: int) -> void:
	if to == state["ends"][k][1 - arm]:
		state["done"][k] = true
	else:
		state["at"][to] = k
		state["ends"][k][arm] = to


## "" when nothing is seen to go wrong, otherwise "empty" (a square no track can go through) or
## "shut" (a line whose ends cannot meet), or "later" when it shows only after forced squares.
static func _fault(level: Dictionary, before: Dictionary, k: int, arm: int, to: int, ahead: bool) -> String:
	var state := {"at": before["at"].duplicate(), "ends": before["ends"].duplicate(true), "done": before["done"].duplicate()}
	_go(state, k, arm, to)
	var fault := broken(level, state)
	if fault != "" or not ahead:
		return fault
	for n in AHEAD:
		if not _forced(level, state):
			return ""
		if broken(level, state) != "":
			return "later"
	return ""


static func _forced(level: Dictionary, state: Dictionary) -> bool:
	for k in state["ends"].size():
		if state["done"][k]:
			continue
		for arm in 2:
			var ways := _ways(level, state, k, arm)
			if ways.size() == 1:
				_go(state, k, arm, ways[0])
				return true
	return false


static func broken(level: Dictionary, state: Dictionary) -> String:
	var at: PackedInt32Array = state["at"]
	var near: Array = level["near"]
	var ends_at := {}
	for k in state["ends"].size():
		if not state["done"][k]:
			for arm in 2:
				if _ways(level, state, k, arm).is_empty():
					return "shut"
				ends_at[state["ends"][k][arm]] = k
	var room := PackedInt32Array()
	room.resize(at.size())
	room.fill(-1)
	var rooms := 0
	for c in at.size():
		if at[c] >= 0:
			continue
		var exits := 0
		var heads: Array = []
		for q in near[c]:
			if at[q] < 0:
				exits += 1
			elif ends_at.has(q):
				exits += 1
				heads.append(ends_at[q])
		if exits < 2 or exits == 2 and heads.size() == 2 and heads[0] != heads[1]:
			return "empty"
		if room[c] < 0:
			var todo := [c]
			room[c] = rooms
			while not todo.is_empty():
				for q in near[todo.pop_back()]:
					if at[q] < 0 and room[q] < 0:
						room[q] = rooms
						todo.append(q)
			rooms += 1
	var served := {}
	for k in state["ends"].size():
		if state["done"][k]:
			continue
		var ends: Array = state["ends"][k]
		var meets: bool = ends[1] in near[ends[0]]
		for p in near[ends[0]]:
			for q in near[ends[1]]:
				if at[p] < 0 and at[q] < 0 and room[p] == room[q]:
					meets = true
					served[room[p]] = true
		if not meets:
			return "shut"
	return "" if served.size() == rooms else "empty"
