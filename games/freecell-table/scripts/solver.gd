extends RefCounted
## Looks for a way to win from a FreeCell position, in slices, so the table never stalls.
## Best-first search with the table's own rules: ordered runs move together and safe cards go
## home after every move.
##
## Fast because a column is a number: every column that comes up is kept once with its
## top card, its run length and what it adds to the score, so a move only looks at two columns.
## The weights were tuned on deals 1 to 300. A hard deal for one price of a filled free cell is
## often easy for another, so a search is given up early and tried again with the next price.

const R = preload("res://scripts/rules.gd")
enum {UNSURE, WON, LOST}

const CELL_COSTS := [3, 5, 1]  # one try for each
const TRY_LIMIT := 7000  # positions in one try from the table
const HOME := 9  # destinations: 0..7 a column, 8 a free cell, 9 the foundation
const CELL := 8
const FROM_CELL := 15
const TOP_SCORE := 511

var nodes := 0  # positions looked at in the last slice
var total := 0  # positions looked at since begin()

var _cell_cost := 3
var _start: Dictionary = {}
var _won_at := -1
# Columns, by number. 0 is the empty column.
var _ids: Dictionary = {}
var _cards: Array[PackedByteArray] = []
var _top := PackedInt32Array()
var _run := PackedInt32Array()
var _cost := PackedInt32Array()
var _mark := PackedInt64Array()
var _pop := PackedInt32Array()
var _put: Dictionary = {}
var _rng := RandomNumberGenerator.new()
# Positions found so far.
var _cols: Array[PackedInt32Array] = []
var _cells := PackedInt64Array()  # one bit for each card that is in a free cell
var _found := PackedInt32Array()  # cards home, four bits a suit
var _parent := PackedInt32Array()
var _move := PackedInt32Array()
var _depth := PackedInt32Array()
var _seen: Dictionary = {}
var _open: Array[PackedInt32Array] = []
var _low := 0


func begin(st: Dictionary, cell_cost: int = 3) -> void:
	_cell_cost = cell_cost
	_start = st
	_won_at = -1
	total = 0
	_rng.seed = 20261227
	_ids.clear()
	_put.clear()
	_cards.clear()
	_cols.clear()
	_seen.clear()
	for a in [_top, _run, _cost, _mark, _pop, _cells, _found, _parent, _move, _depth]:
		a.clear()
	_open.clear()
	_open.resize(TOP_SCORE + 1)
	_low = TOP_SCORE
	_id(PackedByteArray())
	var home := R.settle_all(st)
	var cols := PackedInt32Array()
	for col in home["cols"]:
		cols.append(_id(PackedByteArray(col)))
	var cells := 0
	for c in home["cells"]:
		if c != -1:
			cells |= 1 << int(c)
	var found := 0
	for s in 4:
		found |= int(home["found"][s]) << (s * 4)
	_add(cols, cells, found, -1, 0, 0)


## Looks at up to `budget` more positions. LOST means every position was tried.
func search(budget: int) -> int:
	nodes = 0
	if _won_at >= 0:
		return WON
	while nodes < budget:
		while _low < TOP_SCORE and _open[_low].is_empty():
			_low += 1
		var heap := _open[_low]
		if heap.is_empty():
			return LOST
		var at := heap[heap.size() - 1]
		heap.resize(heap.size() - 1)
		_open[_low] = heap
		nodes += 1
		total += 1
		if _found[at] == 0xDDDD:
			_won_at = at
			return WON
		_expand(at)
	return UNSURE


## The winning moves from the position given to begin(). The search sends safe cards home after
## every move. On a table that does not (`explicit`), those moves are written out as well, so the
## same win can be played in both settings of the switch.
func line(explicit: bool = false) -> Array:
	var packed: Array = []
	var at := _won_at
	while at > 0:
		packed.append(_move[at])
		at = _parent[at]
	packed.reverse()
	var out: Array = []
	var st := _send_home(_start, out if explicit else [])
	for p in packed:
		var from: int = p & 15
		var to: int = (p >> 4) & 15
		var m := {"n": (p >> 8) & 15}
		m["from"] = "cell" if from == FROM_CELL else "col"
		m["i"] = (st["cells"] as Array).find(p >> 12) if from == FROM_CELL else from
		m["to"] = "found" if to == HOME else ("cell" if to == CELL else "col")
		m["j"] = 0 if to == HOME else ((st["cells"] as Array).find(-1) if to == CELL else to)
		out.append(m)
		st = _send_home(R.apply(st, m), out if explicit else [])
	return out


static func _send_home(st: Dictionary, moves: Array) -> Dictionary:
	var m := R.auto_move(st)
	while not m.is_empty():
		moves.append(m)
		st = R.apply(st, m)
		m = R.auto_move(st)
	return st


## One call for tests, tools and captures: the winning line, or [] when none is found in time.
static func solve(st: Dictionary, budget: int = TRY_LIMIT, settled := false) -> Array:
	var s := new()
	for cost in CELL_COSTS:
		s.begin(st, cost)
		var result: int = s.search(budget)
		if result == WON:
			return s.line(not settled)
		if result == LOST:
			break
	return []


