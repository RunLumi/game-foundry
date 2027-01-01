extends RefCounted
## The rules of the game and nothing else. A board is square; its state is one list with a number for each
## square: 0 nothing, 1 painted, 2 marked as staying empty. The picture is done when the painted squares
## are right; marks are notes and never needed.

const PAINT := 1
const MARK := 2


static func blank(board: Dictionary) -> Array:
	var out := []
	out.resize(int(board["n"]) * int(board["n"]))
	out.fill(0)
	return out


## The lengths of the painted stretches, in order.
static func runs(line_state: Array) -> Array:
	var out := []
	var length := 0
	for v in line_state:
		if v == PAINT:
			length += 1
		elif length > 0:
			out.append(length)
			length = 0
	if length > 0:
		out.append(length)
	return out


static func squares(k: int, down: bool, n: int) -> Array:
	return range(k, n * n, n) if down else range(k * n, k * n + n)


static func line(state: Array, k: int, down: bool, n: int) -> Array:
	return squares(k, down, n).map(func(i: int) -> int: return state[i])


static func line_done(board: Dictionary, state: Array, k: int, down: bool) -> bool:
	return runs(line(state, k, down, board["n"])) == board["cols" if down else "rows"][k]


static func complete(board: Dictionary, state: Array) -> bool:
	for k in int(board["n"]):
		if not line_done(board, state, k, false) or not line_done(board, state, k, true):
			return false
	return true


## The state as a person reads it: in a line whose numbers are all painted, the rest counts as marked.
static func understood(board: Dictionary, state: Array) -> Array:
	var n: int = board["n"]
	var out := state.duplicate()
	for down in [false, true]:
		for k in n:
			if line_done(board, state, k, down):
				for i in squares(k, down, n):
					if out[i] == 0:
						out[i] = MARK
	return out


static func lines_done(board: Dictionary, state: Array) -> int:
	var count := 0
	for k in int(board["n"]):
		count += int(line_done(board, state, k, false)) + int(line_done(board, state, k, true))
	return count


## Which numbers of a line can be ticked off: read from both ends for as long as every square is decided,
## and all of them once the line is right.
static func ticked(numbers: Array, line_state: Array) -> Array:
	var out := numbers.map(func(_x: int) -> bool: return false)
	if runs(line_state) == numbers:
		return out.map(func(_x: bool) -> bool: return true)
	for back in [false, true]:
		var squares_: Array = line_state.duplicate()
		var wanted: Array = numbers.duplicate()
		if back:
			squares_.reverse()
			wanted.reverse()
		var at := 0
		for i in wanted.size():
			while at < squares_.size() and squares_[at] == MARK:
				at += 1
			var length := 0
			while at < squares_.size() and squares_[at] == PAINT:
				at += 1
				length += 1
			if length != wanted[i] or at < squares_.size() and squares_[at] == 0:
				break
			out[wanted.size() - 1 - i if back else i] = true
	return out


## One stroke of a finger: from the square where it began straight to the row or column of the square where
## it is. `tool` is PAINT or MARK. Beginning on a square that already has it takes it away instead. Only
## squares like the first one change, so a brush never runs over a mark.
static func stroke(board: Dictionary, before: Array, tool: int, from: int, to: int) -> Dictionary:
	var n: int = board["n"]
	var was: int = before[from]
	var put := 0 if was == tool else tool
	var a := Vector2i(from % n, from / n)
	var b := Vector2i(to % n, to / n)
	var gap := b - a
	var step := Vector2i(signi(gap.x), 0) if absi(gap.x) >= absi(gap.y) else Vector2i(0, signi(gap.y))
	var state := before.duplicate()
	var touched := []
	for i in maxi(absi(gap.x), absi(gap.y)) + 1:
		var at := a + step * i
		var cell := at.y * n + at.x
		if before[cell] == was:
			state[cell] = put
			touched.append(cell)
	return {"state": state, "touched": touched, "put": put, "down": step.x == 0 and step.y != 0}


## A state from a save, or [] when it does not belong to this board.
static func checked(board: Dictionary, raw: Variant) -> Array:
	var size: int = int(board["n"]) * int(board["n"])
	var values: Array = []
	if raw is String:
		for ch in raw:
			values.append(int(ch) if ch in "012" else -1)
	elif raw is Array:
		for v in raw:
			values.append(int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] and float(v) in [0.0, 1.0, 2.0] else -1)
	return values if values.size() == size and not values.has(-1) else []


static func packed(state: Array) -> String:
	return "".join(PackedStringArray(state.map(func(v: int) -> String: return str(v))))


static func is_blank(state: Array) -> bool:
	return state.all(func(v: int) -> bool: return v == 0)
