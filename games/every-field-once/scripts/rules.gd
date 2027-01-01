extends RefCounted
## Every Field Once: the rules of Country Road, with no screen. tools/make_fields.py is the same reasoning in
## Python and makes the boards; tests/test_rules.gd holds the two together.
##
## A board is a grid of squares cut into fields. The answer is one closed road through the middles of squares that
##   1. never forks or crosses itself,
##   2. enters and leaves every field exactly once,
##   3. passes through exactly as many squares of a field as the field's number says (no number: any),
##   4. never leaves two squares empty that face each other across a hedge (a border between two fields).
##
## A stretch of road joins two squares side by side. Stretches are numbered: first the ones that run left to
## right, row by row, then the ones that run top to bottom, row by row.

const U := 0  # a stretch not decided
const ON := 1
const OFF := 2
const YES := 1  # a square on the road
const NO := 2  # a square left empty

# why a conclusion holds (the same numbers as in tools/make_fields.py)
const R_FULL := 1
const R_DEAD := 2
const R_CELL := 3
const R_EMPTY := 4
const R_GATES_DONE := 5
const R_GATES := 6
const R_COUNT_DONE := 7
const R_COUNT_ALL := 8
const R_LAST := 9
const R_HEDGE := 10
const R_LOOP := 11
const R_INNER_ALL := 12
const R_INNER_DONE := 13
const R_TRY_ON := 14
const R_TRY_OFF := 15

# what is wrong with a road, for the screen (see problems())
const P_FORK := "fork"  # a square with three or four stretches
const P_GATES := "gates"  # a field the road enters more than once
const P_COUNT := "count"  # a field with more road squares than its number
const P_RING := "ring"  # a closed ring that is not the whole answer

var w := 0
var h := 0
var field: PackedInt32Array  # the field of every square
var number: PackedInt32Array  # per field, -1 for none
var answer: PackedByteArray  # ON or OFF per stretch
var tries := 0  # how many suppose-and-refute steps the maker needed
var nh := 0  # stretches that run left to right
var ne := 0
var ends: Array[Vector2i] = []  # stretch -> its two squares
var of: Array[PackedInt32Array] = []  # square -> its stretches
var squares: Array[PackedInt32Array] = []  # field -> squares
var gates: Array[PackedInt32Array] = []  # field -> stretches that cross its hedge
var inner: Array[PackedInt32Array] = []  # field -> stretches that stay inside
var hedges: Array[Vector2i] = []  # squares that face each other across a hedge
var _bad := false


## Reads one board of data/fields.json. Returns null when it is not a board.
static func read(d: Dictionary):
	var b = new()
	b.w = int(d.get("w", 0))
	b.h = int(d.get("h", 0))
	var letters := str(d.get("f", ""))
	if b.w < 2 or b.h < 2 or letters.length() != b.w * b.h:
		return null
	b.field.resize(b.w * b.h)
	for i in letters.length():
		var ch := letters.unicode_at(i)
		b.field[i] = ch - 97 if ch >= 97 else ch - 65 + 26
	var nums: Array = d.get("n", [])
	b.number.resize(nums.size())
	for i in nums.size():
		b.number[i] = int(nums[i])
	b._wire()
	for f in b.field:
		if f < 0 or f >= b.number.size():
			return null
	var road := str(d.get("road", ""))
	if road.length() != b.ne:
		return null
	b.answer.resize(b.ne)
	for e in b.ne:
		b.answer[e] = ON if road[e] == "1" else OFF
	b.tries = int(d.get("t", 0))
	return b


func _wire() -> void:
	nh = h * (w - 1)
	ne = nh + (h - 1) * w
	ends.clear()
	for y in h:
		for x in w - 1:
			ends.append(Vector2i(y * w + x, y * w + x + 1))
	for y in h - 1:
		for x in w:
			ends.append(Vector2i(y * w + x, (y + 1) * w + x))
	of.clear()
	for c in w * h:
		of.append(PackedInt32Array())
	for e in ne:
		of[ends[e].x].append(e)
		of[ends[e].y].append(e)
	var k := number.size()
	squares.clear()
	gates.clear()
	inner.clear()
	hedges.clear()
	for f in k:
		squares.append(PackedInt32Array())
		gates.append(PackedInt32Array())
		inner.append(PackedInt32Array())
	for c in w * h:
		if field[c] >= 0 and field[c] < k:
			squares[field[c]].append(c)
	for e in ne:
		var a := field[ends[e].x]
		var c := field[ends[e].y]
		if a < 0 or a >= k or c < 0 or c >= k:
			continue
		if a != c:
			gates[a].append(e)
			gates[c].append(e)
			hedges.append(ends[e])
		else:
			inner[a].append(e)


