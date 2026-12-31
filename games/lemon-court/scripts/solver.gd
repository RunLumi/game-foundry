extends RefCounted
## Finds the best play there is, exactly. Given the tiles that must lie on the table and the tiles that may
## be added, it finds groups that use all of the first and as many (or as much) of the second as possible.
##
## It goes through the numbers 1 to 13 once. All that matters of what came before is, for each colour, how
## long the (at most two) runs are that end at the number before: 0, 1, 2 or "3 and more"; and how many
## lemons are used. For every such state only the best way to get there is kept. (The idea is known from
## the literature: den Hertog and Hulshof 2006, van Rijn, Takes and Vis 2015. The code is ours.)
## Pure: no scene, safe in a worker thread.

const Tiles = preload("res://scripts/tiles.gd")

const TILE := 1000  # points for one more tile; ties go to fewer, longer groups
const NONE := -1000000000
## Open runs of one colour, shorter first.
const PAIRS := [[0, 0], [0, 1], [0, 2], [0, 3], [1, 1], [1, 2], [1, 3], [2, 2], [2, 3], [3, 3]]
const FREE := [true, false, false, true, false, false, false, false, false, true]  # both may end here

static var _pair_id := {}
static var _steps: Array = []  # pair -> [[run tiles, way, next pair, runs begun]]
static var _sets: Array = []  # [[tiles of each colour that go into sets], number of sets]


static func _static_init() -> void:
	for i in PAIRS.size():
		_pair_id[PAIRS[i][0] * 4 + PAIRS[i][1]] = i
	for p in PAIRS:
		var a: int = p[0]
		var b: int = p[1]
		var ways: Array = []
		if a % 3 == 0 and b % 3 == 0:
			ways.append([0, 0, 0, 0])
		if b % 3 == 0:  # the shorter one goes on, the longer one ends
			ways.append([1, 1, _pair(0, mini(3, a + 1)), 1 if a == 0 else 0])
		if a % 3 == 0 and b != a:
			ways.append([1, 2, _pair(0, mini(3, b + 1)), 1 if b == 0 else 0])
		ways.append([2, 3, _pair(mini(3, a + 1), mini(3, b + 1)), (1 if a == 0 else 0) + (1 if b == 0 else 0)])
		_steps.append(ways)
	for code in 81:
		var g := [code % 3, code / 3 % 3, code / 9 % 3, code / 27]
		var twos := g.count(2)
		var ones := g.count(1)
		if code == 0:
			_sets.append([g, 0])
		elif twos == 0 and ones >= 3:
			_sets.append([g, 1])
		elif twos * 2 + ones >= 6 and twos >= 2:
			_sets.append([g, 2])


## How many lemons a colour's open runs still need at the least, to get to three: looked up two numbers ahead.
static func _debts(must: Array, may: Array, n: int) -> Array:
	var out: Array = []
	for c in Tiles.COLORS:
		var one: int = must[c][n + 1].size() + may[c][n + 1].size() if n < Tiles.TOP else -99
		var two: int = must[c][n + 2].size() + may[c][n + 2].size() if n < Tiles.TOP - 1 else -99
		var row := PackedInt32Array()
		for p in PAIRS:
			var ones: int = p.count(1)
			var short: int = ones + p.count(2)
			row.append((maxi(0, short - one) if short > 0 else 0) + (maxi(0, ones - two) if ones > 0 else 0))
		out.append(row)
	return out


static func _pair(a: int, b: int) -> int:
	return _pair_id[mini(a, b) * 4 + maxi(a, b)]


## `fixed` must all be used, `extra` may be. `by_value` counts the numbers laid instead of the tiles (for the
## first play). `lemon` is what laying a lemon from `extra` is worth.
## {} when `fixed` cannot be arranged; else {"groups", "used" (from extra), "score"}.
static func solve(fixed: Array, extra: Array, by_value: bool = false, lemon: int = TILE) -> Dictionary:
	var must: Array = []
	var may: Array = []
	for c in Tiles.COLORS:
		must.append([])
		may.append([])
		for n in Tiles.TOP + 1:
			must[c].append([])
			may[c].append([])
	var lemons_must: Array = []
	var lemons_may: Array = []
	for id in fixed:
		if Tiles.is_lemon(id):
			lemons_must.append(id)
		else:
			must[Tiles.color(id)][Tiles.number(id)].append(id)
	for id in extra:
		if Tiles.is_lemon(id):
			lemons_may.append(id)
		else:
			may[Tiles.color(id)][Tiles.number(id)].append(id)
	# Most tiles usually fit: look first only at plays that leave no tile in the hand, then one, three, seven.
	# The first answer that nothing with more tiles left could beat is the best one.
	var plain := extra.size() - lemons_may.size()
	for spare in ([] if by_value else [0, 1, 3, 7]):
		if spare >= plain:
			break
		var out := _search(must, may, lemons_must, lemons_may, extra, false, lemon, spare)
		if not out.is_empty() and int(out["score"]) > (plain - spare - 1) * TILE + lemons_may.size() * maxi(0, lemon):
			return out
	return _search(must, may, lemons_must, lemons_may, extra, by_value, lemon, -1)


