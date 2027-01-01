extends RefCounted
## The rules: a pin board, its pins, and the paper round each pin. No drawing, no saving.
##
## A board is {"w", "h", "pins", "answer", "home", "tint"}. A pin stands at half squares: the middle of square
## (x, y) is (2x + 1, 2y + 1), so a pin is in a square, on the line between two, or on the corner of four.
## `home`: square -> pin, for the one, two or four squares under each pin; they always belong to it.
## `answer`: square -> pin, the only way to cover the board. `tint`: pin -> which paper, so that papers that
## touch in the answer differ.
##
## What the player has is `own`: square -> pin. The game only ever adds or removes a square together with its
## twin, the square half a turn round the pin, so every paper is always the same after a half turn. What is
## left to get right: every square covered, and every paper in one piece.

const STEP := [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
const MOST := 9  # squares on a side
const PAPERS := 6  # how many papers there are to tell apart


static func inside(board: Dictionary, at: Vector2i) -> bool:
	return at.x >= 0 and at.y >= 0 and at.x < board["w"] and at.y < board["h"]


## The square half a turn round the pin.
static func twin(board: Dictionary, pin: int, at: Vector2i) -> Vector2i:
	var p: Vector2i = board["pins"][pin]
	return Vector2i(p.x - 1 - at.x, p.y - 1 - at.y)


## The squares under a pin: one, two or four.
static func under(p: Vector2i) -> Array:
	var xs := [(p.x - 1) / 2] if p.x % 2 == 1 else [p.x / 2 - 1, p.x / 2]
	var ys := [(p.y - 1) / 2] if p.y % 2 == 1 else [p.y / 2 - 1, p.y / 2]
	var out: Array = []
	for y in ys:
		for x in xs:
			out.append(Vector2i(x, y))
	return out


## Why this pin cannot have this square: "" when it can, "off" when the twin is off the board, "pinned" when
## the square or its twin lies under another pin.
static func refusal(board: Dictionary, pin: int, at: Vector2i) -> String:
	var other := twin(board, pin, at)
	if not inside(board, at) or not inside(board, other):
		return "off"
	for sq in [at, other]:
		if board["home"].get(sq, pin) != pin:
			return "pinned"
	return ""


## The board with nothing on it but the squares under the pins.
static func bare(board: Dictionary) -> Dictionary:
	return board["home"].duplicate()


## `own` with the square and its twin given to the pin. A square taken from another paper takes its own twin
## out of that paper, so that paper stays the same after a half turn. Unchanged when the pin cannot have it.
static func with(board: Dictionary, own: Dictionary, pin: int, at: Vector2i) -> Dictionary:
	if refusal(board, pin, at) != "":
		return own
	var out := own.duplicate()
	for sq in [at, twin(board, pin, at)]:
		var was: int = out.get(sq, -1)
		if was >= 0 and was != pin:
			out.erase(twin(board, was, sq))
		out[sq] = pin
	return out


## `own` without the square and its twin. Squares under a pin stay.
static func without(board: Dictionary, own: Dictionary, at: Vector2i) -> Dictionary:
	if not own.has(at) or board["home"].has(at):
		return own
	var out := own.duplicate()
	var other := twin(board, own[at], at)
	out.erase(at)
	if not board["home"].has(other):
		out.erase(other)
	return out


## The squares of a pin's paper that do not hang together with the pin.
static func loose(board: Dictionary, own: Dictionary, pin: int) -> Array:
	var seen := {}
	var todo: Array = under(board["pins"][pin])
	for sq in todo:
		seen[sq] = true
	while not todo.is_empty():
		var at: Vector2i = todo.pop_back()
		for d in STEP:
			var next: Vector2i = at + d
			if own.get(next, -1) == pin and not seen.has(next):
				seen[next] = true
				todo.append(next)
	var out: Array = []
	for sq in own:
		if own[sq] == pin and not seen.has(sq):
			out.append(sq)
	return out


static func all_loose(board: Dictionary, own: Dictionary) -> Dictionary:
	var out := {}
	for pin in board["pins"].size():
		for sq in loose(board, own, pin):
			out[sq] = true
	return out


static func left(board: Dictionary, own: Dictionary) -> int:
	return int(board["w"]) * int(board["h"]) - own.size()


## Every square covered, every paper in one piece and the same after a half turn.
static func is_done(board: Dictionary, own: Dictionary) -> bool:
	if left(board, own) != 0:
		return false
	for sq in own:
		if own.get(twin(board, own[sq], sq), -1) != own[sq]:
			return false
	return all_loose(board, own).is_empty()


## Only what may lie there: squares on the board, in pairs, none under another pin; the squares under the pins
## are always there.
static func clean(board: Dictionary, own: Dictionary) -> Dictionary:
	var out := bare(board)
	for sq in own:
		var pin: int = own[sq]
		if pin < 0 or pin >= board["pins"].size() or out.has(sq):
			continue
		var other := twin(board, pin, sq)
		if refusal(board, pin, sq) == "" and own.get(other, -1) == pin and not (out.has(other) and out[other] != pin):
			out[sq] = pin
			out[other] = pin
	return out


## The pins that still have room for this square and its twin, given what lies on the board.
static func reach(board: Dictionary, own: Dictionary, at: Vector2i) -> Array:
	var out: Array = []
	for pin in board["pins"].size():
		if refusal(board, pin, at) == "" and own.get(at, pin) == pin and own.get(twin(board, pin, at), pin) == pin:
			out.append(pin)
	return out


## What to do next, compared with the only answer: {"do": "take"|"put", "at", "pin", "only"}; {} when all is
## right. A square on the wrong paper comes first. Then a square that touches the paper hanging on its own pin,
## so that the hint never lays a loose piece; among those, one that only one pin has room for (`only`).
static func advice(board: Dictionary, own: Dictionary) -> Dictionary:
	var right: Dictionary = board["answer"]
	for sq in own:
		if own[sq] != right[sq]:
			return {"do": "take", "at": sq, "pin": own[sq], "only": false}
	var hangs := {}  # squares that hang together with their pin
	for pin in board["pins"].size():
		var stray := {}
		for sq in loose(board, own, pin):
			stray[sq] = true
		for sq in own:
			if own[sq] == pin and not stray.has(sq):
				hangs[sq] = true
	var beside := {}
	var first := {}
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			if own.has(sq):
				continue
			var pin: int = right[sq]
			var found := {"do": "put", "at": sq, "pin": pin, "only": reach(board, own, sq) == [pin]}
			if first.is_empty():
				first = found
			if STEP.any(func(d: Vector2i) -> bool: return hangs.has(sq + d) and own[sq + d] == pin):
				if found["only"]:
					return found
				if beside.is_empty():
					beside = found
	return beside if not beside.is_empty() else first


## Every way to cover the board, as `own`; stops at `limit`. Written apart from the tool that made the boards.
static func solve(board: Dictionary, limit: int) -> Array:
	var found: Array = []
	_search(board, bare(board), limit, found)
	return found


static func _search(board: Dictionary, own: Dictionary, limit: int, found: Array) -> void:
	if found.size() >= limit:
		return
	var best := Vector2i(-1, -1)
	var best_pins: Array = []
	for y in board["h"]:
		for x in board["w"]:
			var sq := Vector2i(x, y)
			if own.has(sq):
				continue
			var pins := reach(board, own, sq).filter(func(pin: int) -> bool: return _can_join(board, own, pin, sq))
			if pins.is_empty():
				return
			if best.x < 0 or pins.size() < best_pins.size():
				best = sq
				best_pins = pins
	if best.x < 0:
		if is_done(board, own):
			found.append(own)
		return
	for pin in best_pins:
		_search(board, with(board, own, pin, best), limit, found)


## Can the square still hang together with the pin, through its own paper and squares nobody has?
static func _can_join(board: Dictionary, own: Dictionary, pin: int, at: Vector2i) -> bool:
	var seen := {at: true}
	var todo: Array = [at]
	while not todo.is_empty():
		var sq: Vector2i = todo.pop_back()
		for d in STEP:
			var next: Vector2i = sq + d
			if seen.has(next) or not inside(board, next):
				continue
			var who: int = own.get(next, -1)
			if who == pin:
				return true
			if who < 0 and refusal(board, pin, next) == "" and own.get(twin(board, pin, next), pin) == pin:
				seen[next] = true
				todo.append(next)
	return false