## The stretch between two squares side by side, or -1.
func between(a: int, c: int) -> int:
	if a > c:
		var t := a
		a = c
		c = t
	if a < 0 or c >= w * h:
		return -1
	if c == a + 1 and a % w != w - 1:
		return (a / w) * (w - 1) + a % w
	if c == a + w:
		return nh + a
	return -1


## How many stretches of `road` (true per stretch) meet at each square.
func degrees(road: Array) -> PackedInt32Array:
	var deg := PackedInt32Array()
	deg.resize(w * h)
	for e in ne:
		if road[e]:
			deg[ends[e].x] += 1
			deg[ends[e].y] += 1
	return deg


## Road squares of field `f`.
func count_in(f: int, deg: PackedInt32Array) -> int:
	var n := 0
	for c in squares[f]:
		if deg[c] > 0:
			n += 1
	return n


## Stretches of `road` that cross the hedge of field `f`.
func gates_in(f: int, road: Array) -> int:
	var n := 0
	for e in gates[f]:
		if road[e]:
			n += 1
	return n


## Whether `road` (true per stretch) is the finished answer: checked against the four rules, not against the
## stored answer.
func is_done(road: Array) -> bool:
	var deg := degrees(road)
	var first := -1
	var on_road := 0
	for c in w * h:
		if deg[c] != 0 and deg[c] != 2:
			return false
		if deg[c] == 2:
			on_road += 1
			if first < 0:
				first = c
	if first < 0:
		return false
	if _piece(first, road).size() != on_road:
		return false
	for f in number.size():
		if gates_in(f, road) != 2:
			return false
		var n := count_in(f, deg)
		if n == 0 or (number[f] >= 0 and n != number[f]):
			return false
	for pair in hedges:
		if deg[pair.x] == 0 and deg[pair.y] == 0:
			return false
	return true


func _piece(start: int, road: Array) -> Dictionary:
	var seen := {start: true}
	var stack: Array[int] = [start]
	while not stack.is_empty():
		var c: int = stack.pop_back()
		for e in of[c]:
			if road[e]:
				var o := ends[e].y if ends[e].x == c else ends[e].x
				if not seen.has(o):
					seen[o] = true
					stack.append(o)
	return seen


## What can already be seen to be wrong with an unfinished road. Each entry: {"kind": P_..., "squares": [...]}.
## Only breaches that no further stretch can mend are listed; an unfinished road is not a mistake.
func problems(road: Array) -> Array:
	var out: Array = []
	var deg := degrees(road)
	for c in w * h:
		if deg[c] > 2:
			out.append({"kind": P_FORK, "squares": [c]})
	for f in number.size():
		if gates_in(f, road) > 2:
			out.append({"kind": P_GATES, "squares": Array(squares[f])})
		elif number[f] >= 0 and count_in(f, deg) > number[f]:
			out.append({"kind": P_COUNT, "squares": Array(squares[f])})
	var seen := {}
	var done := is_done(road)
	for c in w * h:
		if deg[c] == 0 or seen.has(c):
			continue
		var piece := _piece(c, road)
		var closed := true
		for s in piece:
			seen[s] = true
			if deg[s] != 2:
				closed = false
		if closed and not done:
			out.append({"kind": P_RING, "squares": piece.keys()})
	return out


# ── reasoning ───────────────────────────────────────────────────────────────
func _set_edge(edge: PackedByteArray, e: int, v: int, why: int, subject: int, steps) -> void:
	if edge[e] == v:
		return
	if edge[e] != U:
		_bad = true
		return
	edge[e] = v
	if steps != null:
		steps.append([why, 0, e, v, subject])


