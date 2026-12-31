extends SceneTree
## The rules of a group against a second, independent definition, and the solver against brute force:
## for small random hands every way to split the tiles into groups is tried, and the best number (and the
## best sum) of tiles laid must be the same. Also that what it lays is legal, and how long it takes.

const Tiles = preload("res://scripts/tiles.gd")
const Groups = preload("res://scripts/groups.gd")
const Solver = preload("res://scripts/solver.gd")

var checks := 0
var failures := 0
var memo := {}


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 20:
			print("FAIL: ", what)


func _initialize() -> void:
	groups()
	brute(false, 420)
	brute(true, 160)
	known()
	speed()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Is it a group? Asked by naming every group there is, not by looking at the tiles.
func _named(ids: Array) -> bool:
	var lemons: int = ids.filter(Tiles.is_lemon).size()
	var have: Array = ids.filter(func(i: int) -> bool: return not Tiles.is_lemon(i)).map(func(i: int) -> int: return i % 52)
	if have.is_empty():
		return false
	for n in range(1, 14):
		for leave in range(-1, 4):
			var want: Array = range(4).filter(func(c: int) -> bool: return c != leave).map(func(c: int) -> int: return c * 13 + n - 1)
			if want.size() == ids.size() and _fills(want, have, lemons):
				return true
	for c in 4:
		for from in range(1, 14 - ids.size() + 1):
			var want: Array = range(from, from + ids.size()).map(func(n: int) -> int: return c * 13 + n - 1)
			if ids.size() >= 3 and _fills(want, have, lemons):
				return true
	return false


func _fills(want: Array, have: Array, lemons: int) -> bool:
	var open := want.duplicate()
	for h in have:
		if not h in open:
			return false
		open.erase(h)
	return open.size() == lemons


func groups() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var good := 0
	for _k in 24000:
		var ids: Array = []
		var n := rng.randi_range(2, 6)
		var base := rng.randi_range(0, 3)
		var at := rng.randi_range(1, 11)
		while ids.size() < n:
			var id: int = rng.randi_range(104, 105) if rng.randf() < 0.15 else Tiles.make(base if rng.randf() < 0.7 else rng.randi_range(0, 3), clampi(at + (rng.randi_range(0, 3) if rng.randf() < 0.6 else 0), 1, 13), rng.randi_range(0, 1))
			if not id in ids:
				ids.append(id)
		var read := Groups.read(ids)
		expect(read.is_empty() == not _named(ids), "group %s" % str(ids))
		if not read.is_empty():
			good += 1
			var sum := 0
			for i in ids.size():
				sum += read["as"][i][1]
				var id: int = read["tiles"][i]
				expect(Tiles.is_lemon(id) or [Tiles.color(id), Tiles.number(id)] == read["as"][i], "each tile stands for itself")
			expect(sum == read["sum"] and read["tiles"].size() == ids.size(), "the sum is what the tiles stand for")
	expect(good > 800, "enough of them are groups (%d)" % good)


## The most points any split can lay; every tile in `must` has to be used. By removing one group after another.
func _brute(ids: Array, must: Array, by_value: bool) -> int:
	memo = {}
	var masks: Array = []
	for m in range(1, 1 << ids.size()):
		var pick: Array = []
		for i in ids.size():
			if m >> i & 1:
				pick.append(ids[i])
		if pick.size() >= 3 and pick.size() <= 13:
			var read := Groups.read(pick)
			if not read.is_empty():
				masks.append([m, read["sum"] if by_value else pick.filter(func(i: int) -> bool: return not i in must).size()])
	var need := 0
	for i in ids.size():
		if ids[i] in must:
			need |= 1 << i
	return _go((1 << ids.size()) - 1, masks, need)


func _go(free: int, masks: Array, need: int) -> int:
	if memo.has(free):
		return memo[free]
	var out := 0 if free & need == 0 else -999
	for m in masks:
		if m[0] & free == m[0]:
			out = maxi(out, m[1] + _go(free & ~int(m[0]), masks, need))
	memo[free] = out
	return out


