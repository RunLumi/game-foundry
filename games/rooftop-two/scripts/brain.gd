extends RefCounted
## The other three players, and the hint. look() copies what one seat may know; nothing else is read after that.
## The cards nobody has seen are dealt out at random, the most promising moves are played to the end with simple
## manners, and the one that left the seat with the fewest points against the others is chosen. Two manners always
## hold: cards that empty the hand are played, and a single card before somebody who holds one card is the highest.
## Work is cut into steps of about a millisecond, so the screen never waits.

const Combo = preload("res://scripts/combo.gd")

## Imagined deals for each move; easy has none. Each level was measured to be stronger than the one before, and more
## deals than these did not help (DESIGN.md › The other players).
const TRIES := {"easy": 0, "steady": 3, "sharp": 30}
const HINT_TRIES := 60
const MOST_MOVES := 9  # moves that are tried out; the others were worse at first sight
const OUT_FIRST := 4.0  # what being out first is worth besides the points

var seen: Dictionary = {}
var moves: Array = []  # [cards, groups left, sum of points, hands won]
var tried := 0
var _want := 0
var _rng := RandomNumberGenerator.new()
var _sort: Array = []
var _ready_ := false
var _unseen: Array = []


## All that a player at the table can see.
static func look(g, seat: int) -> Dictionary:
	return {"rules": g.rules, "locks": g.locks, "hand": g.hand(seat).duplicate(), "seat": seat, "played": g.played(),
		"counts": range(4).map(func(s: int) -> int: return g.hand(s).size()), "top": g.top.duplicate(), "top_seat": g.top_seat,
		"out": range(4).map(func(s: int) -> bool: return g.has_passed(s)), "first": g.is_first()}


static func unseen_by(view: Dictionary) -> Array:
	var gone := {}
	for c in view["hand"] + view["played"]:
		gone[c] = true
	return range(52).filter(func(c: int) -> bool: return not gone.has(c))


func begin(view: Dictionary, tries: int, seed_: int) -> void:
	seen = view
	_want = tries
	_rng.seed = seed_
	_unseen = unseen_by(view)
	_sort = Combo.options(view["hand"], view["top"], view["rules"])
	if view["first"]:
		_sort = _sort.filter(func(o: Array) -> bool: return 0 in o)
	moves = []
	if not view["top"].is_empty():
		moves.append([[], _weight(groups_of(view["hand"], view["rules"])), 0.0, 0])


func is_done() -> bool:
	return _want == 0 or _ready_ and (tried >= _want or moves.size() == 1)


func step() -> void:
	if not _sort.is_empty():
		for _k in mini(2, _sort.size()):
			var o: Array = _sort.pop_back()
			var rest: Array = seen["hand"].filter(func(c: int) -> bool: return not c in o)
			moves.append([o, _weight(groups_of(rest, seen["rules"])) + _height(o) * 0.5, 0.0, 0])
		return
	if not _ready_:
		_choose()
		return
	_try()


static func _height(o: Array) -> float:
	return o.reduce(func(n: int, c: int) -> int: return n + maxi(0, (c >> 2) - 9), 0) * (0.2 if o.size() == 5 else 0.5)


## Passing and going out are always tried; of the others the ones that leave the best cards.
func _choose() -> void:
	_ready_ = true
	var done := moves.filter(func(m: Array) -> bool: return m[0].size() == seen["hand"].size())
	if not done.is_empty():
		moves = [done[0]]
		return
	if _next_has_one():
		moves = moves.filter(func(m: Array) -> bool: return m[0].size() != 1 or m[0][0] == seen["hand"].max())
	var pass_: Array = moves.filter(func(m: Array) -> bool: return m[0].is_empty())
	var rest := moves.filter(func(m: Array) -> bool: return not m[0].is_empty())
	rest.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] if a[1] != b[1] else a[0] < b[0])
	var kept := rest.slice(0, MOST_MOVES)
	# The highest answer may be the only one that stops somebody with a single card.
	if not pass_.is_empty() and rest.size() > MOST_MOVES:
		rest.sort_custom(func(a: Array, b: Array) -> bool: return a[0][-1] > b[0][-1])
		if not rest[0] in kept:
			kept.append(rest[0])
	moves = pass_ + kept


## The next player who is still in this round holds a single card.
func _next_has_one() -> bool:
	for k in range(1, 4):
		var s: int = (seen["seat"] + k) % 4
		if not seen["out"][s] or seen["top"].is_empty():
			return seen["counts"][s] == 1
	return false


## How good a hand is without its luck: how many turns it needs, high cards counting less.
static func _weight(groups: Array) -> float:
	var n := 0.0
	for g in groups:
		var high: int = g[1] if g[0] < 5 else 30 + (g[1] / 1000) * 3
		n += 1.0 - 0.75 * clampf((high - 26.0) / 24.0, 0.0, 1.0)
	return n