func _set_used(used: PackedByteArray, c: int, v: int, why: int, subject: int, steps) -> void:
	if used[c] == v:
		return
	if used[c] != 0:
		_bad = true
		return
	used[c] = v
	if steps != null:
		steps.append([why, 1, c, v, subject])


## Draws every conclusion the rules allow from `edge` (U, ON, OFF per stretch) and `used` (0, YES, NO per
## square), in place. `steps`, when given, receives [why, 0 for a stretch or 1 for a square, index, value,
## subject]. Returns 1 when every stretch is decided, 0 when reasoning stops short, -1 on a contradiction.
func reason(edge: PackedByteArray, used: PackedByteArray, steps = null) -> int:
	_bad = false
	var changed := true
	while changed and not _bad:
		var e0 := edge.duplicate()
		var u0 := used.duplicate()
		for c in w * h:
			var on := 0
			var open := 0
			for e in of[c]:
				if edge[e] == ON:
					on += 1
				elif edge[e] == U:
					open += 1
			if on > 2:
				return -1
			if on > 0:
				_set_used(used, c, YES, R_CELL, c, steps)
			if on == 2:
				for e in of[c]:
					if edge[e] == U:
						_set_edge(edge, e, OFF, R_FULL, c, steps)
				continue
			if on + open < 2:
				if on > 0:
					return -1
				_set_used(used, c, NO, R_DEAD, c, steps)
			if used[c] == NO:
				if on > 0:
					return -1
				for e in of[c]:
					if edge[e] == U:
						_set_edge(edge, e, OFF, R_EMPTY, c, steps)
			elif used[c] == YES and on + open == 2:
				for e in of[c]:
					if edge[e] == U:
						_set_edge(edge, e, ON, R_CELL, c, steps)
		if _bad:
			return -1
		for f in number.size():
			var on := 0
			var open := 0
			for e in gates[f]:
				if edge[e] == ON:
					on += 1
				elif edge[e] == U:
					open += 1
			if on > 2 or on + open < 2:
				return -1
			if on == 2:
				for e in gates[f]:
					if edge[e] == U:
						_set_edge(edge, e, OFF, R_GATES_DONE, f, steps)
			elif on + open == 2:
				for e in gates[f]:
					if edge[e] == U:
						_set_edge(edge, e, ON, R_GATES, f, steps)
			var yes := 0
			var unk := 0
			var last := -1
			for c in squares[f]:
				if used[c] == YES:
					yes += 1
				elif used[c] == 0:
					unk += 1
					last = c
			var n := number[f]
			if n >= 0:
				if yes > n or yes + unk < n:
					return -1
				if yes == n:
					for c in squares[f]:
						if used[c] == 0:
							_set_used(used, c, NO, R_COUNT_DONE, f, steps)
				elif yes + unk == n:
					for c in squares[f]:
						if used[c] == 0:
							_set_used(used, c, YES, R_COUNT_ALL, f, steps)
			else:
				if yes == 0 and unk == 0:
					return -1
				if yes == 0 and unk == 1:
					_set_used(used, last, YES, R_LAST, f, steps)
			# n squares in one piece of road are joined by n - 1 stretches inside the field
			yes = 0
			unk = 0
			for c in squares[f]:
				if used[c] == YES:
					yes += 1
				elif used[c] == 0:
					unk += 1
			var m := n if n >= 0 else (yes if unk == 0 else -1)
			if m >= 1:
				on = 0
				open = 0
				for e in inner[f]:
					if edge[e] == ON:
						on += 1
					elif edge[e] == U:
						open += 1
				if on > m - 1 or on + open < m - 1:
					return -1
				if on == m - 1:
					for e in inner[f]:
						if edge[e] == U:
							_set_edge(edge, e, OFF, R_INNER_DONE, f, steps)
				elif on + open == m - 1:
					for e in inner[f]:
						if edge[e] == U:
							_set_edge(edge, e, ON, R_INNER_ALL, f, steps)
		if _bad:
			return -1
		for pair in hedges:
			if used[pair.x] == NO and used[pair.y] == NO:
				return -1
			if used[pair.x] == NO:
				_set_used(used, pair.y, YES, R_HEDGE, pair.x, steps)
			elif used[pair.y] == NO:
				_set_used(used, pair.x, YES, R_HEDGE, pair.y, steps)
		_early(edge, used, steps)
		if _bad:
			return -1
		changed = e0 != edge or u0 != used
	for e in ne:
		if edge[e] == U:
			return 0
	return 1