func _id(cards: PackedByteArray) -> int:
	if _ids.has(cards):
		return _ids[cards]
	var id := _cards.size()
	_ids[cards] = id
	_cards.append(cards)
	var n := cards.size()
	_top.append(cards[n - 1] if n > 0 else -1)
	# Its cost: one for each card that does not continue a run, one for each that covers a lower card.
	var cost := -4 if n == 0 else 0
	var least := 99
	var run := 1 if n > 0 else 0
	for i in n:
		var r := cards[i] % 13
		if i > 0:
			if _fits(cards[i], cards[i - 1]):
				run += 1
			else:
				run = 1
				cost += 1
		if r > least:
			cost += 1
		else:
			least = r
	_run.append(run)
	_cost.append(cost)
	_mark.append((_rng.randi() << 31) ^ _rng.randi())
	_pop.append(-1)
	return id


static func _fits(c: int, under: int) -> bool:
	return c % 13 == under % 13 - 1 and (c >= 13 and c < 39) != (under >= 13 and under < 39)


func _without_top(id: int) -> int:
	if _pop[id] < 0:
		var cards := _cards[id]
		_pop[id] = _id(cards.slice(0, cards.size() - 1))
	return _pop[id]


func _with(id: int, c: int) -> int:
	var k := id * 64 + c
	if not _put.has(k):
		var cards := _cards[id].duplicate()
		cards.append(c)
		_put[k] = _id(cards)
	return _put[k]


func _expand(at: int) -> void:
	var cols := _cols[at]
	var cells := _cells[at]
	var found := _found[at]
	var depth := _depth[at] + 1
	var held: Array = []
	if cells != 0:
		for c in 52:
			if cells & (1 << c):
				held.append(c)
	var free := R.CELLS - held.size()
	var gap := cols.find(0)
	var room := (free + 1) << cols.count(0)
	for c in held:
		var left: int = cells & ~(1 << c)
		if (found >> ((c / 13) * 4)) & 15 == c % 13:
			_add(cols, left, found + (1 << ((c / 13) * 4)), at, FROM_CELL | HOME << 4 | 1 << 8 | c << 12, depth)
		for j in 8:
			if j == gap or (cols[j] != 0 and _fits(c, _top[cols[j]])):
				var nx := cols.duplicate()
				nx[j] = _with(cols[j], c)
				_add(nx, left, found, at, FROM_CELL | j << 4 | 1 << 8 | c << 12, depth)
	for i in 8:
		var id := cols[i]
		if id == 0:
			continue
		var c := _top[id]
		var rest := _without_top(id)
		if (found >> ((c / 13) * 4)) & 15 == c % 13:
			var nx := cols.duplicate()
			nx[i] = rest
			_add(nx, cells, found + (1 << ((c / 13) * 4)), at, i | HOME << 4 | 1 << 8, depth)
		if free > 0:
			var nx := cols.duplicate()
			nx[i] = rest
			_add(nx, cells | (1 << c), found, at, i | CELL << 4 | 1 << 8, depth)
		var cards := _cards[id]
		var size := cards.size()
		for n in range(1, _run[id] + 1):
			var base := cards[size - n]
			for j in 8:
				if j == i:
					continue
				if cols[j] == 0:
					if j != gap or n == size or n > room >> 1:
						continue
				elif n > room or not _fits(base, _top[cols[j]]):
					continue
				var nx := cols.duplicate()
				var from := id
				var to := cols[j]
				for k in n:
					from = _without_top(from)
					to = _with(to, cards[size - n + k])
				nx[i] = from
				nx[j] = to
				_add(nx, cells, found, at, i | j << 4 | n << 8, depth)


func _add(cols: PackedInt32Array, cells: int, found: int, parent: int, move: int, depth: int) -> void:
	if parent >= 0:
		var again := true
		while again:
			again = false
			for s in 4:
				var r := (found >> (s * 4)) & 15
				if r > 12:
					continue
				if r > 1:  # aces and twos always go; others when nothing could still need them
					if s == 0 or s == 3:
						if (found >> 4) & 15 < r or (found >> 8) & 15 < r:
							continue
					elif found & 15 < r or (found >> 12) & 15 < r:
						continue
				var c := s * 13 + r
				if cells & (1 << c):
					cells &= ~(1 << c)
				else:
					var i := 0
					while i < 8 and _top[cols[i]] != c:
						i += 1
					if i == 8:
						continue
					cols[i] = _without_top(cols[i])
				found += 1 << (s * 4)
				again = true
	var key := cells * 0x5E3779B97F4A7C15
	var cost := 0
	var held := cells
	while held != 0:
		held &= held - 1
		cost += _cell_cost
	for id in cols:
		key += _mark[id]
		cost += _cost[id]
	if _seen.has(key):
		return
	_seen[key] = true
	var home := (found & 15) + ((found >> 4) & 15) + ((found >> 8) & 15) + (found >> 12)
	var score := clampi(cost + 2 * (52 - home) + 32 + depth / 2, 0, TOP_SCORE)
	var at := _cols.size()
	_cols.append(cols)
	_cells.append(cells)
	_found.append(found)
	_parent.append(parent)
	_move.append(move)
	_depth.append(depth)
	var heap := _open[score]
	heap.append(at)
	_open[score] = heap
	_low = mini(_low, score)
