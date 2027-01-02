extends RefCounted
## The rules of Cluster Clear, with no screen in them.
##
## A tray is an Array of columns from left to right; a column is an Array of glass kinds
## (0 to 4) from the bottom up. A column that empties is taken out, so the tray never has a
## gap. A group is two or more pieces of one kind that touch side by side or one on top of the
## other, never only at a corner. Taking a group lets the pieces above fall and the columns to
## the right slide left. A cell is Vector2i(column, row), row 0 at the bottom.

const KINDS := 5
## Added when the last piece leaves the tray.
const CLEAR_BONUS := 100
const NEIGHBOURS: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]


static func copy(board: Array) -> Array:
	var out: Array = []
	for column in board:
		out.append((column as Array).duplicate())
	return out


## The kind at a cell, or -1 where there is no piece.
static func kind_at(board: Array, cell: Vector2i) -> int:
	if cell.x < 0 or cell.x >= board.size():
		return -1
	var column: Array = board[cell.x]
	if cell.y < 0 or cell.y >= column.size():
		return -1
	return int(column[cell.y])


## The piece at `cell` and every piece of its kind joined to it (one cell when it has no
## neighbour of its kind, none when the cell is empty).
static func group_at(board: Array, cell: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var kind := kind_at(board, cell)
	if kind < 0:
		return out
	var seen := {cell: true}
	var waiting: Array[Vector2i] = [cell]
	while not waiting.is_empty():
		var at: Vector2i = waiting.pop_back()
		out.append(at)
		for step in NEIGHBOURS:
			var next := at + step
			if not seen.has(next) and kind_at(board, next) == kind:
				seen[next] = true
				waiting.append(next)
	return out


## Every group that can be taken now (two pieces or more), each once.
static func groups(board: Array) -> Array:
	var out: Array = []
	var seen := {}
	for x in board.size():
		for y in (board[x] as Array).size():
			var cell := Vector2i(x, y)
			if seen.has(cell):
				continue
			var group := group_at(board, cell)
			for at in group:
				seen[at] = true
			if group.size() >= 2:
				out.append(group)
	return out


static func has_group(board: Array) -> bool:
	for x in board.size():
		var column: Array = board[x]
		for y in column.size():
			if y + 1 < column.size() and column[y] == column[y + 1]:
				return true
			if x + 1 < board.size():
				var right: Array = board[x + 1]
				if y < right.size() and column[y] == right[y]:
					return true
	return false


## The tray without `cells`: what is above them falls, and empty columns are taken out.
static func take(board: Array, cells: Array) -> Array:
	var gone := {}
	for cell in cells:
		gone[cell] = true
	var out: Array = []
	for x in board.size():
		var column: Array = []
		for y in (board[x] as Array).size():
			if not gone.has(Vector2i(x, y)):
				column.append(int(board[x][y]))
		if not column.is_empty():
			out.append(column)
	return out


static func pieces(board: Array) -> int:
	var n := 0
	for column in board:
		n += (column as Array).size()
	return n


## How many pieces of each kind are left.
static func counts(board: Array) -> Array[int]:
	var out: Array[int] = []
	out.resize(KINDS)
	out.fill(0)
	for column in board:
		for kind in column:
			out[int(kind)] += 1
	return out


## The kinds that have exactly one piece left. A single piece can never be taken, so a tray
## with one of these can no longer be emptied.
static func alone(board: Array) -> Array[int]:
	var out: Array[int] = []
	var n := counts(board)
	for kind in KINDS:
		if n[kind] == 1:
			out.append(kind)
	return out


## What a group of `size` pieces is worth.
static func points(size: int) -> int:
	return maxi(size, 0) * maxi(size - 1, 0)


static func equal(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for x in a.size():
		var left: Array = a[x]
		var right: Array = b[x]
		if left.size() != right.size():
			return false
		for y in left.size():
			if int(left[y]) != int(right[y]):
				return false
	return true


## True when `data` (read back from a save) is a tray of at most `width` by `height`.
static func is_tray(data: Variant, width: int, height: int) -> bool:
	if not data is Array or (data as Array).size() > width:
		return false
	for column in data:
		if not column is Array or (column as Array).is_empty() or (column as Array).size() > height:
			return false
		for kind in column:
			if not (kind is int or kind is float) or float(kind) != floorf(float(kind)):
				return false
			if int(kind) < 0 or int(kind) >= KINDS:
				return false
	return true