## One imagined deal, every move played to its end in it.
func _try() -> void:
	tried += 1
	var pool := _unseen.duplicate()
	for i in range(pool.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: int = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	var base: Array = [[], [], [], []]
	var at := 0
	for s in 4:
		if s != seen["seat"]:
			var n: int = seen["counts"][s]
			base[s] = groups_of(pool.slice(at, at + n), seen["rules"])
			at += n
	var luck := _rng.randi()
	for m in moves:
		var mine: Array = seen["hand"].filter(func(c: int) -> bool: return not c in m[0])
		var groups: Array = base.map(func(x: Array) -> Array: return x.duplicate())
		groups[seen["seat"]] = groups_of(mine, seen["rules"])
		var counts: Array = seen["counts"].duplicate()
		counts[seen["seat"]] = mine.size()
		_rng.seed = luck  # the same chances for every move
		var end := _playout(groups, counts, m[0])
		var sum := 0.0
		for s in 4:
			var price: int = end[s] * (3 if end[s] == 13 else 2 if end[s] >= 10 else 1)
			sum += -price if s == seen["seat"] else price / 3.0
		if end[seen["seat"]] == 0:
			sum += OUT_FIRST
			m[3] += 1
		m[2] += sum
	_rng.seed = luck + tried


## Plays on with simple manners: lead the weakest group, answer with the weakest that is enough, keep twos back
## while nobody is near the end. Returns the cards left to each.
func _playout(groups: Array, counts: Array, first: Array) -> Array:
	var me: int = seen["seat"]
	var out: Array = seen["out"].duplicate()
	var locks: bool = seen["locks"]
	var size := 0
	var high := -1
	var owner: int = seen["top_seat"]
	if not seen["top"].is_empty():
		size = seen["top"][1]
		high = seen["top"][2]
	if first.is_empty():
		out[me] = true
	else:
		var r := Combo.read(first, seen["rules"])
		size = r[1]
		high = r[2]
		owner = me
		if not locks:
			out = [false, false, false, false]
		if counts[me] == 0:
			return counts
	var turn := me
	for _guard in 240:
		# Who is next?
		var next := -1
		for k in range(1, 4):
			var s := (turn + k) % 4
			if size > 0 and s == owner:
				break
			if not out[s] or size == 0:
				next = s
				break
		if next < 0:
			next = owner
			size = 0
			out = [false, false, false, false]
		turn = next
		var near: int = mini(counts[(turn + 1) % 4], mini(counts[(turn + 2) % 4], counts[(turn + 3) % 4]))
		var i := _lead(groups[turn], near) if size == 0 else _answer(groups, turn, size, high, near)
		if i < 0:
			out[turn] = true
			continue
		var g: Array = groups[turn][i]
		groups[turn].remove_at(i)
		size = g[0]
		high = g[1]
		owner = turn
		counts[turn] -= size
		if not locks:
			out = [false, false, false, false]
		if counts[turn] == 0:
			return counts
	return counts


static func _lead(mine: Array, near: int) -> int:
	var best := 0
	var least := INF
	for i in mine.size():
		var g: Array = mine[i]
		var v: float = float(g[1]) - g[0] * 3.0 if g[0] < 5 else float(g[1] / 1000) * 5.0 - 12.0
		if near == 1 and g[0] == 1:
			v = 200.0 - g[1]  # somebody waits with one card: singles last, and then from the top
		if v < least:
			least = v
			best = i
	return best


func _answer(groups: Array, who: int, size: int, high: int, near: int) -> int:
	var mine: Array = groups[who]
	var best := -1
	var least := 1000000
	var top := -1
	for i in mine.size():
		var g: Array = mine[i]
		if g[0] == size and g[1] > high:
			if g[1] < least:
				least = g[1]
				best = i
			if top < 0 or g[1] > mine[top][1]:
				top = i
	if best >= 0:
		if size == 1 and near == 1:
			return top
		if size < 3 and least >= 44 and near > 5 and mine.size() > 4 and _rng.randf() < 0.5:
			return -1
		return best
	if size == 1 and (near <= 4 or high < 40 and _rng.randf() < 0.35):
		# Break a pair of aces or twos, or any pair that is high enough when somebody is nearly out.
		for i in mine.size():
			var g: Array = mine[i]
			if g[0] == 2 and g[1] > high and (g[1] >= 44 or near <= 2):
				var low: int = g[2]
				mine.remove_at(i)
				mine.append([1, low, -1])
				mine.append([1, g[1], -1])
				return mine.size() - 1
	return -1


## Cuts a hand into plays: [number of cards, strength, the other card of a pair]. Of three ways the one with the
## least weight.
static func groups_of(hand: Array, rules: String) -> Array:
	var by: Array = [[], [], [], [], [], [], [], [], [], [], [], [], []]
	for c in hand:
		by[c >> 2].append(c)
	var best := _rest(by)
	if hand.size() < 5:
		return best
	var least := _weight(best)
	for way in 3:
		var g := _cut(hand, rules, way)
		var w := _weight(g)
		if w < least:
			least = w
			best = g
	return best


static func _cut(hand: Array, rules: String, way: int) -> Array:
	var left := hand.duplicate()
	left.sort()
	var out: Array = []
	for _round in 2:
		if left.size() < 5:
			break
		var five: Array = []
		for kind in ([0, 1, 2] if way == 0 else [1, 0, 2] if way == 1 else [2, 0, 1]):
			five = _straight(left, rules) if kind == 0 else _flush(left) if kind == 1 else _full(left)
			if not five.is_empty():
				break
		if five.is_empty():
			break
		out.append([5, Combo.read(five, rules)[2], -1])
		for c in five:
			left.erase(c)
	var by: Array = [[], [], [], [], [], [], [], [], [], [], [], [], []]
	for c in left:
		by[c >> 2].append(c)
	return out + _rest(by)


static func _rest(by: Array) -> Array:
	var out: Array = []
	for g in by:
		match g.size():
			1:
				out.append([1, g[0], -1])
			2:
				out.append([2, maxi(g[0], g[1]), mini(g[0], g[1])])
			3:
				out.append([3, maxi(g[0], maxi(g[1], g[2])), -1])
			4:
				var s: Array = g.duplicate()
				s.sort()
				out.append([2, s[1], s[0]])
				out.append([2, s[3], s[2]])
	return out


## The lowest straight that takes single cards where it can.
static func _straight(s: Array, rules: String) -> Array:
	var by: Array = [[], [], [], [], [], [], [], [], [], [], [], [], []]
	for c in s:
		by[c >> 2].append(c)
	var best: Array = []
	var least := 99
	for a in (9 if rules == "manila" else 8):
		var cost := 0
		for k in 5:
			var n: int = by[a + k].size()
			cost += 99 if n == 0 else 0 if n == 1 else 2
		if cost < least and cost < 7:
			least = cost
			best = [by[a][0], by[a + 1][0], by[a + 2][0], by[a + 3][0], by[a + 4][-1]]
	return best


static func _flush(s: Array) -> Array:
	for p in 4:
		var of: Array = s.filter(func(c: int) -> bool: return c & 3 == p)
		if of.size() >= 5:
			return of.slice(0, 5)
	return []


static func _full(s: Array) -> Array:
	var three: Array = []
	var two: Array = []
	var by: Array = [[], [], [], [], [], [], [], [], [], [], [], [], []]
	for c in s:
		by[c >> 2].append(c)
	for g in by:
		if g.size() == 4:
			for o in s:
				if not o in g:
					return g + [o]
		if g.size() == 3 and three.is_empty():
			three = g
		elif g.size() == 2 and two.is_empty():
			two = g
	return three + two if not three.is_empty() and not two.is_empty() else []


## What a beginner does: leads the lowest thing in the hand and answers with the lowest that is enough, whatever it
## breaks up. Nothing is imagined.
func _by_manners() -> Array:
	var hand: Array = seen["hand"]
	if seen["top"].is_empty() and not seen["first"]:
		var near := 13
		for s in 4:
			if s != seen["seat"]:
				near = mini(near, seen["counts"][s])
		var groups := groups_of(hand, seen["rules"])
		return _cards(groups[_lead(groups, near)])
	var can := Combo.options(hand, seen["top"], seen["rules"])
	if seen["first"]:
		can = can.filter(func(o: Array) -> bool: return 0 in o)
	elif _next_has_one() and seen["top"][1] == 1 and not can.is_empty():
		return can[-1]
	return [] if can.is_empty() else can[0]


## The cards of a group: the first play of that strength the hand can make.
func _cards(g: Array) -> Array:
	match g[0]:
		1:
			return [g[1]]
		2:
			return [g[2], g[1]]
	for o in Combo.options(seen["hand"], [], seen["rules"]):
		if o.size() == g[0] and Combo.read(o, seen["rules"])[2] == g[1]:
			return o
	return []


## The best move: [cards, share of imagined deals in which this seat was out first, its average result].
func best() -> Array:
	if _want == 0:
		return [_by_manners(), 0.0, 0.0]
	var b: Array = moves[0]
	for m in moves:
		if m[2] > b[2]:
			b = m
	return [b[0], float(b[3]) / maxi(1, tried), b[2] / maxi(1, tried)]
