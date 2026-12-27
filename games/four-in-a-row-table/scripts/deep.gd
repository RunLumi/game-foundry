extends RefCounted
## The Expert player: iterative deepening alpha-beta with a table of positions already seen.
## It stops after a fixed number of positions, never after a time, so a position always gets
## the same answer on every phone. Make one object per search; it keeps no shared state, so
## the scene may run it on a thread.

const AI = preload("res://scripts/ai.gd")
const R = preload("res://scripts/rules.gd")
const BUDGET := 100000
const START_DEPTH := 5
const ODD_ROWS := AI.BOTTOM * 21   # rows 1, 3 and 5 from the bottom
const EVEN_ROWS := AI.BOTTOM * 42

var nodes := 0
var depth_done := 0
var _budget := BUDGET
var _seen := {}


## The best column for the player to move. `st` is only read.
func pick(st: Dictionary, budget: int = BUDGET) -> int:
	var b := AI.bits(st)
	_budget = budget
	nodes = 0
	depth_done = 0
	var n: int = b[2]
	var best := AI.best_col(st, START_DEPTH) if n < R.CELLS else -1
	for depth in range(START_DEPTH + 1, R.CELLS - n + 1):
		_seen.clear()
		var got := _root(b[0], b[1], n, depth, best)
		if nodes >= _budget:
			break
		best = got[0]
		depth_done = depth
		if absi(got[1]) > AI.WIN - R.CELLS - 1:
			break  # the end of the game is settled
	return best


func _order(first: int) -> Array:
	if first < 0:
		return AI.ORDER
	var out := [first]
	for c in AI.ORDER:
		if c != first:
			out.append(c)
	return out


func _root(pos: int, mask: int, n: int, depth: int, first: int) -> Array:
	var best_c := first
	var best_s := -AI.WIN - 1
	for c in _order(first):
		if (mask & AI._top(c)) != 0:
			continue
		var bit := (mask + AI._bot(c)) & AI._col(c)
		var s: int
		if AI.align(pos | bit):
			s = AI.WIN - n
		else:
			s = -_search(pos ^ mask, mask | bit, n + 1, depth - 1, -AI.WIN - 1, -best_s)
		if nodes >= _budget:
			break
		if s > best_s:
			best_s = s
			best_c = c
	return [best_c, best_s]


func _search(pos: int, mask: int, n: int, depth: int, alpha: int, beta: int) -> int:
	nodes += 1
	if n >= R.CELLS or nodes >= _budget:
		return 0
	var open := (mask + AI.BOTTOM) & AI.BOARD
	if (AI.win_cells(pos, mask) & open) != 0:
		return AI.WIN - n
	if depth <= 0:
		return _eval(pos, mask, n)
	var key := pos + mask
	var hit: Variant = _seen.get(key)
	if hit != null:
		var kind: int = hit & 3
		var value: int = (hit >> 2) - 20000
		if kind == 0 or (kind == 1 and value >= beta) or (kind == 2 and value <= alpha):
			return value
	var lo := alpha
	var best := -AI.WIN - 1
	var threat := AI.win_cells(pos ^ mask, mask) & open
	for c in AI.ORDER:
		if (mask & AI._top(c)) != 0:
			continue
		var bit := (mask + AI._bot(c)) & AI._col(c)
		if threat != 0 and (threat & bit) == 0:
			continue  # they would win at once: only a block is worth a look
		var s := -_search(pos ^ mask, mask | bit, n + 1, depth - 1, -beta, -lo)
		if nodes >= _budget:
			return 0
		if s > best:
			best = s
			lo = maxi(lo, s)
			if lo >= beta:
				break
	var flag := 1 if best >= beta else (2 if best <= alpha else 0)
	_seen[key] = ((best + 20000) << 2) | flag
	return best


## Open threes count, and count more on the rows that fall to that player when the other
## columns are full (odd rows for whoever opened, even rows for the other).
func _eval(pos: int, mask: int, n: int) -> int:
	var opp := pos ^ mask
	var mine := AI.win_cells(pos, mask)
	var theirs := AI.win_cells(opp, mask)
	var my_rows := ODD_ROWS if n % 2 == 0 else EVEN_ROWS
	var their_rows := EVEN_ROWS if n % 2 == 0 else ODD_ROWS
	return (AI._pop(mine) - AI._pop(theirs)) * 7 + (AI._pop(mine & my_rows) - AI._pop(theirs & their_rows)) * 12 \
		+ (AI._pop(pos & AI.CENTER) - AI._pop(opp & AI.CENTER)) * 3 + AI._pop(pos & AI.NEAR_CENTER) - AI._pop(opp & AI.NEAR_CENTER)
