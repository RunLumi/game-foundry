extends RefCounted
## The rules: a floor plan, its rooms, and the screens the player stands in it. No drawing, no saving.
##
## A board is {"w", "h", "rooms", "room", "answer"}. `rooms`: [{"at": Rect2i, "n": int}], n is -1 for a room
## without a number. `room`: square -> which room. `answer`: square -> true for every square that gets a
## screen in the only answer.
##
## What the player has is `own`: square -> SCREEN or MARK. A mark is the player's own note "this stays open";
## it counts as open floor. The game never lets two screens stand side by side, so what is left to get right:
## the number of each room, the floor in one piece, and no wind: no straight line of open floor through
## three rooms.

const STEP := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const SCREEN := 1
const MARK := 2
const MOST := 9  # squares on a side


static func inside(board: Dictionary, at: Vector2i) -> bool:
	return at.x >= 0 and at.y >= 0 and at.x < board["w"] and at.y < board["h"]


static func is_screen(own: Dictionary, at: Vector2i) -> bool:
	return own.get(at, 0) == SCREEN


## Why no screen can stand here: "" when one can, "beside" when a screen stands next to it.
static func refusal(own: Dictionary, at: Vector2i) -> String:
	for d in STEP:
		if own.get(at + d, 0) == SCREEN:
			return "beside"
	return ""


## `own` with the square set to SCREEN, MARK or 0 (nothing). Unchanged when a screen cannot stand there.
static func with(board: Dictionary, own: Dictionary, at: Vector2i, what: int) -> Dictionary:
	if not inside(board, at) or own.get(at, 0) == what or (what == SCREEN and refusal(own, at) != ""):
		return own
	var out := own.duplicate()
	if what == 0:
		out.erase(at)
	else:
		out[at] = what
	return out


static func squares_of(board: Dictionary, r: int) -> Array:
	var rect: Rect2i = board["rooms"][r]["at"]
	var out: Array = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			out.append(Vector2i(x, y))
	return out


static func screens_in(board: Dictionary, own: Dictionary, r: int) -> int:
	var n := 0
	for sq in squares_of(board, r):
		if own.get(sq, 0) == SCREEN:
			n += 1
	return n


static func screens(own: Dictionary) -> int:
	var n := 0
	for sq in own:
		if own[sq] == SCREEN:
			n += 1
	return n


## How many rooms a straight line of squares passes through.
static func rooms_along(board: Dictionary, line: Array) -> int:
	var n := 0
	var here := -1
	for sq in line:
		if board["room"][sq] != here:
			n += 1
			here = board["room"][sq]
	return n


## Every wind: each straight line of open floor, as long as it goes, that passes through three rooms or more.
static func winds(board: Dictionary, own: Dictionary) -> Array:
	var out: Array = []
	for across in [true, false]:
		var lines: int = board["h"] if across else board["w"]
		var along: int = board["w"] if across else board["h"]
		for a in lines:
			var run: Array = []
			for b in along + 1:
				var sq := Vector2i(b, a) if across else Vector2i(a, b)
				if b < along and own.get(sq, 0) != SCREEN:
					run.append(sq)
					continue
				if rooms_along(board, run) >= 3:
					out.append(run)
				run = []
	return out


## The pieces of open floor, each {square: true}; the largest first.
static func pieces(board: Dictionary, own: Dictionary) -> Array:
	var seen := {}
	var out: Array = []
	for y in board["h"]:
		for x in board["w"]:
			var start := Vector2i(x, y)
			if seen.has(start) or own.get(start, 0) == SCREEN:
				continue
			var piece := {start: true}
			seen[start] = true
			var todo: Array = [start]
			while not todo.is_empty():
				var at: Vector2i = todo.pop_back()
				for d in STEP:
					var next: Vector2i = at + d
					if inside(board, next) and not seen.has(next) and own.get(next, 0) != SCREEN:
						seen[next] = true
						piece[next] = true
						todo.append(next)
			out.append(piece)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.size() > b.size())
	return out


## The squares of floor that are shut in: cut off from the largest piece.
static func shut(board: Dictionary, own: Dictionary) -> Dictionary:
	var out := {}
	var all := pieces(board, own)
	for k in range(1, all.size()):
		out.merge(all[k])
	return out


## The rooms that hold more screens than their number.
static func over(board: Dictionary, own: Dictionary) -> Array:
	var out: Array = []
	for r in board["rooms"].size():
		var n: int = board["rooms"][r]["n"]
		if n >= 0 and screens_in(board, own, r) > n:
			out.append(r)
	return out


## Does the room hold exactly its number? A room without a number is always met.
static func met(board: Dictionary, own: Dictionary, r: int) -> bool:
	var n: int = board["rooms"][r]["n"]
	return n < 0 or screens_in(board, own, r) == n


## Every numbered room holds its number, the floor is one piece and no wind is left.
static func is_done(board: Dictionary, own: Dictionary) -> bool:
	for r in board["rooms"].size():
		if not met(board, own, r):
			return false
	for sq in own:
		if own[sq] == SCREEN and refusal(own, sq) != "":
			return false
	return pieces(board, own).size() == 1 and winds(board, own).is_empty()