func brute(by_value: bool, times: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + times
	var plays := 0
	for k in times:
		# Few numbers and colours, so that there is much to arrange.
		var pool: Array = []
		var low := rng.randi_range(1, 8)
		for id in 104:
			if Tiles.number(id) >= low and Tiles.number(id) <= low + 4 and Tiles.color(id) < 2 + k % 3:
				pool.append(id)
		var ids: Array = []
		if k % 3 > 0:
			ids.append(104)
		if k % 5 == 0:
			ids.append(105)
		while ids.size() < 10:
			var id: int = pool[rng.randi_range(0, pool.size() - 1)]
			if not id in ids:
				ids.append(id)
		var must: Array = []
		if not by_value and k % 2 == 0:  # a real group lies on the table
			var three := [Tiles.make(0, low + 1), Tiles.make(0, low + 2), 104 if k % 4 == 0 else Tiles.make(0, low + 3)]
			for id in three:
				if not id in ids:
					ids.append(id)
			must = three
		var extra: Array = ids.filter(func(i: int) -> bool: return not i in must)
		var s := Solver.solve(must, extra, by_value)
		var want := _brute(ids, must, by_value)
		expect(not s.is_empty(), "there is an answer")
		if s.is_empty():
			continue
		var got := 0
		var seen := {}
		for g in s["groups"]:
			var read := Groups.read(g)
			expect(not read.is_empty(), "a laid group is legal: %s" % str(g))
			if by_value and not read.is_empty():
				got += int(read["sum"])
			for id in g:
				expect(not seen.has(id) and id in ids, "each tile once")
				seen[id] = true
		if not by_value:
			got = s["used"].size()
		expect(must.all(func(i: int) -> bool: return seen.has(i)), "the table stays on the table")
		expect(got == want, "best is %d, solver laid %d: must %s extra %s" % [want, got, str(must), str(extra)])
		plays += 1 if want > 0 else 0
	expect(plays > times / 3, "enough hands had a play (%d of %d)" % [plays, times])


func known() -> void:
	var b := func(n: int, copy: int = 0) -> int: return Tiles.make(0, n, copy)
	var s := Solver.solve([b.call(3), b.call(4), b.call(5), b.call(6), b.call(7)], [b.call(5, 1)])
	expect(s["groups"].size() == 2 and s["used"].size() == 1, "a run opens in the middle for a second 5")
	s = Solver.solve([Tiles.make(0, 5), Tiles.make(1, 5), Tiles.make(2, 5), 104], [Tiles.make(3, 5)])
	expect(s["used"].is_empty(), "a lemon on the table cannot be sent away")
	s = Solver.solve([Tiles.make(0, 5), Tiles.make(1, 5), Tiles.make(2, 5), 104], [Tiles.make(3, 5), b.call(6), b.call(7)])
	expect(s["used"].size() == 3, "but it can move to where it is needed")
	expect(Solver.solve([b.call(1), b.call(2)], [b.call(9)]).is_empty(), "a table that cannot be arranged has no answer")
	s = Solver.solve([], [104, 105, b.call(5), b.call(9), b.call(9, 1)], false, -1500)
	expect(s["used"].is_empty(), "a lemon is kept when little goes with it")


## A late table: a whole bag of which much is laid.
func speed() -> void:
	var worst := 0
	var sum := 0
	var times := 24
	for k in times:
		var ids := Tiles.mixed(k)
		var on := Solver.solve([], ids.slice(0, 70))
		var hand: Array = ids.slice(70, 84)
		var table: Array = []
		for g in on["groups"]:
			table.append_array(g)
		var from := Time.get_ticks_usec()
		var s := Solver.solve(table, hand)
		var took := Time.get_ticks_usec() - from
		expect(not s.is_empty(), "a full table has an answer")
		worst = maxi(worst, took)
		sum += took
	print("late table, about 65 tiles: mean %d ms, worst %d ms" % [sum / times / 1000, worst / 1000])
	expect(worst < 3000000, "never longer than three seconds on this machine")
