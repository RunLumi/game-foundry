extends RefCounted
## A person's method for the sliding puzzle, for any goal whose gap is bottom right. The board is
## solved in stages (one cell, or a pair of cells, at a time) and the cells already right act as
## walls. The last stage is the 3x3 block in the bottom right, solved by IDA*. Pure logic, no scene;
## no argument is changed.

const Rules = preload("res://scripts/rules.gd")
const FOUND := -1
const UNREACHED := 1 << 30
const SEARCH_LIMIT := 80


## The stages for side n. Each stage is the list of goal cells it places, in placing order.
static func stages(n: int) -> Array:
	var out: Array = []
	var row := 0
	var col := 0
	while n - row > 3 or n - col > 3:
		var line: Array = []
		if n - row >= n - col:
			for c in range(col, n):
				line.append(row * n + c)
			row += 1
		else:
			for r in range(row, n):
				line.append(r * n + col)
			col += 1
		out.append_array(_line_stages(line))
	out.append(_block_cells(n, n - 3, n - 3))
	return out


## The next push (as {"stage", "cells", "tiles", "pushes"}) or {} when the board is complete.
static func route(n: int, entries: Array, goal: Array) -> Dictionary:
	var all := stages(n)
	for s in range(all.size()):
		var cells: Array = all[s]
		if _stage_right(entries, goal, cells):
			continue
		var gap_path: Array
		if s == all.size() - 1:
			gap_path = _block_path(n, entries, goal)
		else:
			gap_path = _search_pairs(n, entries, goal, cells, _free_cells(all, s))
		var tiles: Array = []
		for cell in cells:
			if int(goal[cell]) != 0:
				tiles.append(int(goal[cell]))
		return {"stage": s, "cells": cells, "tiles": tiles, "pushes": _pushes(entries.find(0), gap_path)}
	return {}


## Every cell except the last two of a line alone, then the last two together.
static func _line_stages(line: Array) -> Array:
	var out: Array = []
	for i in range(line.size() - 2):
		out.append([line[i]])
	out.append([line[line.size() - 2], line[line.size() - 1]])
	return out


@warning_ignore("integer_division")
static func _block_cells(n: int, row: int, col: int) -> Array:
	var out: Array = []
	for i in range(9):
		out.append((row + i / 3) * n + col + i % 3)
	return out


