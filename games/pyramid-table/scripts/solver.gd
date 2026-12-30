extends RefCounted
## Can this Pyramid position still be won? A depth-first search that can stop and go on, with
## three answers: WON (line() holds the moves), LOST (every way was tried or ruled out: a proof)
## and UNSURE (the budget ended first). Pure: no scene, no clock.
##
## The 24 stock cards never change their order, so a position is four numbers: the pyramid cards
## left (a 28-bit mask), the stock and waste cards left (a 24-bit mask, in turning order), how many
## of the 24 places have been turned, and the passes. That makes positions cheap to compare.

const R = preload("res://scripts/rules.gd")

enum { UNSURE, WON, LOST }

const PLACES := 24

static var _over: PackedInt32Array = _build_over()  # mask of the two cards lying on each card
static var _above: PackedInt32Array = _build_above()  # every card that must go before this one

var nodes := 0  # positions opened by the last call of search()
var total := 0  # positions opened since begin()

var _pyr := PackedInt32Array()  # value 1..13 of each pyramid place
var _deck := PackedInt32Array()  # value of each stock place, in the order they are turned
var _seen := {}
var _stack: Array = []  # frames: [pyramid, deck, turned, passes, moves, next move]
var _path: Array = []
var _state := LOST


static func _build_over() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in R.PYR:
		var mask := 0
		for c in R.children(i):
			mask |= 1 << c
		out.append(mask)
	return out


static func _build_above() -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(R.PYR)
	for i in range(R.PYR - 1, -1, -1):
		var mask := 0
		for c in R.children(i):
			mask |= (1 << c) | out[c]
		out[i] = mask
	return out


## Starts a new question about `st`.
func begin(st: Dictionary) -> void:
	_seen = {}
	_stack = []
	_path = []
	total = 0
	nodes = 0
	_pyr = PackedInt32Array()
	_deck = PackedInt32Array()
	var pyramid := 0
	for i in R.PYR:
		var c: int = st["pyr"][i]
		_pyr.append(R.value(c) if c != -1 else 0)
		if c != -1:
			pyramid |= 1 << i
	# Turned cards first (oldest at the bottom of the waste), then the stock from its top.
	var turned := 0
	for c in st["waste"]:
		_deck.append(R.value(c))
		turned += 1
	for i in range((st["stock"] as Array).size() - 1, -1, -1):
		_deck.append(R.value(st["stock"][i]))
	var deck := (1 << _deck.size()) - 1
	_state = UNSURE
	_enter(pyramid, deck, turned, int(st["passes"]))


## Goes on for at most `budget` positions.
func search(budget: int) -> int:
	nodes = 0
	while _state == UNSURE and nodes < budget:
		if _stack.is_empty():
			_state = LOST
			break
		var f: Array = _stack[_stack.size() - 1]
		var moves: Array = f[4]
		if f[5] >= moves.size():
			_stack.pop_back()
			if not _path.is_empty():
				_path.pop_back()
			continue
		var m: Array = moves[f[5]]
		f[5] += 1
		_path.append(m)
		if not _enter(f[0] & ~int(m[1]), f[1] & ~int(m[2]), m[3], m[4]):
			_path.pop_back()
	return _state


## The winning moves in the form rules.gd uses. Only after WON.
func line() -> Array:
	return _path.map(func(m: Array) -> Dictionary: return m[0])


## Opens a position. False when it is already known, ruled out, or needs no frame.
func _enter(pyramid: int, deck: int, turned: int, passes: int) -> bool:
	if pyramid == 0:
		_state = WON
		return true
	var key := pyramid | (deck << 28) | (turned << 52) | (passes << 57)
	if _seen.has(key):
		return false
	_seen[key] = true
	nodes += 1
	total += 1
	if _ruled_out(pyramid, deck):
		return false
	_stack.append([pyramid, deck, turned, passes, _moves(pyramid, deck, turned, passes), 0])
	return true


## True when some pyramid card has no partner left that could ever be free together with it.
func _ruled_out(pyramid: int, deck: int) -> bool:
	var stock_values := 0
	for i in _deck.size():
		if deck & (1 << i):
			stock_values |= 1 << _deck[i]
	for i in R.PYR:
		if not pyramid & (1 << i) or _pyr[i] == R.TARGET:
			continue
		var want := R.TARGET - _pyr[i]
		if stock_values & (1 << want):
			continue
		var ok := false
		for j in R.PYR:
			# A card on top of this one leaves first, so it can be no partner; nor can one below it.
			if pyramid & (1 << j) and _pyr[j] == want and not _above[i] & (1 << j) and not _above[j] & (1 << i):
				ok = true
				break
		if not ok:
			return true
	return false


## Every move from a position, best first: [rules move, pyramid mask, deck mask, turned, passes].
func _moves(pyramid: int, deck: int, turned: int, passes: int) -> Array:
	var top := -1
	for i in range(turned - 1, -1, -1):
		if deck & (1 << i):
			top = i
			break
	var free: Array = []
	for i in range(R.PYR - 1, -1, -1):
		if pyramid & (1 << i) and not pyramid & _over[i]:
			free.append(i)
	var out: Array = []
	for i in free:
		if _pyr[i] == R.TARGET:
			# Taking a free king from the pyramid never costs anything: no other move is needed.
			return [[{"kind": "king", "a": i}, 1 << i, 0, turned, passes]]
	for x in free.size():
		for y in range(x + 1, free.size()):
			if _pyr[free[x]] + _pyr[free[y]] == R.TARGET:
				out.append([{"kind": "pair", "a": free[y], "b": free[x]}, (1 << int(free[x])) | (1 << int(free[y])), 0, turned, passes])
	if top >= 0:
		if _deck[top] == R.TARGET:
			return [[{"kind": "king", "a": R.WASTE}, 0, 1 << top, turned, passes]]
		for i in free:
			if _pyr[i] + _deck[top] == R.TARGET:
				out.append([{"kind": "pair", "a": i, "b": R.WASTE}, 1 << int(i), 1 << top, turned, passes])
	var next := turned
	while next < _deck.size() and not deck & (1 << next):
		next += 1
	if next < _deck.size():
		out.append([{"kind": "draw"}, 0, 0, next + 1, passes])
	elif passes > 1 and top >= 0:
		out.append([{"kind": "recycle"}, 0, 0, 0, passes - 1])
	return out
