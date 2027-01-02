extends RefCounted
## Answers "can this tray still be emptied?".
##
## A depth-first search over the taps, with two shortcuts that never change the answer: a
## position with exactly one piece of some kind is given up at once (that piece can never be
## taken), and a position already searched is not searched again. The search stops after a set
## number of positions or milliseconds, so there are three answers:
##   YES      a way was found, and `way` is it
##   NO       every order of taps was searched and none empties the tray
##   UNKNOWN  the search stopped before it could tell
##
## Inside, the tray is one flat array of `columns * rows` bytes, column by column from the
## bottom, 0 where there is no piece and kind + 1 where there is one.

const Rules = preload("res://scripts/rules.gd")

enum { YES, NO, UNKNOWN }

const LIMIT := 40000

var _rows := 0
var _cols := 0
var _left := 0
var _until := 0
var _cut := false
var _dead := {}
var _way: Array[Vector2i] = []


## {"answer": YES|NO|UNKNOWN, "way": Array[Vector2i] (taps, first first), "seen": positions}
static func search(board: Array, limit: int = LIMIT, millis: int = 0) -> Dictionary:
	var solver := new()
	return solver._run(board, limit, millis)


func _run(board: Array, limit: int, millis: int) -> Dictionary:
	_cols = board.size()
	for column in board:
		_rows = maxi(_rows, (column as Array).size())
	var flat := PackedByteArray()
	flat.resize(_cols * _rows)
	for x in _cols:
		var column: Array = board[x]
		for y in column.size():
			flat[x * _rows + y] = int(column[y]) + 1
	_left = limit
	_until = Time.get_ticks_msec() + millis if millis > 0 else 0
	var found := _walk(flat)
	_way.reverse()
	var answer: int = YES if found else (UNKNOWN if _cut else NO)
	return {"answer": answer, "way": _way, "seen": limit - _left}


func _walk(flat: PackedByteArray) -> bool:
	# The left column is the first to hold a piece, so an empty first cell is an empty tray.
	if flat.is_empty() or flat[0] == 0:
		return true
	var n := PackedInt32Array()
	n.resize(Rules.KINDS + 1)
	for value in flat:
		n[value] += 1
	var common := 1
	for value in range(1, Rules.KINDS + 1):
		if n[value] == 1:
			return false
		if n[value] > n[common]:
			common = value
	if _dead.has(flat):
		return false
	if _left <= 0 or (_until > 0 and (_left & 63) == 0 and Time.get_ticks_msec() > _until):
		_cut = true
		return false
	_left -= 1
	# The commonest kind is kept for last, so it can grow into large groups: this finds a way
	# far sooner on most trays. The order changes how fast an answer comes, never the answer.
	var seen := PackedByteArray()
	seen.resize(flat.size())
	var first: Array[PackedInt32Array] = []
	var later: Array[PackedInt32Array] = []
	var size := flat.size()
	for at in size:
		var kind := flat[at]
		if kind == 0 or seen[at] == 1:
			continue
		seen[at] = 1
		var group := PackedInt32Array([at])
		var done := 0
		while done < group.size():
			var c := group[done]
			done += 1
			var y := c % _rows
			if y > 0 and seen[c - 1] == 0 and flat[c - 1] == kind:
				seen[c - 1] = 1
				group.append(c - 1)
			if y + 1 < _rows and seen[c + 1] == 0 and flat[c + 1] == kind:
				seen[c + 1] = 1
				group.append(c + 1)
			if c - _rows >= 0 and seen[c - _rows] == 0 and flat[c - _rows] == kind:
				seen[c - _rows] = 1
				group.append(c - _rows)
			if c + _rows < size and seen[c + _rows] == 0 and flat[c + _rows] == kind:
				seen[c + _rows] = 1
				group.append(c + _rows)
		if group.size() >= 2:
			if kind == common:
				later.append(group)
			else:
				first.append(group)
	first.append_array(later)
	for group in first:
		if _walk(_without(flat, group)):
			_way.append(Vector2i(group[0] / _rows, group[0] % _rows))
			return true
		if _cut:
			return false
	_dead[flat] = true
	return false


## The flat tray without the cells of `group`: pieces fall, empty columns are skipped.
func _without(flat: PackedByteArray, group: PackedInt32Array) -> PackedByteArray:
	var gone := flat.duplicate()
	for c in group:
		gone[c] = 0
	var out := PackedByteArray()
	out.resize(flat.size())
	var to_column := 0
	for x in _cols:
		var base := x * _rows
		var height := 0
		for y in _rows:
			var value := gone[base + y]
			if value != 0:
				out[to_column * _rows + height] = value
				height += 1
		if height > 0:
			to_column += 1
	return out