## Cells not yet placed: every stage from `from` on.
static func _free_cells(all: Array, from: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	for s in range(from, all.size()):
		for cell in all[s]:
			out.append(int(cell))
	return out


static func _stage_right(entries: Array, goal: Array, cells: Array) -> bool:
	for cell in cells:
		if int(entries[cell]) != int(goal[cell]):
			return false
	return true


## Merges slides in one line and direction into one push that names the farthest cell.
static func _pushes(start_gap: int, gap_path: Array) -> Array:
	var out: Array = []
	var last_step := 0
	var prev := start_gap
	for cell in gap_path:
		var step := int(cell) - prev
		if not out.is_empty() and step == last_step:
			out[out.size() - 1] = int(cell)
		else:
			out.append(int(cell))
		last_step = step
		prev = int(cell)
	return out


## Shortest way, in slides, to put the stage's cells right with the other free cells as room.
## Returns the gap cell after each slide, in order.
static func _search_pairs(n: int, entries: Array, goal: Array, cells: Array, free: PackedInt32Array) -> Array:
	var m := free.size()
	var k := cells.size()
	var index := _index_of(n, free)
	var at := PackedInt32Array()
	at.resize(n * n)
	at.fill(-1)
	for i in range(m):
		at[int(entries[free[i]])] = i
	var p1 := 0
	var t1 := -1
	if k == 2:
		p1 = at[int(goal[cells[1]])]
		t1 = index[int(cells[1])]
	var begin: int = at[0] + m * at[int(goal[cells[0]])] + m * m * p1
	var found: Array = _pair_bfs(m, k, _neighbors(n, free, index), begin, index[int(cells[0])], t1)
	if found[0] < 0:
		return []
	return _trail(int(found[0]), begin, found[1], m, free)


## Breadth-first search over (gap, position of each wanted tile), coded as one int in free-cell
## indexes. Returns [goal code or -1, parent array].
@warning_ignore("integer_division")
static func _pair_bfs(m: int, k: int, nb: PackedInt32Array, begin: int, t0: int, t1: int) -> Array:
	var space := m * m * (m if k == 2 else 1)
	var parent := PackedInt32Array()
	parent.resize(space)
	parent.fill(-1)
	var queue := PackedInt32Array()
	queue.resize(space)
	parent[begin] = begin
	queue[0] = begin
	var head := 0
	var tail := 1
	while head < tail:
		var code: int = queue[head]
		head += 1
		var g := code % m
		var p0 := (code / m) % m
		var p1 := code / (m * m)
		if p0 == t0 and (k == 1 or p1 == t1):
			return [code, parent]
		for d in range(4):
			var x: int = nb[g * 4 + d]
			if x < 0:
				continue
			var np0 := g if p0 == x else p0
			var np1 := p1
			if k == 2 and p1 == x:
				np1 = g
			var next := x + m * np0 + m * m * np1
			if parent[next] == -1:
				parent[next] = code
				queue[tail] = next
				tail += 1
	return [-1, parent]


static func _trail(goal_code: int, begin: int, parent: PackedInt32Array, m: int, free: PackedInt32Array) -> Array:
	var out: Array = []
	var code := goal_code
	while code != begin:
		out.append(free[code % m])
		code = parent[code]
	out.reverse()
	return out


static func _index_of(n: int, free: PackedInt32Array) -> PackedInt32Array:
	var index := PackedInt32Array()
	index.resize(n * n)
	index.fill(-1)
	for i in range(free.size()):
		index[free[i]] = i
	return index


## Free-cell neighbours: four entries per free index (up, down, left, right), -1 when none.
@warning_ignore("integer_division")
static func _neighbors(n: int, free: PackedInt32Array, index: PackedInt32Array) -> PackedInt32Array:
	var nb := PackedInt32Array()
	nb.resize(free.size() * 4)
	for i in range(free.size()):
		var cell := free[i]
		var row := cell / n
		var col := cell % n
		nb[i * 4] = index[cell - n] if row > 0 else -1
		nb[i * 4 + 1] = index[cell + n] if row < n - 1 else -1
		nb[i * 4 + 2] = index[cell - 1] if col > 0 else -1
		nb[i * 4 + 3] = index[cell + 1] if col < n - 1 else -1
	return nb


## Gap cells for the 3x3 block in the bottom right. Labels: the tile whose goal is the
## i-th block cell is labelled i+1 and the gap 0, so the block's goal is 1..8 with the gap last.
@warning_ignore("integer_division")
static func _block_path(n: int, entries: Array, goal: Array) -> Array:
	var real := _block_cells(n, n - 3, n - 3)
	var label := PackedInt32Array()
	label.resize(n * n)
	label.fill(-1)
	for i in range(9):
		label[int(goal[real[i]])] = (i + 1) % 9
	var board: Array = []
	for i in range(9):
		board.append(label[int(entries[real[i]])])
	var out: Array = []
	for pos in _solve_block(board, [1, 2, 3, 4, 5, 6, 7, 8, 0]):
		out.append(real[int(pos)])
	return out


## Positions the gap moves to, in order, from `start` to `goal` (3x3 labels). Empty when unreachable.
static func _solve_block(start: Array, goal: Array) -> Array:
	# On an odd-width board two arrangements connect exactly when their tile sequences
	# (blank ignored) have the same inversion parity.
	if _inversions(start) % 2 != _inversions(goal) % 2:
		return []
	var goal_pos := _goal_positions(goal)
	var board := start.duplicate()
	var manhattan := _manhattan(board, goal_pos)
	var bound := manhattan + 2 * _conflicts(board, goal_pos)
	while bound < SEARCH_LIMIT:
		var path: Array = []
		var next := _search(board, goal_pos, 0, manhattan, bound, -1, path)
		if next == FOUND:
			return path
		if next >= UNREACHED:
			break
		bound = next
	return []


## Depth-first search within `bound`. Returns FOUND (path filled in) or the smallest estimate that
## exceeded the bound. `board` is restored on return unless the goal was found.
static func _search(board: Array, goal_pos: Array, g: int, manhattan: int, bound: int, came_from: int, path: Array) -> int:
	var h := manhattan + 2 * _conflicts(board, goal_pos)
	if g + h > bound:
		return g + h
	if h == 0:
		return FOUND
	var blank := board.find(0)
	var least := UNREACHED
	for direction in range(4):
		var tile_pos := _step(blank, direction)
		# Sliding the same tile straight back would only repeat the previous state.
		if tile_pos < 0 or tile_pos == came_from:
			continue
		var tile := int(board[tile_pos])
		var goal := int(goal_pos[tile])
		var delta := _distance(blank, goal) - _distance(tile_pos, goal)
		board[blank] = tile
		board[tile_pos] = 0
		path.append(tile_pos)
		var result := _search(board, goal_pos, g + 1, manhattan + delta, bound, blank, path)
		if result == FOUND:
			return FOUND
		path.pop_back()
		board[tile_pos] = tile
		board[blank] = 0
		least = mini(least, result)
	return least


static func _manhattan(board: Array, goal_pos: Array) -> int:
	var total := 0
	for i in range(board.size()):
		var tile := int(board[i])
		if tile != 0:
			total += _distance(i, int(goal_pos[tile]))
	return total


static func _distance(a: int, b: int) -> int:
	return absi(_row(a) - _row(b)) + absi(_col(a) - _col(b))


## Linear conflict: tiles in their goal line in reversed order, each cluster costing removals.
static func _conflicts(board: Array, goal_pos: Array) -> int:
	var removed := 0
	for line in range(3):
		removed += _line_removals(
			_in_line(board, goal_pos, line * 3, line, true),
			_in_line(board, goal_pos, line * 3 + 1, line, true),
			_in_line(board, goal_pos, line * 3 + 2, line, true))
		removed += _line_removals(
			_in_line(board, goal_pos, line, line, false),
			_in_line(board, goal_pos, line + 3, line, false),
			_in_line(board, goal_pos, line + 6, line, false))
	return removed


## Goal offset (column for a row, row for a column) of the tile at `pos` when it belongs in this
## line, else -1.
static func _in_line(board: Array, goal_pos: Array, pos: int, line: int, horizontal: bool) -> int:
	var tile := int(board[pos])
	if tile == 0:
		return -1
	var goal := int(goal_pos[tile])
	if horizontal:
		return _col(goal) if _row(goal) == line else -1
	return _row(goal) if _col(goal) == line else -1


## Fewest tile removals that clear the reversals among up to three tiles in one line (-1 = absent).
static func _line_removals(a: int, b: int, c: int) -> int:
	var inversions := 0
	if a >= 0 and b >= 0 and a > b:
		inversions += 1
	if a >= 0 and c >= 0 and a > c:
		inversions += 1
	if b >= 0 and c >= 0 and b > c:
		inversions += 1
	if inversions == 0:
		return 0
	return 2 if inversions == 3 else 1


static func _goal_positions(goal: Array) -> Array:
	var out: Array = []
	out.resize(goal.size())
	for i in range(goal.size()):
		out[int(goal[i])] = i
	return out


static func _inversions(board: Array) -> int:
	var count := 0
	for i in range(board.size()):
		for j in range(i + 1, board.size()):
			var a := int(board[i])
			var b := int(board[j])
			if a != 0 and b != 0 and a > b:
				count += 1
	return count


## Position after one step: 0 up, 1 down, 2 left, 3 right; -1 when the step leaves the block.
static func _step(p: int, direction: int) -> int:
	match direction:
		0:
			return p - 3 if _row(p) > 0 else -1
		1:
			return p + 3 if _row(p) < 2 else -1
		2:
			return p - 1 if _col(p) > 0 else -1
		_:
			return p + 1 if _col(p) < 2 else -1


@warning_ignore("integer_division")
static func _row(p: int) -> int:
	return p / 3


static func _col(p: int) -> int:
	return p % 3
