extends SceneTree
## All Fives, the pure rules, the points and the layout: 400 whole rounds of random and of
## computer play. In every position a second, separately written count agrees with the engine,
## the points shown before a play are the points given, saves survive, the layout has no overlap
## and stays on the panel, and Sharp beats Relaxed without reading your hand.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Cross = preload("res://scripts/cross_layout.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_crafted()
	_rounds()
	_layout_extremes()
	_blind()
	_hints()
	_levels()
	print("test_fives: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func id(a: int, b: int) -> int:
	return R.tile_id(a, b)


func _state(mine: Array, theirs: Array) -> Dictionary:
	var used: Array = mine + theirs
	return {"mode": "fives", "number": 1, "hands": [mine, theirs], "boneyard": range(28).filter(func(t: int) -> bool: return not t in used),
		"chain": [], "turn": 0, "phase": "play", "passes": 0, "result": {}, "arms": {"u": [], "d": []}, "spin": -1, "pts": [0, 0]}


## The count again, from the drawn tiles only: walk every run and look at its last tile.
func _count_again(st: Dictionary) -> int:
	var chain: Array = st["chain"]
	if chain.is_empty():
		return 0
	if chain.size() == 1:
		return R.pips(chain[0]["t"])
	var sum := 0
	var tips: Array = [[chain[0]["t"], chain[0]["l"]], [chain[-1]["t"], chain[-1]["r"]]]
	for side in ["u", "d"]:
		if not st["arms"][side].is_empty():
			tips.append([st["arms"][side][-1]["t"], st["arms"][side][-1]["r"]])
	for tip in tips:
		sum += tip[1] * (2 if R.low(tip[0]) == R.high(tip[0]) else 1)
	return sum


func _crafted() -> void:
	var st := _state([id(5, 5), id(5, 0), id(5, 4), id(5, 1), id(5, 3), id(0, 0), id(2, 2)], [id(6, 6), id(5, 6), id(5, 2), id(1, 1), id(2, 4)])
	expect(R.gain(st, 0, id(5, 5), "r") == 10, "leading the double five scores 10")
	expect(R.gain(st, 0, id(5, 0), "r") == 5 and R.gain(st, 0, id(5, 4), "r") == 0, "a lead counts all its pips")
	st = R.play(st, 0, id(5, 5), "r")
	expect(st["spin"] == id(5, 5) and R.pts(st) == [10, 0], "the first double is the spinner")
	expect(not R.arms_open(st) and R.places(_turn(st, 0), id(5, 0)).size() == 1, "the two sides of the spinner are one choice")
	st = R.play(_turn(st, 0), 0, id(5, 0), "r")
	expect(R.count(st) == 10 and R.pts(st) == [20, 0], "spinner 10 and blank 0: ten points")
	expect(not R.arms_open(st), "the arms stay shut until both long sides are covered")
	st = R.play(_turn(st, 0), 0, id(5, 4), "l")
	expect(R.arms_open(st) and R.count(st) == 4, "covered on both sides: the spinner no longer counts and its arms open")
	var e := R.open_ends(st)
	expect(e == {"l": 4, "r": 0, "u": 5, "d": 5}, "four open ends")
	expect(R.places(_turn(st, 0), id(5, 1)) == ["u"], "two empty arms are one choice")
	expect(R.gain(_turn(st, 0), 0, id(5, 1), "u") == 5, "4 and 0 and 1 make 5")
	st = R.play(_turn(st, 0), 0, id(5, 1), "u")
	st = R.play(_turn(st, 0), 0, id(5, 3), "d")
	expect(R.count(st) == 8 and R.open_ends(st)["d"] == 3, "each arm counts its last number")
	st = R.play(_turn(st, 0), 0, id(0, 0), "r")
	expect(R.count(st) == 8 and st["spin"] == id(5, 5), "a later double is no spinner")
	expect(R.valid(st) and R.valid(JSON.parse_string(JSON.stringify(st))), "the table is valid")
	var out := R.play(_state([id(5, 5)], [id(6, 5), id(1, 1)]), 0, id(5, 5), "r")
	expect(out["phase"] == "over" and out["result"]["points"] == 15 and R.pts(out) == [10, 0], "going out: 13 pips left round to 15, and the last tile still scores")
	expect(R.match_winner([150, 150], "fives") == -1 and R.match_winner([155, 150], "fives") == 0 and R.match_winner([140, 120], "fives") == -1, "first to 150, a level score plays on")
	for change in [["spin", 3], ["pts", [3, 0]], ["pts", "x"], ["arms", {}], ["spin", -1]]:
		var bad := R.copy(st)
		bad[change[0]] = change[1]
		expect(not R.valid(bad), "refused: %s = %s" % change)


func _turn(st: Dictionary, who: int) -> Dictionary:
	var out := R.copy(st)
	out["turn"] = who
	return out


func _rounds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var sizes := [Vector2(343, 130), Vector2(343, 220), Vector2(398, 430), Vector2(740, 380)]
	var folded := 0
	var seen := 0
	var smallest := 99.0
	for g in 400:
		var st := R.deal(g + 1, "fives")
		var steps := 0
		while st["phase"] == "play" and steps < 200:
			steps += 1
			var who: int = st["turn"]
			var next: Dictionary
			if R.can_draw(st, who):
				next = R.draw(st, who)
			elif R.can_pass(st, who):
				next = R.pass_turn(st, who)
			else:
				var plays := R.legal_plays(st, who)
				var p: Dictionary = plays[rng.randi_range(0, plays.size() - 1)] if g % 2 else AI.choose(st, who)
				var shown := R.gain(st, who, p["tile"], p["end"])
				next = R.play(st, who, p["tile"], p["end"])
				expect(R.count(next) == _count_again(next), "the count agrees with a second reading")
				var again := _count_again(next)
				expect(shown == (again if again % 5 == 0 else 0) and R.pts(next)[who] == R.pts(st)[who] + shown, "the points shown are the points given")
				# Every end that shows the number is offered, or one that counts the same.
				for end in R.open_ends(st):
					if R.has_number(p["tile"], R.open_ends(st)[end]) and not st["chain"].is_empty():
						expect(R.places(st, p["tile"]).any(func(o: String) -> bool: return R.gain(st, who, p["tile"], o) == AI._gain_unseen(st, p["tile"], end, R.open_ends(st))), "no scoring place is hidden")
			if g % 8 == 0:
				var saved: Variant = JSON.parse_string(JSON.stringify(next))
				expect(R.valid(saved) and R.key(R.normalised(saved)) == R.key(next), "a save survives the round trip")
			st = next
			if g % 4 == 0 and not st["chain"].is_empty():
				for size in sizes:
					var lay := _lay(st, size)
					seen += 1
					smallest = minf(smallest, lay["s"])
					folded += 1 if lay["arms"].values().any(func(a: Dictionary) -> bool: return a["fold"] != null) else 0
		expect(st["phase"] == "over", "round %d ends" % g)
		if st["phase"] == "over":
			expect(int(st["result"]["points"]) % 5 == 0, "the round's points are whole fives")
	var t0 := Time.get_ticks_usec()
	for i in 20:
		Cross.plan({"l": 9, "r": 3, "u": 4, "d": 5}, true, Vector2(343, 190))
	var ms := (Time.get_ticks_usec() - t0) / 20000.0
	print("  one layout takes %.1f ms" % ms)
	expect(ms < 60.0, "a crowded layout is quick (%.1f ms)" % ms)
	print("  layouts %d, folded %d, smallest half tile %d px" % [seen, folded, int(smallest)])


func _lay(st: Dictionary, size: Vector2) -> Dictionary:
	var c := Cross.counts_of(st)
	var lay := Cross.plan(c["counts"], c["spin"], size)
	_check_layout(lay, c["counts"], size)
	return lay


func _check_layout(lay: Dictionary, counts: Dictionary, size: Vector2) -> void:
	var rects: Array = [lay["mid"]]
	var fold := false
	for end in counts:
		var arm: Dictionary = lay["arms"][end]
		fold = fold or arm["fold"] != null
		for k in arm["tiles"]:
			rects.append(k["rect"])
		rects.append(arm["slot"])
		if arm["fold"] != null:
			rects.append(arm["fold"])
		else:
			expect(arm["tiles"].size() == counts[end], "every tile of the arm is laid")
	var panel := Rect2(Vector2(-0.5, -0.5), size + Vector2.ONE)
	for i in rects.size():
		expect(panel.encloses(rects[i]), "a tile stays on the panel (%s in %s)" % [rects[i], size])
		for j in i:
			expect(not (rects[i] as Rect2).grow(-0.5).intersects((rects[j] as Rect2).grow(-0.5)), "no two tiles overlap (%s %s, %s)" % [rects[i], rects[j], counts])


func _layout_extremes() -> void:
	for counts in [{"l": 0, "r": 0}, {"l": 20, "r": 0}, {"l": 0, "r": 24}, {"l": 12, "r": 12}, {"l": 6, "r": 6, "u": 6, "d": 6},
			{"l": 1, "r": 1, "u": 20, "d": 0}, {"l": 20, "r": 1, "u": 0, "d": 2}, {"l": 5, "r": 5, "u": 7, "d": 7}, {"l": 1, "r": 1, "u": 11, "d": 11}]:
		for size in [Vector2(284, 130), Vector2(343, 130), Vector2(343, 200), Vector2(398, 430), Vector2(1000, 300)]:
			for spin in [true, false]:
				if spin or not counts.has("u"):
					_check_layout(Cross.plan(counts, spin, size), counts, size)


func _blind() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for g in 80:
		var st := R.deal(g + 100, "fives")
		for i in rng.randi_range(1, 9):
			var who: int = st["turn"]
			if st["phase"] != "play":
				break
			var p := AI.choose(st, who)
			st = R.draw(st, who) if R.can_draw(st, who) else (R.pass_turn(st, who) if p.is_empty() else R.play(st, who, p["tile"], p["end"]))
		if st["phase"] != "play" or R.legal_plays(st, st["turn"]).is_empty():
			continue
		var me: int = st["turn"]
		var twin := R.copy(st)
		var hidden: Array = twin["hands"][1 - me] + twin["boneyard"]
		hidden.reverse()
		var k: int = twin["hands"][1 - me].size()
		twin["hands"][1 - me] = hidden.slice(0, k)
		twin["boneyard"] = hidden.slice(k)
		expect(AI.choose_sharp(st, me) == AI.choose_sharp(twin, me) and AI.choose(st, me) == AI.choose(twin, me), "the computer never reads your hand")


## The hint's sentence is true of the table: the points, "no tile scores here", the most pips.
func _hints() -> void:
	for g in 250:
		var st := R.deal(g + 1, "fives")
		while st["phase"] == "play":
			var who: int = st["turn"]
			var h := AI.hint(st, who)
			var plays := R.legal_plays(st, who)
			if h["kind"] == "draw":
				expect(R.can_draw(st, who), "a hint to draw: drawing is allowed")
				st = R.draw(st, who)
				continue
			if h["kind"] == "pass":
				expect(R.can_pass(st, who), "a hint to pass: passing is allowed")
				st = R.pass_turn(st, who)
				continue
			var got := R.gain(st, who, h["tile"], h["end"])
			var why: String = h["why"]
			expect(plays.has({"tile": h["tile"], "end": h["end"]}), "the hinted play is legal")
			expect(why.contains("add up to") == (got > 0) and (got == 0 or why.contains("add up to %d." % got)), "the sum in the hint is right: %s" % why)
			if why.begins_with("No tile scores"):
				for p in plays:
					expect(R.gain(st, who, p["tile"], p["end"]) == 0, "no tile scores, as the hint says")
					expect(R.pips(p["tile"]) <= R.pips(h["tile"]), "no other tile gets rid of more pips: %s" % why)
			if why.contains("doubles are hard"):
				expect(R.is_double(h["tile"]), "the hint about doubles names a double")
			st = R.play(st, who, h["tile"], h["end"])


func _levels() -> void:
	var sums := [0, 0]
	for g in 300:
		var st := R.deal(g + 1, "fives")
		var sharp_seat := g / 2 % 2
		while st["phase"] == "play":
			var who: int = st["turn"]
			if R.can_draw(st, who):
				st = R.draw(st, who)
				continue
			var p := AI.choose_sharp(st, who) if who == sharp_seat else AI.choose(st, who)
			st = R.pass_turn(st, who) if p.is_empty() else R.play(st, who, p["tile"], p["end"])
		var total := R.add_score(R.pts(st), st["result"])
		sums[0] += total[sharp_seat]
		sums[1] += total[1 - sharp_seat]
	print("  300 rounds: sharp %d points, relaxed %d" % sums)
	expect(sums[0] > sums[1] * 1.05, "Sharp scores more than Relaxed (%s)" % str(sums))
