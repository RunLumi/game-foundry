extends RefCounted
## The search behind the computer neighbours, the hint and the look back after a loss.
## Bitboards (one bit per dark square, bit i = square i of rules.gd), alpha-beta with a table
## of positions already seen. It stops after a number of positions, never after a time, so the
## same position gets the same answer on every phone. Make one object per search: it keeps no
## shared state, so the scene may run it on a thread. Rules are rules.gd's; the perft test
## (tests/test_swift.gd) proves that both generate the same games.

const R = preload("res://scripts/rules.gd")

const ALL := 0xFFFFFFFF
const EVEN := 0x0F0F0F0F  # rows 0, 2, 4, 6
const ODD := 0xF0F0F0F0
const EVEN_IN := 0x07070707  # even rows without the last column
const ODD_IN := 0xE0E0E0E0  # odd rows without the first column
const TOP := 0x0000000F
const BOTTOM := 0xF0000000
const CENTRE := 0x00066000
const MAN := 100
const KING := 150
const GUARD := 8
const WIN := 100000
const SURE := 90000  # a score above this is a win that has been found
const INF := 1000000

var nodes := 0
var depth_done := 0
var jumps_required := true
var _budget := 0
var _table := {}
var _seen := {}  # positions already on the board in this game: going back there is worth a draw


## [dark, light, kings] as bitboards.
static func bits(board: Array) -> Array:
	var d := 0
	var l := 0
	var k := 0
	for i in 32:
		var v: int = board[i]
		if v > 0:
			d |= 1 << i
		elif v < 0:
			l |= 1 << i
		if absi(v) == 2:
			k |= 1 << i
	return [d, l, k]


static func key(d: int, l: int, k: int, side: int) -> int:
	return (d * 0x1F3D5B79A7C31) ^ (l * 0x5851F42D4C957F2D) ^ (k * 0x2545F4914F6CDD1D) ^ side


static func ul(x: int) -> int:
	return ((x & EVEN) >> 4) | ((x & ODD_IN) >> 5)


static func ur(x: int) -> int:
	return ((x & EVEN_IN) >> 3) | ((x & ODD) >> 4)


static func dl(x: int) -> int:
	return (((x & EVEN) << 4) | ((x & ODD_IN) << 3)) & ALL


static func dr(x: int) -> int:
	return (((x & EVEN_IN) << 5) | ((x & ODD) << 4)) & ALL


static func shift(x: int, k: int) -> int:
	match k:
		0:
			return ul(x)
		1:
			return ur(x)
		2:
			return dl(x)
	return dr(x)


## Positions after each legal move of `side`, flat: mine, theirs, kings, mine, theirs, …
## Jumps come first. `mine` belongs to the side that moved.
func after(me: int, op: int, kings: int, side: int) -> PackedInt64Array:
	var out := PackedInt64Array()
	var free := ALL & ~(me | op)
	var up := me if side > 0 else me & kings
	var down := me if side < 0 else me & kings
	# Pieces that can jump: an enemy next to them and a free square behind it.
	var can := 0
	if up != 0:
		can |= up & dr(op & dr(free))
		can |= up & dl(op & dl(free))
	if down != 0:
		can |= down & ur(op & ur(free))
		can |= down & ul(op & ul(free))
	while can != 0:
		var b := can & -can
		can ^= b
		_jump(me ^ b, op, kings & ~b, b, (kings & b) != 0, side, free | b, 0, out)
	if jumps_required and not out.is_empty():
		return out
	var far := TOP if side > 0 else BOTTOM
	for k in 4:
		var from := up if k < 2 else down
		if from == 0:
			continue
		var to := shift(from, k) & free
		while to != 0:
			var t := to & -to
			to ^= t
			var f := shift(t, 3 - k)
			var ks := kings
			if (kings & f) != 0:
				ks = (kings ^ f) | t
			elif (t & far) != 0:
				ks = kings | t
			out.append(me ^ f ^ t)
			out.append(op)
			out.append(ks)
	return out


## Follows every jump of the piece on `at`. Jumped pieces stay in the way until the move ends,
## as in rules.gd. `rest` is the mover's side without the jumping piece.
func _jump(rest: int, op: int, kings: int, at: int, king: bool, side: int, free: int, taken: int, out: PackedInt64Array) -> void:
	var any := false
	var far := TOP if side > 0 else BOTTOM
	for k in 4:
		if not king and (k < 2) != (side > 0):
			continue
		var over := shift(at, k) & op & ~taken
		if over == 0:
			continue
		var land := shift(over, k) & free
		if land == 0:
			continue
		any = true
		if not king and (land & far) != 0:
			_land(rest, op, kings, land, true, taken | over, out)
		else:
			_jump(rest, op, kings, land, king, side, free, taken | over, out)
	if not any and taken != 0:
		_land(rest, op, kings, at, king, taken, out)


func _land(rest: int, op: int, kings: int, at: int, king: bool, taken: int, out: PackedInt64Array) -> void:
	out.append(rest | at)
	out.append(op & ~taken)
	out.append((kings & ~taken) | (at if king else 0))


static func pop(x: int) -> int:
	x = x - ((x >> 1) & 0x55555555)
	x = (x & 0x33333333) + ((x >> 2) & 0x33333333)
	return (((x + (x >> 4)) & 0x0F0F0F0F) * 0x01010101 & ALL) >> 24