## Only what may lie there: screens and marks on the board, no two screens side by side.
static func clean(board: Dictionary, own: Dictionary) -> Dictionary:
	var out := {}
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			var what: int = own.get(sq, 0)
			if what == MARK or (what == SCREEN and refusal(out, sq) == ""):
				out[sq] = what
	return out


## The squares that stay open for a reason anybody can see: beside a screen, or in a room that holds its number.
static func plain_floor(board: Dictionary, own: Dictionary) -> Dictionary:
	var out := {}
	for sq in own:
		if own[sq] == SCREEN:
			for d in STEP:
				if inside(board, sq + d):
					out[sq + d] = true
	for r in board["rooms"].size():
		if board["rooms"][r]["n"] >= 0 and met(board, own, r):
			for sq in squares_of(board, r):
				if own.get(sq, 0) != SCREEN:
					out[sq] = true
	return out


# ── the hint ────────────────────────────────────────────────────────────────
## Every way to stand `need` screens on `free` squares so that no two are side by side.
static func _ways(free: Array, need: int, from: int, picked: Array, out: Array) -> void:
	if picked.size() == need:
		out.append(picked.duplicate())
		return
	for k in range(from, free.size()):
		var sq: Vector2i = free[k]
		if picked.all(func(p: Vector2i) -> bool: return absi(p.x - sq.x) + absi(p.y - sq.y) != 1):
			picked.append(sq)
			_ways(free, need, k + 1, picked, out)
			picked.pop_back()


## The straight line of floor through `at` that is known to be open, with `at` itself, if it passes three rooms.
static func _draught(board: Dictionary, floor: Dictionary, at: Vector2i) -> Array:
	for d in [Vector2i(1, 0), Vector2i(0, 1)]:
		var line: Array = [at]
		var sq: Vector2i = at - d
		while floor.has(sq):
			line.push_front(sq)
			sq -= d
		sq = at + d
		while floor.has(sq):
			line.append(sq)
			sq += d
		if rooms_along(board, line) >= 3:
			return line
	return []


## The next screen that follows from what stands on the board, with its reason:
## {"at", "why": "room"|"wind"|"ahead", "room": r | "line": [squares]}; {} when these rules find none.
## Works from the screens and marks in `own`, which must agree with the answer.
##
## First with what anybody can see: floor is open where the player marked it, beside a screen and in a room
## that holds its number (plain_floor). From that alone: every way to fill a numbered room uses one square
## ("room"), or without a screen a line of that open floor would pass three rooms ("wind").
## Only when that gives nothing, a step ahead ("ahead"): squares that cannot take a screen because no way to
## fill their room uses them, or because a screen there would cut the floor in two, count as open as well.
static func reason(board: Dictionary, own: Dictionary) -> Dictionary:
	var has := {}
	var floor := plain_floor(board, own)
	for sq in own:
		if own[sq] == SCREEN:
			has[sq] = SCREEN
		else:
			floor[sq] = true
	var found := _forced(board, has, floor)
	if not found.is_empty():
		return found
	var changed := true
	while changed:
		changed = false
		for r in board["rooms"].size():
			var free := _free(board, has, floor, r)
			var ways := _room_ways(board, has, free, r)
			if ways.is_empty():
				continue
			for sq in free:
				if not ways.any(func(way: Array) -> bool: return sq in way):
					floor[sq] = true
					changed = true
		for y in board["h"]:
			for x in board["w"]:
				var sq := Vector2i(x, y)
				if has.has(sq) or floor.has(sq):
					continue
				var tried := has.duplicate()
				tried[sq] = SCREEN
				if pieces(board, tried).size() > 1:
					floor[sq] = true
					changed = true
		if changed:
			found = _forced(board, has, floor)
			if not found.is_empty():
				found["why"] = "ahead"
				return found
	return {}


## The squares of a numbered room that could still take a screen; [] for a room without a number.
static func _free(board: Dictionary, has: Dictionary, floor: Dictionary, r: int) -> Array:
	var out: Array = []
	if board["rooms"][r]["n"] < 0:
		return out
	for sq in squares_of(board, r):
		if not has.has(sq) and not floor.has(sq):
			out.append(sq)
	return out


static func _room_ways(board: Dictionary, has: Dictionary, free: Array, r: int) -> Array:
	var ways: Array = []
	if free.is_empty():
		return ways
	var need: int = board["rooms"][r]["n"]
	for sq in squares_of(board, r):
		if has.has(sq):
			need -= 1
	if need > 0:
		_ways(free, need, 0, [], ways)
	return ways


## A screen that the room rule or the wind rule gives, with `floor` as the squares known to stay open.
static func _forced(board: Dictionary, has: Dictionary, floor: Dictionary) -> Dictionary:
	for r in board["rooms"].size():
		var free := _free(board, has, floor, r)
		var ways := _room_ways(board, has, free, r)
		if ways.is_empty():
			continue
		for sq in free:
			if ways.all(func(way: Array) -> bool: return sq in way):
				return {"at": sq, "why": "room", "room": r}
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			if has.has(sq) or floor.has(sq):
				continue
			var line := _draught(board, floor, sq)
			if not line.is_empty():
				return {"at": sq, "why": "wind", "line": line}
	return {}


