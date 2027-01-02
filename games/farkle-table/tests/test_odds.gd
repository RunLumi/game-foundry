extends SceneTree
## The value of a turn, checked three ways: small cases by hand, 60,000 played turns against the promise,
## and no other way of playing beats it.
const R = preload("res://scripts/rules.gd")
const Odds = preload("res://scripts/odds.gd")
const Dice = preload("res://scripts/dice.gd")
var failures := 0


func expect(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func play(odds: Odds, seed_no: int, turns: int, rule: Callable) -> Array:
	var total := 0.0
	var squares := 0.0
	for t in turns:
		var p := 0
		var n := 6
		for k in 60:
			var dice := Dice.roll(seed_no, 0, t, k, n)
			var options := odds.choices(dice, p)
			if options.is_empty():
				p = 0
				break
			var pick: Dictionary = rule.call(options, dice)
			p = pick["total"]
			n = pick["rest"]
			if pick.get("stop", false):
				break
		var gain := odds.bank(p)
		total += gain
		squares += gain * gain
	var mean := total / turns
	return [mean, sqrt(maxf(0.0, squares / turns - mean * mean) / turns)]


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	for name in ["table", "bonus"]:
		var h := R.preset(name)
		var odds := Odds.new(h)
		var promise := odds.worth(6, 0)
		var chances := 0.0
		var flat: PackedFloat64Array = Odds.rolls_of(h)[6]
		var i := 0
		while i < flat.size():
			chances += flat[i]
			i += 2 + int(flat[i + 1]) * 2
		expect(absf(chances - (1.0 - R.bust_probability(6, h))) < 1e-9, "%s: rolls with a score add up" % name)
		var perfect := play(odds, 99, 15000, func(o: Array, _d: Array) -> Dictionary:
			var c: Dictionary = o[0].duplicate()
			c["stop"] = c["bank"] >= c["roll"]
			return c)
		expect(absf(perfect[0] - promise) < 4.0 * perfect[1], "%s: played %.1f ± %.1f, promised %.1f" % [name, perfect[0], perfect[1], promise])
		for stop in [300, 500, 800]:
			var plain := play(odds, 7, 4000, func(o: Array, _d: Array) -> Dictionary:
				var c: Dictionary = o[0]
				for x in o:
					if x["points"] > c["points"]:
						c = x
				c = c.duplicate()
				c["stop"] = c["total"] >= stop
				return c)
			expect(plain[0] < promise + 2.0 * plain[1], "%s: always the most points, stop at %d gives %.1f against %.1f" % [name, stop, plain[0], promise])
		print("%s: a turn is worth %.1f; played %.1f ± %.1f" % [name, promise, perfect[0], perfect[1]])
	var table := R.preset("table")
	var odds := Odds.new(table)
	# One die, 300 points: lose with 4 of 6, else go on with six dice and 50 or 100 more.
	var by_hand := (odds.after(6, 350) + odds.after(6, 400)) / 6.0
	expect(is_equal_approx(odds.worth(1, 300), by_hand), "one die by hand")
	for n in range(1, 7):
		for p in range(0, 6000, 50):
			expect(odds.worth(n, p + 50) >= odds.worth(n, p) - 1e-9, "more points are never worth less: %d dice, %d" % [n, p])
	# The end of a match: only reaching the number counts.
	var chase := Odds.new(table, 1000, R.MAX_SCORE, Odds.REACH)
	expect(chase.bank(950) == 0.0 and chase.bank(1000) == 1.0, "short of the number is nothing")
	expect(chase.worth(6, 0) > 0.05 and chase.worth(6, 0) < 0.5, "a thousand from nothing: %.3f" % chase.worth(6, 0))
	var hits := play(chase, 5, 8000, func(o: Array, _d: Array) -> Dictionary:
		var c: Dictionary = o[0].duplicate()
		c["stop"] = c["bank"] >= c["roll"]
		return c)
	expect(absf(hits[0] - chase.worth(6, 0)) < 4.0 * hits[1], "chasing 1,000: played %.3f, promised %.3f" % [hits[0], chase.worth(6, 0)])
	var near := Odds.new(table, 0, 200)
	expect(near.worth(6, 0) <= 200.0 and near.choices([1, 1, 2, 3, 4, 6], 0)[0]["bank"] == 200.0, "nothing beyond the goal counts")
	var opening := Odds.new(R.preset("bonus"), 500)
	expect(opening.bank(450) == 0.0 and opening.choices([1, 2, 3, 3, 4, 6], 0)[0]["roll"] > 0.0, "before the opening score one has to roll on")
	var t1 := Time.get_ticks_msec()
	Odds._roll_cache.clear()
	Odds.new(R.preset("bonus"))
	var t2 := Time.get_ticks_msec()
	Odds.new(R.preset("bonus"), 500, 800)
	var t3 := Time.get_ticks_msec()
	print("new rules %d ms, same rules again %d ms; whole test %d ms; failures=%d" % [t2 - t1, t3 - t2, t3 - t0, failures])
	quit(1 if failures else 0)