## What the position is worth to the side to move, by counting only.
func worth(me: int, op: int, kings: int, side: int) -> int:
	var d := me if side > 0 else op
	var l := op if side > 0 else me
	var dk := d & kings
	var lk := l & kings
	var dm := d ^ dk
	var lm := l ^ lk
	var nd := pop(dm) * MAN + pop(dk) * KING
	var nl := pop(lm) * MAN + pop(lk) * KING
	var s := nd - nl
	# The nearer a man is to being crowned the better, most of all on its last steps.
	s += pop(dm & 0x0000FFFF) * 5 + pop(dm & 0x00000FF0) * 9 - pop(lm & 0xFFFF0000) * 5 - pop(lm & 0x0FF00000) * 9
	s += (pop(d & CENTRE) - pop(l & CENTRE)) * 5
	if lk == 0 and lm != 0:
		s += pop(dm & BOTTOM) * GUARD
	if dk == 0 and dm != 0:
		s -= pop(lm & TOP) * GUARD
	# Whoever is ahead gains by trading, and by walking the kings up to what is left.
	if absi(nd - nl) >= 60:
		s += (nd - nl) * 24 / maxi(6, pop(d | l))
		if dk != 0 and lk != 0 and pop(d | l) <= 8:
			s += (-_apart(dk, l) if nd > nl else _apart(lk, d)) * 2
	return s * side


## How far the kings stand from the enemy, added up over the kings.
static func _apart(from: int, to: int) -> int:
	var sum := 0
	while from != 0:
		var b := from & -from
		from ^= b
		var reach := b
		var steps := 0
		while (reach & to) == 0 and steps < 8:
			reach |= ul(reach) | ur(reach) | dl(reach) | dr(reach)
			steps += 1
		sum += steps
	return sum


## Starts a search: `history` is the game so far (rules.gd entries), or empty.
func begin(required: bool, budget: int, history: Array = []) -> void:
	jumps_required = required
	nodes = 0
	depth_done = 0
	_budget = budget
	_table.clear()
	_seen.clear()
	for e in history:
		var b := bits(e["board"])
		_seen[key(b[0], b[1], b[2], int(e["side"]))] = true


## Scores for every move of `side`, deepening until `depth` or the budget is reached, in the
## order of `moves`. Scores within `margin` of the best are right; lower ones may be bounds.
func rate(board: Array, side: int, moves: Array, depth: int, margin: int = 0) -> Array:
	var kids: Array = []
	for m in moves:
		var b := bits(R.apply(board, m))
		kids.append([b[1], b[0], b[2]] if side > 0 else [b[0], b[1], b[2]])
	var scores: Array = []
	scores.resize(moves.size())
	scores.fill(0)
	var order: Array = range(moves.size())
	for d in range(1, depth + 1):
		var fresh: Array = scores.duplicate()
		var best := -INF
		for i in order:
			var c: Array = kids[i]
			var s := -_search(c[0], c[1], c[2], -side, d - 1, -INF, INF if best == -INF else mini(INF, margin + 1 - best), 1)
			if nodes >= _budget:
				break
			fresh[i] = s
			best = maxi(best, s)
		if nodes >= _budget:
			break
		scores = fresh
		depth_done = d
		order.sort_custom(func(a: int, b: int) -> bool: return scores[a] > scores[b] if scores[a] != scores[b] else a < b)
		if absi(best) > SURE:
			break
	return scores


## What each move looks like on the board, without a thought for the answer.
func glance(board: Array, side: int, moves: Array) -> Array:
	return moves.map(func(m: Dictionary) -> int:
		nodes += 1
		var b := bits(R.apply(board, m))
		return worth(b[0] if side > 0 else b[1], b[1] if side > 0 else b[0], b[2], side))


func _search(me: int, op: int, kings: int, side: int, depth: int, alpha: int, beta: int, ply: int) -> int:
	nodes += 1
	if nodes >= _budget:
		return 0
	var k := key(me, op, kings, side) if side > 0 else key(op, me, kings, side)
	if _seen.has(k):
		return 0
	var hit: Variant = _table.get(k)
	if hit != null and (hit & 63) >= depth:
		var kind: int = (hit >> 6) & 3
		var value: int = (hit >> 8) - INF
		if absi(value) < SURE and (kind == 0 or (kind == 1 and value >= beta) or (kind == 2 and value <= alpha)):
			return value
	var kids := after(me, op, kings, side)
	if kids.is_empty():
		return ply - WIN
	var lo := alpha
	var best := -INF
	# Quiet positions are counted; a position with a jump in it is played on first.
	if depth <= 0:
		if kids[1] == op or ply > 40:
			return worth(me, op, kings, side)
		if not jumps_required:
			best = worth(me, op, kings, side)  # nobody has to jump
			lo = maxi(lo, best)
			if lo >= beta:
				return best
	for i in range(0, kids.size(), 3):
		if depth <= 0 and kids[i + 1] == op:
			break  # jumps come first; the rest are quiet
		var s := -_search(kids[i + 1], kids[i], kids[i + 2], -side, depth - 1, -beta, -lo, ply + 1)
		if nodes >= _budget:
			return 0
		if s > best:
			best = s
			lo = maxi(lo, s)
			if lo >= beta:
				break
	if depth > 0:
		_table[k] = ((best + INF) << 8) | ((1 if best >= beta else (2 if best <= alpha else 0)) << 6) | mini(depth, 63)
	return best


## Leaf positions `depth` plies on, for the test against known counts.
func perft(me: int, op: int, kings: int, side: int, depth: int) -> int:
	var kids := after(me, op, kings, side)
	if depth <= 1:
		return kids.size() / 3
	var n := 0
	for i in range(0, kids.size(), 3):
		n += perft(kids[i + 1], kids[i], kids[i + 2], -side, depth - 1)
	return n
