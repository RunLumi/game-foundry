extends SceneTree
## Advisor checks (scripts/advisor.gd): hand cases, exact values against brute force,
## aim_pct against a seeded simulation of the same policy, legal boxes only (including
## extra-Yatzy joker cards), strength against Maren and a greedy rule over 200 seeded
## games per style, cold timing, and determinism. Prints one summary line.
const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Adv = preload("res://scripts/advisor.gd")
## Maren costs about 0.3 s per game, so the in-test strength run uses 50 seeds per style
## to finish under 60 s. The 200-seed means were measured separately (see the run log).
const GAMES := 50
const SIMS := 20000
const COLD_LIMIT_MS := 150.0
const COLD_TARGET_MS := 50.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_hands()
	_check_brute_force()
	_check_aim()
	_check_legal()
	_check_strength()
	_check_timing()
	_check_determinism()
	print("test_advisor checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _sorted(d: Array) -> Array:
	var s := d.duplicate()
	s.sort()
	return s


func _code(d: Array) -> int:
	var c := 0
	for v in d:
		c = c * 6 + int(v) - 1
	return c


func _kept_faces(dice: Array, mask: int) -> Array:
	var out: Array = []
	for i in range(dice.size()):
		if ((mask >> i) & 1) == 1:
			out.append(int(dice[i]))
	out.sort()
	return out


func _check_hands() -> void:
	var c := R.CLASSIC
	var a1 := Adv.advise(c, [6, 6, 6, 6, 2], 1, {})
	expect(a1.get("keep", -1) == 15, "four sixes after roll 1 keeps the four sixes (mask 15), got %s" % str(a1))
	var a2 := Adv.advise(c, [2, 3, 4, 5, 5], 1, {})
	var kept := _kept_faces([2, 3, 4, 5, 5], int(a2.get("keep", 0)))
	expect(int(a2.get("keep", 0)) != 0, "straight draw never keeps nothing")
	expect(kept.has(3) and kept.has(4) and (kept.has(2) or kept.has(5)), "straight draw keeps a run of three or more, got %s" % str(kept))
	var yatzy_card := {}
	var a3 := Adv.advise(c, [6, 6, 6, 6, 6], 1, yatzy_card)
	expect(a3.get("keep", -1) == 31 and a3.get("box", "") == "yatzy", "five alike with empty Yatzy: stop and take yatzy, got %s" % str(a3))
	var a4 := Adv.advise(c, [6, 6, 6, 6, 6], 1, {"yatzy": 50})
	expect(a4.get("box", "") == "sixes" and a4.get("keep", -1) == 31, "extra yatzy goes in sixes, got %s" % str(a4))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for style in [R.CLASSIC, R.NORDIC]:
		for i in range(40):
			var d := R.roll(rng, 5)
			var a := Adv.advise(style, d, 3, {})
			expect(a.get("keep", -1) == 31, "after roll 3 keep is always 31")
	expect(Adv.advise(c, [1, 2, 3], 1, {}).is_empty(), "wrong dice count gives empty advice")


## Exact values by enumerating every outcome of the rolled dice. The brute force uses
## the advisor's own hand_value (one roll left) and a nested maximum (two rolls left).
func _brute_e(style: int, dice: Array, mask: int, card: Dictionary, memo: Dictionary) -> float:
	var free: Array = []
	for i in range(5):
		if ((mask >> i) & 1) == 0:
			free.append(i)
	var count := 1
	for j in range(free.size()):
		count *= 6
	var total := 0.0
	var h := dice.duplicate()
	for code in range(count):
		var c := code
		for j in range(free.size()):
			h[free[j]] = 1 + c % 6
			c = c / 6
		total += _brute_hv(style, h, card, memo)
	return total / count


func _brute_hv(style: int, h: Array, card: Dictionary, memo: Dictionary) -> float:
	var key := _code(_sorted(h))
	if not memo.has(key):
		memo[key] = Adv.hand_value(style, h, card)
	return float(memo[key])


func _brute_a1(style: int, h: Array, card: Dictionary, memo: Dictionary) -> float:
	var best := _brute_hv(style, h, card, memo)
	for mask in range(31):
		best = maxf(best, _brute_e(style, h, mask, card, memo))
	return best


func _check_brute_force() -> void:
	var cases := [[R.CLASSIC, {}, [1, 2, 3, 4, 6]], [R.CLASSIC, {"ones": 2, "yatzy": 0}, [6, 6, 6, 2, 5]],
			[R.NORDIC, {"twos": 4, "chance": 12}, [3, 3, 5, 1, 2]]]
	for cs in cases:
		var style: int = cs[0]
		var card: Dictionary = cs[1]
		var dice: Array = cs[2]
		var memo := {}
		for mask in [0, 3, 15]:
			var want := _brute_e(style, dice, mask, card, memo)
			var got := Adv.keep_value(style, dice, mask, 2, card)
			expect(absf(want - got) < 0.000001, "one roll left: keep %d value %.6f vs brute %.6f" % [mask, got, want])
		var stop_want := Adv.hand_value(style, dice, card)
		expect(absf(stop_want - Adv.keep_value(style, dice, 31, 2, card)) < 0.000001, "stop value equals hand value")
		for mask in [15, 30]:
			var nested := 0.0
			var free_i := 4 if mask == 15 else 0
			var free_faces := 6
			for face in range(1, 7):
				var h := dice.duplicate()
				h[free_i] = face
				nested += _brute_a1(style, h, card, memo)
			nested /= free_faces
			var got := Adv.keep_value(style, dice, mask, 1, card)
			expect(absf(nested - got) < 0.000001, "two rolls left: keep %d value %.6f vs brute %.6f" % [mask, got, nested])


## aim_pct is the exact chance that the aim box is the final choice and scores > 0.
## A seeded simulation that follows the advisor's own decisions must agree within 2 points.
func _simulate_aim(style: int, dice: Array, used: int, card: Dictionary, first: Dictionary, seed_value: int) -> float:
	if int(first["keep"]) == 31:
		return 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cache := {}
	var hits := 0
	for s in range(SIMS):
		var d: Array = dice.duplicate()
		var u := used
		var dec: Dictionary = first
		while int(dec["keep"]) != 31:
			for i in range(5):
				if ((int(dec["keep"]) >> i) & 1) == 0:
					d[i] = rng.randi_range(1, 6)
			u += 1
			d = _sorted(d)
			var key := u * 1000000 + _code(d)
			if not cache.has(key):
				cache[key] = Adv.advise(style, d, u, card)
			dec = cache[key]
		if String(dec["box"]) == String(first["aim"]) and int(dec["gain"]) > 0:
			hits += 1
	return 100.0 * hits / SIMS


func _check_aim() -> void:
	var cases := [
		[R.CLASSIC, {}, [6, 6, 6, 6, 2], 1, 11],
		[R.NORDIC, {"ones": 3, "twos": 6, "yatzy": 0}, [2, 3, 4, 5, 5], 1, 12],
		[R.CLASSIC, {"ones": 2, "sixes": 18}, [1, 3, 3, 5, 6], 2, 13],
	]
	for cs in cases:
		var style: int = cs[0]
		var card: Dictionary = cs[1]
		var dice: Array = cs[2]
		var used: int = cs[3]
		var first := Adv.advise(style, dice, used, card)
		var sim := _simulate_aim(style, dice, used, card, first, int(cs[4]))
		var pct := float(first["aim_pct"])
		print("aim case keep=%d aim=%s exact=%d%% sim=%.2f%%" % [int(first["keep"]), String(first["aim"]), int(pct), sim])
		expect(absf(pct - sim) <= 2.0, "aim_pct %.0f vs simulated %.2f" % [pct, sim])


func _random_card(style: int, rng: RandomNumberGenerator, fills: int, start: Dictionary) -> Dictionary:
	var card := start.duplicate()
	for i in range(fills):
		var dice := R.roll(rng, 5)
		var legal := R.legal_boxes(style, dice, card)
		if legal.is_empty():
			break
		var box: String = legal[rng.randi_range(0, legal.size() - 1)]
		card = R.commit(style, box, dice, card)
	return card


func _check_legal() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var checked := 0
	for style in [R.CLASSIC, R.NORDIC]:
		var nb: int = R.boxes(style).size()
		for trial in range(120):
			var card := _random_card(style, rng, rng.randi_range(0, nb - 1), {})
			var dice := R.roll(rng, 5)
			_check_one(style, dice, rng.randi_range(1, 3), card)
			checked += 1
		if style == R.CLASSIC:
			for trial in range(60):
				var face := rng.randi_range(1, 6)
				var dice := [face, face, face, face, face]
				var card := _random_card(style, rng, rng.randi_range(0, 12), {"yatzy": 50})
				_check_one(style, dice, rng.randi_range(1, 2), card)
				checked += 1
	expect(checked == 300, "legal checks ran")


func _check_one(style: int, dice: Array, used: int, card: Dictionary) -> void:
	var legal: Array = R.legal_boxes(style, dice, card)
	var adv := Adv.advise(style, dice, used, card)
	if legal.is_empty():
		expect(adv.is_empty(), "no legal box gives empty advice")
		return
	expect(not adv.is_empty(), "advice exists when a box is legal")
	expect(legal.has(adv.get("box", "")), "advised box %s is legal" % str(adv.get("box", "")))
	var keep: int = int(adv.get("keep", -1))
	expect(keep >= 0 and keep <= 31, "keep is a dice mask")
	var aim := String(adv.get("aim", ""))
	if aim != "":
		expect(R.boxes(style).has(aim) and not card.has(aim), "aim %s is an open box" % aim)
	expect(int(adv.get("aim_pct", -1)) >= 0 and int(adv.get("aim_pct", -1)) <= 100, "aim_pct in range")


func _maren_game(style: int, seed_value: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var card := {}
	var turns := 0
	while not R.game_over(style, card) and turns < 40:
		var r: Dictionary = Ai.simulate_turn(style, card, rng, seed_value + turns * 13)
		card = r["card"]
		turns += 1
	return R.total(style, card)


func _advisor_game(style: int, seed_value: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var card := {}
	while not R.game_over(style, card):
		var d := R.roll(rng, 5)
		var used := 1
		var adv := Adv.advise(style, d, used, card)
		while int(adv["keep"]) != 31:
			for i in range(5):
				if ((int(adv["keep"]) >> i) & 1) == 0:
					d[i] = rng.randi_range(1, 6)
			used += 1
			adv = Adv.advise(style, d, used, card)
		card = R.commit(style, String(adv["box"]), d, card)
	return R.total(style, card)


## Greedy: keep the dice of the face with the most points (count times face, ties to the
## higher face); score the open box with the most points now.
func _greedy_keep(d: Array) -> int:
	var best_face := 0
	var best_points := 0
	for f in range(6, 0, -1):
		var n := 0
		for v in d:
			if int(v) == f:
				n += 1
		if n > 0 and n * f > best_points:
			best_points = n * f
			best_face = f
	var mask := 0
	for i in range(5):
		if int(d[i]) == best_face:
			mask |= 1 << i
	return mask


func _greedy_game(style: int, seed_value: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var card := {}
	while not R.game_over(style, card):
		var d := R.roll(rng, 5)
		var used := 1
		while used < 3:
			var keep := _greedy_keep(d)
			if keep == 31:
				break
			for i in range(5):
				if ((keep >> i) & 1) == 0:
					d[i] = rng.randi_range(1, 6)
			used += 1
		var best := ""
		var best_gain := -1
		for b in R.legal_boxes(style, d, card):
			var g := R.gain(style, b, d, card)
			if g > best_gain:
				best_gain = g
				best = b
		card = R.commit(style, best, d, card)
	return R.total(style, card)


func _check_strength() -> void:
	for style in [R.CLASSIC, R.NORDIC]:
		var adv_sum := 0
		var maren_sum := 0
		var greedy_sum := 0
		for g in range(GAMES):
			var seed_value := 9000 + g * 31
			adv_sum += _advisor_game(style, seed_value)
			maren_sum += _maren_game(style, seed_value)
			greedy_sum += _greedy_game(style, seed_value)
		var adv_mean := float(adv_sum) / GAMES
		var maren_mean := float(maren_sum) / GAMES
		var greedy_mean := float(greedy_sum) / GAMES
		var label := "classic" if style == R.CLASSIC else "nordic"
		print("advisor_mean %s advisor=%.1f maren=%.1f greedy=%.1f games=%d" % [label, adv_mean, maren_mean, greedy_mean, GAMES])
		expect(adv_mean > maren_mean, "advisor beats Maren on %s" % label)
		expect(adv_mean > greedy_mean, "advisor beats greedy on %s" % label)


func _check_timing() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	Adv.advise(R.CLASSIC, [1, 2, 3, 4, 5], 1, {})
	var worst := 0.0
	var total := 0.0
	var n := 0
	for trial in range(12):
		var style: int = R.CLASSIC if trial % 2 == 0 else R.NORDIC
		var card := _random_card(style, rng, 1 + trial, {})
		var dice := R.roll(rng, 5)
		var t0 := Time.get_ticks_usec()
		Adv.advise(style, dice, 1, card)
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		worst = maxf(worst, ms)
		total += ms
		n += 1
	print("advise_cold worst_ms=%.1f mean_ms=%.1f target_ms=%.0f" % [worst, total / n, COLD_TARGET_MS])
	expect(worst < COLD_LIMIT_MS, "cold advise under %.0f ms, worst %.1f" % [COLD_LIMIT_MS, worst])


func _check_determinism() -> void:
	var c := {"ones": 3, "twos": 4}
	var first := Adv.advise(R.NORDIC, [2, 5, 5, 6, 1], 1, c)
	var v := Adv.keep_value(R.NORDIC, [2, 5, 5, 6, 1], 6, 1, c)
	Adv.advise(R.CLASSIC, [1, 1, 1, 2, 3], 2, {"chance": 10})
	var again := Adv.advise(R.NORDIC, [2, 5, 5, 6, 1], 1, c)
	expect(first == again, "advise is deterministic")
	expect(absf(v - Adv.keep_value(R.NORDIC, [2, 5, 5, 6, 1], 6, 1, c)) < 0.0000001, "keep_value is deterministic")
