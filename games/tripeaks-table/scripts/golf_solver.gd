extends RefCounted
## Finds lines that clear a Golf Solitaire table, with the same functions and answers as solver.gd.
##
## A position is (cards left in each column, stock cards turned, rank on the pile). Of two positions
## that differ only in the stock, the one with more cards still to turn is at least as good: it can
## follow the other's line and turn the extra cards at that line's first turn of the stock. So for
## every table and pile rank one number is enough: the fewest turned cards from which the position is proven lost.
##
## A second shortcut counts ranks. Every card played lands on a card one rank away, and no card is
## landed on twice. So if, say, more Aces and threes are left than twos and fours to land on (on the
## table, in the stock or on the pile), the position is lost without looking further.

const R = preload("res://scripts/golf_rules.gd")

enum { WON, LOST, UNSURE }

var nodes := 0  # positions looked at by the last search
var line: Array = []  # the moves of the last WON search

var _rank: PackedInt32Array = []
var _draws: PackedInt32Array = []  # ranks of the stock cards, in the order they turn
var _lost_from := {}
var _budget := 0
var _left: PackedInt32Array = [0, 0, 0, 0, 0, 0, 0]
## Both by rank + 1, with an empty rank at each end:
var _table: PackedInt32Array = []  # cards left on the table
var _land: PackedInt32Array = []  # cards to land on: the table, the stock and the pile


## start is the deal as dealt. Later positions of the same deal can be searched.
func _init(start: Dictionary) -> void:
	for c in start["tab"]:
		_rank.append(R.rank(c))
	var stock: Array = start["stock"]
	for k in range(stock.size() - 1, -1, -1):
		_draws.append(R.rank(stock[k]))


## A line that clears a deal from its start, or [] when there is none.
static func solve(start: Dictionary) -> Array:
	var solver = load("res://scripts/golf_solver.gd").new(start)
	solver.search(start, 1 << 40)
	return solver.line


## Searches from st, a position of this deal. Sets `line` when the answer is WON.
func search(st: Dictionary, budget: int) -> int:
	var table := 0
	for c in R.COLS:
		_left[c] = 0
		for r in R.ROWS:
			if st["tab"][r * R.COLS + c] != -1:
				_left[c] = r + 1
		table |= _left[c] << (3 * c)
	nodes = 0
	line = []
	_budget = budget
	var turned := _draws.size() - (st["stock"] as Array).size()
	_table.resize(15)
	_table.fill(0)
	for c in st["tab"]:
		if c != -1:
			_table[R.rank(c) + 1] += 1
	_land = _table.duplicate()
	for k in range(turned, _draws.size()):
		_land[_draws[k] + 1] += 1
	_land[R.rank(R.top(st)) + 1] += 1
	var res := _dfs(table, turned, R.rank(R.top(st)))
	if res == WON:
		line.reverse()
	return res


func _dfs(table: int, turned: int, pile: int) -> int:
	if table == 0:
		return WON
	var key := (table << 4) | pile
	if turned >= _lost_from.get(key, 99):
		return LOST
	nodes += 1
	if nodes > _budget:
		return UNSURE
	if _too_many():
		_lost_from[key] = turned
		return LOST
	_land[pile + 1] -= 1  # the next move covers the pile card for good
	var res := _try_all(table, turned, pile)
	_land[pile + 1] += 1
	if res == LOST:
		_lost_from[key] = turned
	return res


## True when some ranks two apart (Ace, three, five ...) have more cards on the table than there are
## neighbours to land on. One pass over odd ranks, one over even ranks, keeping the worst stretch that ends here.
func _too_many() -> bool:
	for first in 2:
		var over := -99
		for r in range(first + 1, 14, 2):
			over = maxi(over, -_land[r - 1]) + _table[r] - _land[r + 1]
			if over > 0:
				return true
	return false


func _try_all(table: int, turned: int, pile: int) -> int:
	for c in R.COLS:
		var n := _left[c]
		if n == 0:
			continue
		var i := (n - 1) * R.COLS + c
		if absi(_rank[i] - pile) != 1:
			continue
		_left[c] = n - 1
		_table[_rank[i] + 1] -= 1
		var sub := _dfs(table - (1 << (3 * c)), turned, _rank[i])
		_table[_rank[i] + 1] += 1
		_left[c] = n
		if sub == WON:
			line.append({"t": "play", "i": i})
			return WON
		if sub == UNSURE:
			return UNSURE
	if turned < _draws.size():
		var sub := _dfs(table, turned + 1, _draws[turned])
		if sub == WON:
			line.append({"t": "draw"})
			return WON
		if sub == UNSURE:
			return UNSURE
	return LOST
