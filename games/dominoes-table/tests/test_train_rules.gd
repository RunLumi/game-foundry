extends SceneTree
## Mexican Train, the pure rules and the computers: tile numbering, the deal, 1,200 whole rounds
## in which every tile stays in exactly one place, every round ends, legal plays agree with a
## second, separately written reading of the rules, saves survive a round trip, computers never
## use a hidden tile, seats are fair and Sharp beats Relaxed.
const T = preload("res://scripts/train_rules.gd")
const AI = preload("res://scripts/train_ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_tiles()
	_crafted()
	_damaged()
	_plan()
	for n in [2, 3, 4]:
		_rounds(n, 60)
	_blind()
	_levels()
	print("test_train_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _tiles() -> void:
	var seen := {}
	for t in T.TILES:
		seen[[T.low(t), T.high(t)]] = true
		expect(T.low(t) <= T.high(t) and T.high(t) <= 9 and T.tile_id(T.high(t), T.low(t)) == t, "tile %d has one name" % t)
	expect(seen.size() == 55, "55 different tiles")
	for n in [2, 3, 4]:
		var st := T.deal(5, 2, n)
		expect(st["hub"] == 8 and T.valid(st) and st == T.deal(5, 2, n), "%d players: round 2 is on the double eight and deals the same again" % n)
		expect((st["hands"][0] as Array).size() == T.DEALS[n] and int(st["turn"]) == 1 % n, "%d players: hand size and leader" % n)


## The rules read a second time, from the README, without the engine's helpers.
func _by_hand(st: Dictionary, who: int) -> Array:
	var out: Array = []
	for t in st["hands"][who]:
		for i in st["trains"].size():
			var run: Array = st["trains"][i]
			var number: int = st["hub"] if run.is_empty() else run[-1]["b"]
			var allowed: bool = i == who or i == st["players"] or (i < st["players"] and st["open"][i])
			if st["must"] >= 0:
				allowed = i == st["must"]
			if allowed and number in [T.low(t), T.high(t)]:
				out.append([t, i])
	out.sort()
	return out


func _check_state(st: Dictionary, where: String) -> void:
	var n: int = 1
	for h in st["hands"]:
		n += h.size()
	for r in st["trains"]:
		n += r.size()
	n += st["boneyard"].size()
	expect(n == 55 and T.valid(st), "%s: 55 tiles, each in one place" % where)


func _step(st: Dictionary, level: String, rng: RandomNumberGenerator) -> Dictionary:
	var who: int = st["turn"]
	if T.can_draw(st, who):
		return T.draw(st, who)
	if T.can_pass(st, who):
		return T.pass_turn(st, who)
	var p: Dictionary
	if level == "random":
		var plays := T.legal_plays(st, who)
		p = plays[rng.randi_range(0, plays.size() - 1)]
	else:
		p = AI.choose(st, who, level)
	return T.play(st, who, p["tile"], p["train"])


func _rounds(n: int, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + n
	var blocked := 0
	var dead := 0
	for g in count:
		var st := T.deal(g + 1, g % 10 + 1, n)
		var steps := 0
		while st["phase"] == "play" and steps < 600:
			steps += 1
			var who: int = st["turn"]
			var mine := T.legal_plays(st, who).map(func(p: Dictionary) -> Array: return [p["tile"], p["train"]])
			mine.sort()
			expect(mine == _by_hand(st, who), "legal plays agree with the second reading")
			var before := T.key(st)
			var next := _step(st, "random" if g % 3 else "sharp", rng)
			expect(T.key(st) == before, "a move never changes the old state")
			expect(T.key(next) != before, "every step changes the table")
			if g % 6 == 0:
				_check_state(next, "round %d of %d players" % [g, n])
				var saved: Variant = JSON.parse_string(JSON.stringify(next))
				expect(T.valid(saved) and T.key(T.normalised(saved)) == T.key(next), "a save survives the round trip")
			if next["phase"] == "play" and next["trains"].any(func(r: Array) -> bool: return not r.is_empty() and T.is_double(r[-1]["t"]) and not T.number_left(next, r[-1]["b"])):
				dead += 1
			st = next
		expect(st["phase"] == "over", "round %d with %d players ends (%d steps)" % [g, n, steps])
		if st["phase"] == "over":
			blocked += 1 if st["result"]["kind"] == "block" else 0
			if st["result"]["kind"] == "block":
				for who in n:
					var again := T.copy(st)
					again["phase"] = "play"
					again["turn"] = who
					expect(st["boneyard"].is_empty() and _by_hand(again, who).is_empty(), "a blocked round: nobody can play any more")
			for i in n:
				expect(st["result"]["pips"][i] == T.hand_pips(st["hands"][i]), "pips left are counted")
	print("  %d players: %d rounds, %d blocked, %d positions with a dead double" % [n, count, blocked, dead])


func _table(hands: Array, trains: Array, open: Array, hub: int = 9) -> Dictionary:
	var used := {T.tile_id(hub, hub): true}
	var st := {"players": hands.size(), "seed": 1, "round": 10 - hub, "hub": hub, "hands": [], "boneyard": [], "trains": [],
		"open": open, "turn": 0, "must": -1, "drew": false, "passes": 0, "phase": "play", "result": {}}
	for h in hands:
		st["hands"].append(h.map(func(p: Array) -> int: return T.tile_id(p[0], p[1])))
	for r in trains:
		st["trains"].append(r.map(func(p: Array) -> Dictionary: return {"t": T.tile_id(p[0], p[1]), "a": p[0], "b": p[1]}))
	for h in st["hands"]:
		for t in h:
			used[t] = true
	for r in st["trains"]:
		for k in r:
			used[k["t"]] = true
	st["boneyard"] = range(55).filter(func(t: int) -> bool: return not used.has(t))
	return st


func _crafted() -> void:
	var id := func(a: int, b: int) -> int: return T.tile_id(a, b)
	var st := _table([[[4, 4], [4, 1], [2, 2]], [[4, 7], [3, 3]]], [[[9, 4]], [[9, 6]], []], [false, false])
	expect(T.valid(st), "the crafted table is valid")
	expect(T.trains_for(st, 0, id.call(4, 4)) == [0], "a closed train of another player is not offered")
	var a := T.play(st, 0, id.call(4, 4), 0)
	expect(a["must"] == 0 and a["turn"] == 0, "after a double you go on, to cover it")
	expect(T.legal_plays(a, 0) == [{"tile": id.call(4, 1), "train": 0}], "only the cover may be played")
	var b := T.play(a, 0, id.call(4, 1), 0)
	expect(b["must"] == -1 and b["turn"] == 1, "covered: the next player's turn")
	# Nobody at hand can cover: draw one, pass, the train opens and the duty moves on.
	st = _table([[[4, 4], [2, 2]], [[4, 7], [3, 3]]], [[[9, 4]], [[9, 6]], []], [false, false])
	st["boneyard"].erase(id.call(1, 1))
	st["boneyard"].append(id.call(1, 1))
	a = T.play(st, 0, id.call(4, 4), 0)
	expect(T.can_draw(a, 0) and not T.can_pass(a, 0), "no cover: draw first")
	b = T.draw(a, 0)
	expect(T.can_pass(b, 0) and not T.can_draw(b, 0), "one tile only, then pass")
	b = T.pass_turn(b, 0)
	expect(b["open"][0] and b["turn"] == 1 and b["must"] == 0, "your train opens and the next player must cover")
	expect(T.legal_plays(b, 1) == [{"tile": id.call(4, 7), "train": 0}], "the next player may only cover")
	b = T.play(b, 1, id.call(4, 7), 0)
	expect(b["open"][0] and b["must"] == -1, "another player's tile does not close your train")
	# Playing on your own open train closes it.
	st = _table([[[4, 1], [2, 2]], [[5, 7], [3, 3]]], [[[9, 4]], [[9, 6]], []], [true, false])
	expect(not T.play(st, 0, id.call(4, 1), 0)["open"][0], "your own tile closes your train")
	# A double as the last tile ends the round.
	st = _table([[[4, 4]], [[5, 7], [3, 3]]], [[[9, 4]], [[9, 6]], []], [false, false])
	a = T.play(st, 0, id.call(4, 4), 0)
	expect(a["phase"] == "over" and a["result"] == {"kind": "out", "winner": 0, "pips": [0, 18]}, "a double may be your last tile")
	# A double whose number is all on the table needs no cover.
	st = _table([[[0, 0], [1, 2]], [[5, 7]]], [[[9, 1], [1, 0], [0, 2], [2, 3], [3, 0]], [[9, 4], [4, 0], [0, 5], [5, 6], [6, 0], [0, 7], [7, 8], [8, 0]], [[9, 0]]], [false, false])
	a = T.play(st, 0, id.call(0, 0), 0)
	expect(a["must"] == -1 and a["turn"] == 1, "a double nobody can cover does not stop the game")
	# Blocked with level hands: nobody wins the round.
	expect(T._over(_table([[[1, 2]], [[0, 3]]], [[], [], []], [true, true]), "block", -1)["result"]["winner"] == -1, "a level block has no winner")
	expect(T.add_totals([5, 7], {"pips": [0, 18]}) == [5, 25] and T.leaders([5, 9, 5]) == [0, 2], "totals add up, the lowest leads, ties are shared")
	expect(T.play(st, 1, id.call(5, 7), 1) == st and T.play(st, 0, id.call(1, 2), 9) == st, "out of turn or off the table changes nothing")


func _damaged() -> void:
	var good := T.deal(3, 1, 3)
	expect(T.valid(good), "a deal is valid")
	for change in [["players", 7], ["hub", -1], ["turn", 3], ["must", 9], ["must", 1], ["drew", 1], ["open", [true]], ["trains", []], ["phase", "x"],
			["phase", "over"], ["boneyard", [1.5]], ["hands", [[1], [1], [1]]], ["round", 0], ["passes", NAN]]:
		var bad := T.copy(good)
		bad[change[0]] = change[1]
		expect(not T.valid(bad), "refused: %s = %s" % change)
	expect(not T.valid([]) and not T.valid(null) and not T.valid({}), "refused: not a table")


func _plan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var slow := 0
	for g in 120:
		var deck: Array = range(55)
		for i in range(54, 0, -1):
			var j := rng.randi_range(0, i)
			var x: int = deck[i]
			deck[i] = deck[j]
			deck[j] = x
		var hand: Array = deck.slice(0, 7 if g < 100 else 22)
		var from := rng.randi_range(0, 9)
		var t0 := Time.get_ticks_msec()
		var run := AI.longest(hand, from)
		slow = maxi(slow, Time.get_ticks_msec() - t0)
		var at := from
		var ok := true
		for t in run:
			ok = ok and T.has(t, at) and t in hand
			at = T.other(t, at)
		expect(ok, "the planned train fits together")
		if g < 100:
			expect(run.size() == _brute(hand, from), "no longer train exists (%d)" % run.size())
	expect(slow < 400, "planning a hand of 22 stays quick (%d ms)" % slow)


func _brute(left: Array, from: int) -> int:
	var best := 0
	for t in left:
		if from in [T.low(t), T.high(t)]:
			best = maxi(best, 1 + _brute(left.filter(func(o: int) -> bool: return o != t), T.high(t) if T.low(t) == from else T.low(t)))
	return best


## Swap the hidden tiles about: the choice must stay the same.
func _blind() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for g in 60:
		var st := T.deal(g + 500, g % 10 + 1, 3)
		for i in rng.randi_range(0, 14):
			if st["phase"] == "play":
				st = _step(st, "sharp", rng)
		if st["phase"] != "play" or T.legal_plays(st, st["turn"]).is_empty():
			continue
		var who: int = st["turn"]
		var twin := T.copy(st)
		var hidden: Array = twin["boneyard"].duplicate()
		for i in 3:
			if i != who:
				hidden.append_array(twin["hands"][i])
		hidden.reverse()
		for i in 3:
			if i != who:
				var k: int = twin["hands"][i].size()
				twin["hands"][i] = hidden.slice(0, k)
				hidden = hidden.slice(k)
		twin["boneyard"] = hidden
		for level in ["relaxed", "sharp"]:
			expect(AI.choose(st, who, level) == AI.choose(twin, who, level), "%s never uses a hidden tile" % level)


func _play_out(seed_no: int, round_no: int, levels: Array) -> Dictionary:
	var st := T.deal(seed_no, round_no, levels.size())
	var guard := 0
	while st["phase"] == "play" and guard < 600:
		guard += 1
		st = _step(st, levels[st["turn"]], null)
	return st["result"]


func _levels() -> void:
	# Seats: three equal computers, 600 deals.
	var wins := [0, 0, 0]
	var decided := 0
	for g in 600:
		var w: int = _play_out(g + 1, g % 10 + 1, ["relaxed", "relaxed", "relaxed"])["winner"]
		if w >= 0:
			wins[w] += 1
			decided += 1
	print("  equal players, rounds won by seat: %s of %d" % [wins, decided])
	for w in wins:
		expect(absf(float(w) / decided - 1.0 / 3.0) < 0.07, "each seat wins about a third (%s)" % str(wins))
	# Sharp against two relaxed, each seat in turn.
	var sharp := 0.0
	var easy := 0.0
	for g in 150:
		var levels := ["relaxed", "relaxed", "relaxed"]
		levels[g % 3] = "sharp"
		var left: Array = _play_out(g + 9000, g % 10 + 1, levels)["pips"]
		sharp += left[g % 3]
		easy += (left[(g + 1) % 3] + left[(g + 2) % 3]) / 2.0
	print("  pips left per round: sharp %.1f, relaxed %.1f" % [sharp / 150, easy / 150])
	expect(sharp < easy * 0.9, "Sharp is left with fewer pips than Relaxed")