## `spare`: how many plain tiles of the hand may stay there; -1 for any number.
static func _search(must: Array, may: Array, lemons_must: Array, lemons_may: Array, extra: Array, by_value: bool, lemon: int, spare: int) -> Dictionary:
	var lemons := lemons_must.size() + lemons_may.size()
	var passed := 0  # tiles of the hand up to this number
	var swap := not lemons_must.is_empty()  # a table lemon may take a place that a tile from the hand could fill
	var best := {0: 0}  # state -> points; a state is four pairs (base 10) and the lemons used
	var trail: Array = []
	for n in range(1, Tiles.TOP + 1):
		var next := {}
		var how := {}
		var worth := n * TILE if by_value else TILE
		var t := PackedInt32Array()
		var top := PackedInt32Array()
		for c in Tiles.COLORS:
			t.append(must[c][n].size())
			top.append(t[c] + may[c][n].size())
			passed += may[c][n].size()
		var debts := _debts(must, may, n)
		var least := NONE if spare < 0 else (passed - spare) * TILE - 500  # 500: more than all ties together
		for si in _sets.size():
			var g: Array = _sets[si][0]
			var short := 0
			for c in Tiles.COLORS:
				short += maxi(0, int(g[c]) - top[c])
			if short > lemons:
				continue
			var layer := best
			var path := {}
			for key in best:
				path[key] = [key, 0]
			var unit := 1
			for c in Tiles.COLORS:
				var to := {}
				var to_path := {}
				var gc: int = g[c]
				for key in layer:
					var p: int = key / unit % 10
					var used: int = key / 10000
					var sofar: int = layer[key]
					for w in _steps[p]:
						var need: int = gc + int(w[0])
						if need < t[c]:
							continue
						var debt: int = debts[c][w[2]]
						var real := mini(top[c], need)
						while real >= t[c]:
							var with := used + need - real
							if with + debt > lemons:
								break
							var points: int = sofar + (real - t[c]) * worth - int(w[3])
							if by_value:
								points += (need - real) * worth
							var k: int = key + (int(w[2]) - p) * unit + (with - used) * 10000
							if points > int(to.get(k, NONE)):
								to[k] = points
								var before: Array = path[key]
								to_path[k] = [before[0], int(before[1]) | ((int(w[1]) | real << 2) << (4 * c))]
							if not swap:
								break
							real -= 1
				layer = to
				path = to_path
				unit *= 10
				if layer.is_empty():
					break
			for key in layer:
				var points: int = int(layer[key]) - int(_sets[si][1])
				if points > least and points > int(next.get(key, NONE)):
					next[key] = points
					how[key] = [path[key][0], path[key][1], si]
		best = next
		trail.append(how)
		if best.is_empty():
			return {}
	var end := -1
	var end_points := NONE
	for key in best:
		var used: int = key / 10000 - lemons_must.size()
		if used < 0 or not (FREE[key % 10] and FREE[key / 10 % 10] and FREE[key / 100 % 10] and FREE[key / 1000 % 10]):
			continue
		var points: int = int(best[key]) + (0 if by_value else used * lemon)
		if points > end_points:
			end_points = points
			end = key
	if end < 0:
		return {}
	return _build(must, may, lemons_must + lemons_may, trail, end, end_points, extra)


## Walks the kept ways back and lays the tiles.
static func _build(must: Array, may: Array, lemons: Array, trail: Array, end: int, points: int, extra: Array) -> Dictionary:
	var ways: Array = []
	var key := end
	for i in range(Tiles.TOP - 1, -1, -1):
		var h: Array = trail[i][key]
		ways.push_front(h)
		key = h[0]
	var open: Array = [[[], []], [[], []], [[], []], [[], []]]
	var groups: Array = []
	for n in range(1, Tiles.TOP + 1):
		var code: int = ways[n - 1][1]
		var g: Array = _sets[ways[n - 1][2]][0]
		var spare: Array = []  # [colour] tiles left over for sets
		for c in Tiles.COLORS:
			var bits := code >> (4 * c) & 15
			var way := bits & 3
			var real := bits >> 2
			var pool: Array = (must[c][n] + may[c][n]).slice(0, real)
			var run_tiles: int = [0, 1, 1, 2][way]
			while pool.size() < int(g[c]) + run_tiles:
				pool.append(lemons.pop_front())
			var two: Array = open[c]
			if way == 0 or way == 1:
				_end(two[1], groups)
				two[1] = []
			if way == 0 or way == 2:
				_end(two[0], groups)
				two[0] = []
			if way == 1 or way == 3:
				two[0].append(pool.pop_front())
			if way == 2 or way == 3:
				two[1].append(pool.pop_front())
			if mini(3, two[0].size()) > mini(3, two[1].size()):
				two.reverse()
			spare.append(pool)
		var first: Array = []
		var second: Array = []
		for c in Tiles.COLORS:
			if spare[c].size() == 2:
				first.append(spare[c][0])
				second.append(spare[c][1])
		for c in Tiles.COLORS:
			if spare[c].size() == 1:
				(first if first.size() <= second.size() or _sets[ways[n - 1][2]][1] == 1 else second).append(spare[c][0])
		_end(first, groups)
		_end(second, groups)
	for c in Tiles.COLORS:
		_end(open[c][0], groups)
		_end(open[c][1], groups)
	var laid := {}
	for group in groups:
		for id in group:
			laid[id] = true
	return {"groups": groups, "used": extra.filter(func(id: int) -> bool: return laid.has(id)), "score": points}


static func _end(tiles: Array, groups: Array) -> void:
	if not tiles.is_empty():
		groups.append(tiles.duplicate())