## Rules out every stretch that would close a piece of road into a ring before the road is finished.
func _early(edge: PackedByteArray, used: PackedByteArray, steps) -> void:
	var n := w * h
	var chain := PackedInt32Array()
	chain.resize(n)
	chain.fill(-1)
	var deg := PackedInt32Array()
	deg.resize(n)
	for e in ne:
		if edge[e] == ON:
			deg[ends[e].x] += 1
			deg[ends[e].y] += 1
	var pieces := 0
	for start in n:
		if deg[start] == 0 or chain[start] >= 0:
			continue
		var stack: Array[int] = [start]
		chain[start] = pieces
		while not stack.is_empty():
			var c: int = stack.pop_back()
			for e in of[c]:
				if edge[e] == ON:
					var o := ends[e].y if ends[e].x == c else ends[e].x
					if chain[o] < 0:
						chain[o] = pieces
						stack.append(o)
		pieces += 1
	if pieces == 0:
		return
	for e in ne:
		if edge[e] != U:
			continue
		var a := ends[e].x
		var c := ends[e].y
		if chain[a] < 0 or chain[a] != chain[c] or deg[a] != 1 or deg[c] != 1:
			continue
		var p := chain[a]
		var whole := pieces == 1
		if whole:
			for s in n:
				if used[s] == YES and chain[s] != p:
					whole = false
					break
		if whole:
			for f in number.size():
				var on_ring := 0
				for s in squares[f]:
					if chain[s] == p:
						on_ring += 1
				if on_ring == 0 or (number[f] >= 0 and on_ring != number[f]):
					whole = false
					break
		if whole:
			for f in number.size():
				var crossing := 0
				for g in gates[f]:
					if edge[g] == ON or g == e:
						crossing += 1
				if crossing != 2:
					whole = false
					break
		if whole:
			for pair in hedges:
				if chain[pair.x] != p and chain[pair.y] != p:
					whole = false
					break
		if not whole:
			_set_edge(edge, e, OFF, R_LOOP, e, steps)


## reason(), and where that stops, up to `most` times: suppose one stretch is road (or is not), and if reason()
## then runs into a contradiction, the opposite is true. Lowest stretch first, road before no road.
## Returns like reason().
func think(edge: PackedByteArray, used: PackedByteArray, steps = null, most: int = 0) -> int:
	var tried := 0
	while true:
		var r := reason(edge, used, steps)
		if r != 0 or tried >= most:
			return r
		var found := false
		for e in ne:
			if edge[e] != U:
				continue
			for v in [ON, OFF]:
				var e2 := edge.duplicate()
				var u2 := used.duplicate()
				e2[e] = v
				if reason(e2, u2) == -1:
					edge[e] = OFF if v == ON else ON
					if steps != null:
						steps.append([R_TRY_OFF if v == ON else R_TRY_ON, 0, e, edge[e], e])
					found = true
					break
			if found:
				break
		if not found:
			return 0
		tried += 1
	return 0


## The next stretch to lay, reasoned from the stretches of `road` that are right. Returns
## {"edge": e, "why": R_..., "subject": square, field or stretch, "wrong": bool}. A stretch of the player's that
## is not part of the answer is named first ("wrong": true). Empty when the road is finished.
func hint(road: Array) -> Dictionary:
	for e in ne:
		if road[e] and answer[e] != ON:
			return {"edge": e, "why": 0, "subject": e, "wrong": true}
	var edge := PackedByteArray()
	edge.resize(ne)
	var used := PackedByteArray()
	used.resize(w * h)
	for e in ne:
		if road[e]:
			edge[e] = ON
	var steps: Array = []
	think(edge, used, steps, tries + 2)
	for s in steps:
		if s[1] == 0 and s[3] == ON and not road[s[2]]:
			return {"edge": s[2], "why": s[0], "subject": s[4], "wrong": false}
	# reasoning from a road the maker never saw can stop short: fall back on the answer, with no reason claimed
	for e in ne:
		if answer[e] == ON and not road[e]:
			return {"edge": e, "why": 0, "subject": e, "wrong": false}
	return {}
