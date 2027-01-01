extends SceneTree
## The arithmetic: groups of plates, the exact forecast against a plain recursion written differently, and the forecast
## against boxes really played.

const Check = preload("res://tests/check.gd")
const Rules = preload("res://scripts/rules.gd")
const Dice = preload("res://scripts/dice.gd")
const Box = preload("res://scripts/box.gd")

var t := Check.new()
var memo := {}


## The same forecast from sorted lists instead of masks, one throw of the dice after another.
func slow(up: Array) -> Array:
	if up.is_empty():
		return [0.0, 1.0]
	if memo.has(up):
		return memo[up]
	var best := [INF, 0.0]
	for dice in ([1, 2] if up.max() <= 6 else [2]):
		var e := 0.0
		var p := 0.0
		for a in range(1, 7):
			for b in (range(1, 7) if dice == 2 else [0]):
				var then := choose(up, a + b)
				e += then[0]
				p += then[1]
		var n := 36.0 if dice == 2 else 6.0
		if e / n < best[0] - 1e-9 or (e / n < best[0] + 1e-9 and p / n > best[1]):
			best = [e / n, p / n]
	memo[up] = best
	return best


func choose(up: Array, sum: int) -> Array:
	var best := [INF, 0.0]
	for g in parts(up, sum):
		var rest := up.filter(func(x: int) -> bool: return not x in g)
		var then := slow(rest)
		if then[0] < best[0] - 1e-9 or (then[0] < best[0] + 1e-9 and then[1] > best[1]):
			best = then
	return [float(up.reduce(func(a: int, b: int) -> int: return a + b)), 0.0] if best[0] == INF else best


func parts(up: Array, sum: int) -> Array:
	if sum == 0:
		return [[]]
	var out := []
	for i in up.size():
		if up[i] <= sum:
			for rest in parts(up.slice(i + 1), sum - up[i]):
				out.append([up[i]] + rest)
	return out


func _initialize() -> void:
	t.that(Rules.points(511) == 45 and Rules.points(1023) == 55 and Rules.points(4095) == 78, "points of a full box")
	t.that(Array(Rules.plates(0b100101)) == [1, 3, 6], "plates of a mask")
	t.that(Rules.ways(9, 511, 5).size() == 3, "5 can be 5, 1+4, 2+3")
	t.that(Rules.ways(12, 4095, 12).size() == 15, "12 in fifteen ways")
	t.that(Array(Rules.ways(9, 511, 1)) == [1] and Rules.ways(9, 510, 1).is_empty(), "1 only with plate 1")
	t.that(Rules.can_take_one(0b111111) and not Rules.can_take_one(0b1000000) and not Rules.can_take_one(0), "one die only below 7")
	for dice in [1, 2]:
		t.that(range(0, 14).reduce(func(a: int, s: int) -> int: return a + Rules.chances(dice, s), 0) == [6, 36][dice - 1], "chances add up")
	for size in Rules.SIZES:
		for mask in (range(1 << size) if size == 9 else range(0, 1 << size, 7 if size == 10 else 97)):
			var want := slow(Array(Rules.plates(mask)))
			t.that(absf(want[0] - Rules.forecast(size, mask)) < 1e-9, "forecast %d of %d" % [mask, size])
			t.that(absf(want[1] - Rules.shut_chance(size, mask)) < 1e-9, "shut chance %d of %d" % [mask, size])
			if mask > 0:
				t.that(absf(Rules.forecast_with(size, mask, Rules.best_dice(size, mask)) - want[0]) < 1e-9, "best dice %d of %d" % [mask, size])
				for sum in range(1, 13):
					var g := Rules.best_way(size, mask, sum)
					t.that((g == 0) == Rules.ways(size, mask, sum).is_empty() and (g == 0 or g in Rules.ways(size, mask, sum)), "best way is a way")
		print("size %d: forecast %.3f, shuts %.2f %%" % [size, Rules.forecast(size, Rules.full(size)), 100.0 * Rules.shut_chance(size, Rules.full(size))])
	_play(9, 3000)
	_dice()
	t.finish(self, "rules")


## The harbour master's real boxes come out at the forecast.
func _play(size: int, n: int) -> void:
	var sum := 0.0
	var squares := 0.0
	var shut := 0
	for i in n:
		var left := Box.master(size, 1000 + i * 7919)
		sum += left
		squares += left * left
		shut += int(left == 0)
	var mean := sum / n
	var spread := sqrt((squares / n - mean * mean) / n)
	t.that(absf(mean - Rules.forecast(size, Rules.full(size))) < 4.0 * spread, "played %.2f, forecast %.2f" % [mean, Rules.forecast(size, Rules.full(size))])
	t.that(absf(float(shut) / n - Rules.shut_chance(size, Rules.full(size))) < 4.0 * sqrt(0.1 * 0.9 / n), "shut %d of %d" % [shut, n])
	print("played %d boxes: %.2f left, %d shut" % [n, mean, shut])


func _dice() -> void:
	var seen := PackedInt32Array()
	seen.resize(36)
	for s in 400:
		for i in 30:
			var p := Dice.pair(s + 1, i)
			seen[(p[0] - 1) * 6 + p[1] - 1] += 1
			t.that(p == Dice.pair(s + 1, i), "the same throw again")
	var chi := 0.0
	for c in seen:
		chi += pow(c - 12000 / 36.0, 2) / (12000 / 36.0)
	t.that(chi < 66.6, "36 pairs equally often, chi square %.1f" % chi)  # 0.1 % point for 35 degrees of freedom
	print("dice: chi square %.1f of 66.6" % chi)