## What to do next, compared with the only answer: {"do": "take"|"put", "at", "why", ...}; {} when all is right.
## A screen or a mark in the wrong place comes first. Then a screen the simple rules give, with its reason
## (see reason()); when they give none, a screen of the answer without a reason ("answer").
static func advice(board: Dictionary, own: Dictionary) -> Dictionary:
	var right: Dictionary = board["answer"]
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			var what: int = own.get(sq, 0)
			if what == SCREEN and not right.has(sq):
				return {"do": "take", "at": sq, "why": "take"}
			if what == MARK and right.has(sq):
				return {"do": "take", "at": sq, "why": "unmark"}
	var found := reason(board, own)
	if not found.is_empty():
		found["do"] = "put"
		return found
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			if right.has(sq) and own.get(sq, 0) != SCREEN:
				return {"do": "put", "at": sq, "why": "answer"}
	return {}


# ── the search ──────────────────────────────────────────────────────────────
## Every answer, as `own` with screens only; stops at `limit`. Written apart from the tool that made the
## boards: it goes through the squares row by row and gives up a branch as soon as a rule is broken.
static func solve(board: Dictionary, limit: int) -> Array:
	var w: int = board["w"]
	var h: int = board["h"]
	var room := PackedInt32Array()
	room.resize(w * h)
	for sq in board["room"]:
		room[sq.y * w + sq.x] = board["room"][sq]
	var want := PackedInt32Array()
	var last := PackedInt32Array()
	for r in board["rooms"].size():
		want.append(board["rooms"][r]["n"])
		var rect: Rect2i = board["rooms"][r]["at"]
		last.append((rect.end.y - 1) * w + rect.end.x - 1)
	var val := PackedInt32Array()
	val.resize(w * h)
	val.fill(-1)
	var count := PackedInt32Array()
	count.resize(want.size())
	var found: Array = []
	_search(0, w, h, room, want, last, val, count, limit, found)
	return found


static func _search(k: int, w: int, h: int, room: PackedInt32Array, want: PackedInt32Array, last: PackedInt32Array,
		val: PackedInt32Array, count: PackedInt32Array, limit: int, found: Array) -> void:
	if found.size() >= limit:
		return
	if k == w * h:
		var own := {}
		for i in w * h:
			if val[i] == 1:
				own[Vector2i(i % w, i / w)] = SCREEN
		found.append(own)
		return
	var r := room[k]
	var x := k % w
	# a screen
	if not (x > 0 and val[k - 1] == 1) and not (k >= w and val[k - w] == 1) and (want[r] < 0 or count[r] < want[r]):
		val[k] = 1
		count[r] += 1
		if (last[r] != k or want[r] < 0 or count[r] == want[r]) and (not _may_cut(k, w, h, val) or _one_piece(w, h, val)):
			_search(k + 1, w, h, room, want, last, val, count, limit, found)
		count[r] -= 1
		val[k] = -1
	# open floor
	if want[r] >= 0 and last[r] == k and count[r] != want[r]:
		return
	val[k] = 0
	if not _blows(k, 1, x, w, room, val) and not _blows(k, w, k / w, w, room, val):
		_search(k + 1, w, h, room, want, last, val, count, limit, found)
	val[k] = -1


## Does the line of floor that ends at k, going back `step` at a time for at most `most` squares, pass three rooms?
static func _blows(k: int, step: int, most: int, _w: int, room: PackedInt32Array, val: PackedInt32Array) -> bool:
	var rooms := 1
	var here := room[k]
	var j := k
	for _n in most:
		j -= step
		if val[j] != 0:
			return false
		if room[j] != here:
			rooms += 1
			here = room[j]
			if rooms >= 3:
				return true
	return false


## A new screen can only cut the floor when it touches the edge or another screen at a corner.
static func _may_cut(k: int, w: int, h: int, val: PackedInt32Array) -> bool:
	var x := k % w
	var y := k / w
	if x == 0 or y == 0 or x == w - 1 or y == h - 1:
		return true
	return val[k - w - 1] == 1 or val[k - w + 1] == 1 or val[k + w - 1] == 1 or val[k + w + 1] == 1


## Is everything that is not a screen in one piece? Squares not yet decided count as floor.
static func _one_piece(w: int, h: int, val: PackedInt32Array) -> bool:
	var n := w * h
	var start := -1
	var total := 0
	for i in n:
		if val[i] != 1:
			total += 1
			if start < 0:
				start = i
	if start < 0:
		return false
	var seen := PackedByteArray()
	seen.resize(n)
	seen[start] = 1
	var todo := PackedInt32Array([start])
	var got := 1
	while not todo.is_empty():
		var i := todo[todo.size() - 1]
		todo.remove_at(todo.size() - 1)
		var x := i % w
		for j in [i - 1 if x > 0 else -1, i + 1 if x < w - 1 else -1, i - w, i + w]:
			if j >= 0 and j < n and val[j] != 1 and seen[j] == 0:
				seen[j] = 1
				got += 1
				todo.append(j)
	return got == total
