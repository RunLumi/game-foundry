extends "res://tests/base.gd"
## Rules on literal boards: valid, line, push, home, complete, solvable. Arguments are never changed.
## Lines of 1, 2 and 3 tiles in all four directions on 4x4 boards. The search over the 3x3 graph is in
## test_rules_b.gd.

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const GOAL3 := [1, 2, 3, 4, 5, 6, 7, 8, 0]


func run() -> void:
	_valid()
	_literal()
	_lines_4x4()
	_arguments()
	_solvable_literal()


func _valid() -> void:
	expect(Rules.valid(3, GOAL3), "the goal of 3x3 is valid")
	expect(Rules.valid(3, [8, 7, 6, 5, 4, 3, 2, 1, 0]), "any order is valid")
	expect(Rules.valid(3, [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]), "whole floats are valid")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7]), "too short is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]), "too long is refused")
	expect(not Rules.valid(3, [0, 1, 1, 3, 4, 5, 6, 7, 8]), "a repeated tile is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, 9]), "a value past n*n-1 is refused")
	expect(not Rules.valid(3, [-1, 1, 2, 3, 4, 5, 6, 7, 8]), "a negative value is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, 1.5]), "a fraction is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, NAN]), "NaN is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, INF]), "infinity is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, "8"]), "text is refused")
	expect(not Rules.valid(3, [0, 1, 2, 3, 4, 5, 6, 7, null]), "null is refused")
	expect(not Rules.valid(3, "012345678"), "a string is refused")
	expect(not Rules.valid(3, null), "null board is refused")
	expect(not Rules.valid(3, {}), "a dictionary is refused")
	expect(not Rules.valid(4, GOAL3), "9 values are refused for a 4x4")


func _literal() -> void:
	var b := [1, 2, 3, 4, 0, 5, 6, 7, 8]
	expect(Rules.line(3, b, 1) == [1], "line: the tile above the gap")
	expect(Rules.line(3, b, 3) == [3], "line: the tile left of the gap")
	expect(Rules.line(3, b, 7) == [7], "line: the tile below the gap")
	expect(Rules.line(3, b, 0) == [], "line: a corner is not in line with the gap")
	expect(Rules.line(3, b, 4) == [], "line: the gap moves nothing")
	expect(Rules.push(3, b, 3) == [1, 2, 3, 0, 4, 5, 6, 7, 8], "push: the tile left of the gap moves right")
	expect(Rules.push(3, b, 0) == [], "push: a cell not in line is refused")
	var two := [1, 2, 3, 4, 5, 0, 6, 7, 8]
	expect(Rules.line(3, two, 3) == [4, 3], "line: two tiles, the one next to the gap first")
	expect(Rules.push(3, two, 3) == [1, 2, 3, 0, 4, 5, 6, 7, 8], "push: two tiles move one cell each")
	expect(Rules.push(3, GOAL3, 2) == [1, 2, 0, 4, 5, 3, 7, 8, 6], "push: a column of two moves down")
	expect(Rules.push(3, GOAL3, -1) == [] and Rules.push(3, GOAL3, 9) == [], "push: cells off the board are refused")
	expect(Rules.push(3, GOAL3, 8) == [], "push: the gap itself is refused")
	expect(Rules.home(b, GOAL3) == 4, "home: four tiles in place, the gap not counted")
	expect(Rules.home(GOAL3, GOAL3) == 8, "home: every tile of the goal is home")
	expect(Rules.complete(GOAL3, GOAL3), "complete: the goal is complete")
	expect(not Rules.complete(b, GOAL3), "complete: a board with a tile out is not")
	expect(not Rules.complete([], []), "complete: an empty board is not complete")


## The board with the gap at `gap` and the tiles 1, 2, ... in the other cells.
func _board_with_gap(n: int, gap: int) -> Array:
	var out: Array = []
	var next := 1
	for cell in n * n:
		if cell == gap:
			out.append(0)
		else:
			out.append(next)
			next += 1
	return out


## The cells a push moves, nearest the gap first, ending at `cell`; [] when not in line.
func _expected_line(n: int, gap: int, cell: int) -> Array:
	if cell == gap:
		return []
	var step := 0
	if cell / n == gap / n:
		step = 1 if cell > gap else -1
	elif cell % n == gap % n:
		step = n if cell > gap else -n
	else:
		return []
	var out: Array = []
	var at := gap + step
	while true:
		out.append(at)
		if at == cell:
			break
		at += step
	return out


func _expected_push(entries: Array, moving: Array) -> Array:
	var out := entries.duplicate()
	var gap := entries.find(0)
	for from in moving:
		out[gap] = entries[from]
		gap = from
	out[gap] = 0
	return out


func _lines_4x4() -> void:
	var n := 4
	for gap in n * n:
		var entries := _board_with_gap(n, gap)
		var gap_row := gap / n
		var gap_col := gap % n
		var in_line := {}
		for dir in DIRS:
			for k in range(1, 4):
				var row: int = gap_row + dir.y * k
				var col: int = gap_col + dir.x * k
				if row < 0 or row >= n or col < 0 or col >= n:
					continue
				var cell := row * n + col
				in_line[cell] = true
				var want := _expected_line(n, gap, cell)
				expect(want.size() == k, "4x4 gap %d, cell %d: a line of %d" % [gap, cell, k])
				expect(Rules.line(n, entries, cell) == want, "4x4 gap %d: line to %d" % [gap, cell])
				expect(Rules.push(n, entries, cell) == _expected_push(entries, want), "4x4 gap %d: push to %d" % [gap, cell])
		for cell in n * n:
			if not in_line.has(cell) and cell != gap:
				expect(Rules.line(n, entries, cell).is_empty(), "4x4 gap %d: cell %d is not in line" % [gap, cell])


func _arguments() -> void:
	var board := [1, 2, 3, 4, 0, 5, 6, 7, 8]
	var goal := GOAL3.duplicate()
	var before := board.duplicate()
	Rules.line(3, board, 3)
	Rules.push(3, board, 3)
	Rules.home(board, goal)
	Rules.complete(board, goal)
	Rules.solvable(3, board, goal)
	Rules.valid(3, board)
	expect(board == before, "no rule changes the board it is given")
	expect(goal == GOAL3, "no rule changes the goal it is given")


func _solvable_literal() -> void:
	expect(Rules.solvable(3, GOAL3, GOAL3), "3x3: the goal is solvable")
	expect(Rules.solvable(3, Rules.push(3, GOAL3, 5), GOAL3), "3x3: one slide from the goal is solvable")
	expect(not Rules.solvable(3, [2, 1, 3, 4, 5, 6, 7, 8, 0], GOAL3), "3x3: two tiles swapped with the gap in place is not")
	var goal15 := range(1, 16)
	goal15.append(0)
	expect(Rules.solvable(4, goal15, goal15), "4x4: the goal is solvable")
	expect(Rules.solvable(4, Rules.push(4, goal15, 11), goal15), "4x4: one slide from the goal is solvable")
	var swapped := goal15.duplicate()
	swapped[13] = 15
	swapped[14] = 14
	expect(not Rules.solvable(4, swapped, goal15), "4x4: 14 and 15 swapped is not solvable")
	var goal24 := range(1, 25)
	goal24.append(0)
	var swap24 := goal24.duplicate()
	swap24[0] = 2
	swap24[1] = 1
	expect(not Rules.solvable(5, swap24, goal24), "5x5: two tiles swapped is not solvable")
