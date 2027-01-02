extends SceneTree
## The computer player: it gets only its own seat's view (proved three ways), every action it returns
## is legal, it never claims wrongly, level 3 plays the end exactly (checked against a plain search
## through scripts/rules.gd), the three levels differ over C66_BUMMERLS Bummerls per pairing
## (default 2,000), and a move is fast.

const SLOW_US := 100000  # the longest a decision may take here, in microseconds
const Rules = preload("res://scripts/rules.gd")
const SeatView = preload("res://scripts/seat_view.gd")
const AI = preload("res://scripts/ai.gd")

## Share of Bummerls the stronger level must win. Measured on 2027-01-02 over 2,000 Bummerls each:
## 86.5 %, 78.5 % and 94.0 %. One standard error of such a share is at most 1.1 points; the floors
## sit more than ten points under the measured shares and far above one half.
const FLOOR := {"2v1": 0.75, "3v2": 0.65, "3v1": 0.85}
const SECRET_KEYS := ["pack", "hands", "talon", "seed", "draws", "shown"]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 25:
			print("FAIL: ", what)


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	sources()
	views()
	exact_end()
	timing()
	strength()
	print("checks=%d failures=%d seconds=%.1f" % [checks, failures, (Time.get_ticks_msec() - t0) / 1000.0])
	print("PASS" if failures == 0 else "FAIL")
	quit(0 if failures == 0 else 1)


# ---------------------------------------------------------------- it cannot reach the pack

func sources() -> void:
	# the player, its search and the hint never name the hidden parts of the state and never load
	# the files that could give them a state
	for path in ["res://scripts/ai.gd", "res://scripts/endgame.gd", "res://scripts/hint.gd"]:
		var src := FileAccess.get_file_as_string(path)
		expect(src.length() > 500, "read " + path)
		for key in SECRET_KEYS:
			expect(not src.contains("\"%s\"" % key), "%s must not name \"%s\"" % [path, key])
		for word in ["rules.gd", "deal.gd", "seat_view.gd", "tally.gd", "Rules.", "Deal.", "SeatView.", "FileAccess", "Engine.", "get_node", "load("]:
			if word == "load(":
				expect(not src.replace("preload(", "").contains(word), "%s must not load scripts at run time" % path)
			else:
				expect(not src.contains(word), "%s must not use %s" % [path, word])


func _keys_of(v: Variant, into: Dictionary) -> void:
	if typeof(v) == TYPE_DICTIONARY:
		for key in v:
			into[str(key)] = true
			_keys_of(v[key], into)
	elif typeof(v) == TYPE_ARRAY:
		for x in v:
			_keys_of(x, into)


## The same position with every card this seat cannot know dealt differently.
func _reshuffled(st: Dictionary, seat: int, rng: RandomNumberGenerator) -> Dictionary:
	var other := 1 - seat
	var alt: Dictionary = st.duplicate(true)
	var hidden: Array = []
	for card: int in st["hands"][other]:
		if not st["shown"][other].has(card):
			hidden.append(card)
	hidden.append_array(st["talon"])
	for i in range(hidden.size() - 1, 0, -1):
		var j: int = rng.randi() % (i + 1)
		var t: int = hidden[i]
		hidden[i] = hidden[j]
		hidden[j] = t
	var hand: Array = st["shown"][other].duplicate()
	while hand.size() < st["hands"][other].size():
		hand.append(hidden.pop_back())
	hand.shuffle()
	alt["hands"][other] = hand
	alt["talon"] = hidden
	alt["pack"].reverse()
	alt["seed"] = "1"
	return alt


func views() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var seen_keys := {}
	var differing := 0
	var compared := 0
	for h in 400:
		var st: Dictionary = Rules.new_hand(rng.randi(), h % 2, {"auto_claim": [h % 3 == 0, h % 5 != 0]})
		while st["phase"] != "over":
			var seat: int = st["turn"]
			var view: Dictionary = SeatView.of(st, seat)
			_keys_of(view, seen_keys)
			var alt: Dictionary = _reshuffled(st, seat, rng)
			var alt_view: Dictionary = SeatView.of(alt, seat)
			compared += 1
			if var_to_str(alt["hands"][1 - seat]) != var_to_str(st["hands"][1 - seat]) or alt["talon"] != st["talon"]:
				differing += 1
			expect(var_to_str(view) == var_to_str(alt_view), "the view changed when hidden cards were dealt differently")
			expect(view["hand"] == st["hands"][seat] and int(view["opp_count"]) == st["hands"][1 - seat].size(), "own hand and the other's count")
			var before := var_to_str(view)
			var level: int = 1 + (h + int(st["trick_no"])) % 3
			var a: Dictionary = AI.choose(view, level, h)
			expect(var_to_str(view) == before, "AI.choose changed the view it was given")
			expect(a == AI.choose(alt_view, level, h), "AI.choose is a function of the view, level and seed")
			# the other seat's view gives no action
			if st["phase"] != "over":
				expect(AI.choose(SeatView.of(st, 1 - seat), level, h).is_empty(), "no action when it is not that seat's move")
			var legal: Array = Rules.legal_actions(st)
			st = Rules.apply(st, legal[rng.randi() % legal.size()] if rng.randi() % 3 == 0 else a)["state"]
	for key in SECRET_KEYS:
		expect(not seen_keys.has(key), "a view has the key \"%s\"" % key)
	expect(differing > compared / 2, "the reshuffle really changed hidden cards (%d of %d)" % [differing, compared])
	print("views: %d positions compared with a different hidden deal, %d differed in hidden cards; keys seen: %d" % [compared, differing, seen_keys.size()])


# ---------------------------------------------------------------- exact end

## Best result for `seat` by plain search through the rules (both sides count automatically).
func _search(st: Dictionary, seat: int) -> int:
	if st["phase"] == "over":
		var res: Dictionary = st["result"]
		return int(res["game_points"]) if int(res["winner"]) == seat else -int(res["game_points"])
	var mine: bool = int(st["turn"]) == seat
	var best := -9 if mine else 9
	for a: Dictionary in Rules.legal_actions(st):
		var v := _search(Rules.apply(st, a)["state"], seat)
		best = maxi(best, v) if mine else mini(best, v)
	return best


func exact_end() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var done := {3: 0, 4: 0, 5: 0}
	var want := {3: 150, 4: 80, 5: 40}
	var h := 0
	while done[3] < want[3] or done[4] < want[4] or done[5] < want[5]:
		h += 1
		var st: Dictionary = Rules.new_hand(rng.randi(), h % 2, {"tournament_close": h % 4 == 0})
		while st["phase"] != "over":
			var seat: int = st["turn"]
			var view: Dictionary = SeatView.of(st, seat)
			var size: int = maxi(st["hands"][0].size(), st["hands"][1].size())
			if Rules.talon_count(st) == 0 and done.has(size) and done[size] < want[size]:
				done[size] += 1
				var a: Dictionary = AI.choose(view, 3, h)
				var got := _search(Rules.apply(st, a)["state"], seat)
				var best := _search(st, seat)
				expect(got == best, "talon used up, %d cards: level 3 gets %d, the best is %d (seed %s, trick %d)"
					% [size, got, best, st["seed"], st["trick_no"]])
			# level 2 plays on, now and then closing or playing at random to vary the ends
			var legal: Array = Rules.legal_actions(st)
			var pick: Dictionary = AI.choose(view, 2, h)
			if rng.randi() % 4 == 0:
				pick = legal[rng.randi() % legal.size()]
			st = Rules.apply(st, pick)["state"]
	print("exact end: %s positions checked against a full search through the rules" % str(done))


# ---------------------------------------------------------------- play

## One Bummerl. levels = [level of seat 0, level of seat 1]. Returns the winner's seat.
func _bummerl(levels: Array, first_dealer: int, rng: RandomNumberGenerator, stats: Dictionary, clock: bool) -> int:
	var m: Dictionary = Rules.new_match(first_dealer)
	var manual: bool = rng.randi() % 2 == 0
	while not m["over"]:
		var st: Dictionary = Rules.new_hand((rng.randi() << 32) ^ rng.randi(), m["dealer"], {"auto_claim": [not manual, not manual]})
		while st["phase"] != "over":
			var seat: int = st["turn"]
			var view: Dictionary = SeatView.of(st, seat)
			var lvl: int = levels[seat]
			var t := Time.get_ticks_usec() if clock else 0
			var seed_now := rng.randi()
			var a: Dictionary = AI.choose(view, lvl, seed_now)
			if clock:
				var us := Time.get_ticks_usec() - t
				# The same view, level and seed give the same work, so a slow decision is timed again and the
				# fastest run counts: a pause of a busy machine goes away, a decision that is slow stays slow.
				for again in 4:
					if us < SLOW_US:
						break
					t = Time.get_ticks_usec()
					AI.choose(view, lvl, seed_now)
					us = mini(us, Time.get_ticks_usec() - t)
				var part: String = "end" if int(view["talon_count"]) == 0 else ("closed" if view["closed"] else ("last" if int(view["talon_count"]) == 2 else "open"))
				var key := "%d %s" % [lvl, part]
				if not stats["time"].has(key):
					stats["time"][key] = [0, 0, 0]
				stats["time"][key][0] += 1
				stats["time"][key][1] += us
				stats["time"][key][2] = maxi(stats["time"][key][2], us)
			# A seat that must call 66 itself and has it on lead says so at once: anything else leaves it unsaid.
			if manual and st["phase"] == "lead" and Rules.score(st, seat) >= 66 and int(st["trick_no"]) > 0 and a.get("type") != "claim":
				stats["missed_claims"] += 1
				stats["notes"].append("level %d left 66 unsaid on lead, seed %s" % [lvl, st["seed"]])
			var before_move: Dictionary = st
			var r: Dictionary = Rules.apply(st, a)
			stats["moves"] += 1
			if not r["ok"]:
				stats["illegal"] += 1
				stats["notes"].append("level %d illegal %s (%s) seed %s" % [lvl, str(a), r["error"], st["seed"]])
				r = Rules.apply(st, Rules.legal_actions(st)[0])
			if a.get("type") == "close":
				stats["closes"][lvl] += 1
			for e: Dictionary in r["events"]:
				if e["type"] == "claim" and not e["ok"]:
					stats["wrong_claims"] += 1
					stats["notes"].append("level %d wrong claim seed %s" % [lvl, st["seed"]])
				if e["type"] == "hand_over" and st["closed"]:
					if int(e["winner"]) == int(st["closer"]):
						stats["close_wins"][levels[int(st["closer"])]] += 1
			st = r["state"]
			# A marriage that takes a counting-off seat to 66 with a trick in hand must carry the call.
			if manual and a.get("type") == "marriage" and st["phase"] != "over" and int(before_move["tricks"][seat]) > 0 and Rules.score(st, seat) >= 66:
				stats["missed_claims"] += 1
				stats["notes"].append("level %d showed a marriage to 66 without the call, seed %s" % [lvl, st["seed"]])
		var res: Dictionary = Rules.hand_result(st)
		stats["hands"] += 1
		# (66 reached only with the very last trick cannot be called by a counting-off seat: that is
		# the rule since 2027-01-02, not a miss. It is counted to be reported.)
		if manual and res["reason"] in ["last_trick", "close_failed"] and (int(res["points"][0]) >= 66 or int(res["points"][1]) >= 66):
			stats["late_66"] += 1
		m = Rules.bummerl_apply(m, res)
	return m["winner"]


func _new_stats() -> Dictionary:
	return {"moves": 0, "hands": 0, "illegal": 0, "wrong_claims": 0, "missed_claims": 0, "late_66": 0, "notes": [], "time": {},
		"closes": [0, 0, 0, 0], "close_wins": [0, 0, 0, 0]}


func _pairing(strong: int, weak: int, count: int, index: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000003 * strong + 1009 * weak + index
	var stats := _new_stats()
	stats["won"] = 0
	for i in count:
		var strong_seat := i % 2
		var levels: Array = [strong, weak] if strong_seat == 0 else [weak, strong]
		if _bummerl(levels, (i / 2) % 2, rng, stats, false) == strong_seat:
			stats["won"] += 1
	stats["played"] = count
	return stats


func strength() -> void:
	var total: int = int(OS.get_environment("C66_BUMMERLS")) if OS.get_environment("C66_BUMMERLS") != "" else 2000
	var threads: int = clampi(OS.get_processor_count(), 1, 8)
	if OS.get_environment("C66_THREADS") != "":
		threads = maxi(1, int(OS.get_environment("C66_THREADS")))
	for pair in [[2, 1], [3, 2], [3, 1]]:
		var t0 := Time.get_ticks_msec()
		var pool: Array = []
		var per := int(ceil(float(total) / threads))
		for k in threads:
			var th := Thread.new()
			th.start(_pairing.bind(pair[0], pair[1], mini(per, total - k * per), k))
			pool.append(th)
		var sum := _new_stats()
		sum["won"] = 0
		sum["played"] = 0
		for th: Thread in pool:
			var r: Dictionary = th.wait_to_finish()
			for key in ["moves", "hands", "illegal", "wrong_claims", "missed_claims", "late_66", "won", "played"]:
				sum[key] += r[key]
			for l in 4:
				sum["closes"][l] += r["closes"][l]
				sum["close_wins"][l] += r["close_wins"][l]
			sum["notes"].append_array(r["notes"])
		var name := "%dv%d" % pair
		var share := float(sum["won"]) / float(sum["played"])
		expect(int(sum["played"]) == total, "%s: played %d of %d" % [name, sum["played"], total])
		expect(share >= float(FLOOR[name]), "level %d won %.1f%% of %d Bummerls against level %d, floor %.0f%%"
			% [pair[0], share * 100.0, sum["played"], pair[1], float(FLOOR[name]) * 100.0])
		expect(int(sum["illegal"]) == 0, "%s: %d illegal actions %s" % [name, sum["illegal"], str(sum["notes"].slice(0, 3))])
		expect(int(sum["wrong_claims"]) == 0, "%s: %d wrong claims %s" % [name, sum["wrong_claims"], str(sum["notes"].slice(0, 3))])
		expect(int(sum["missed_claims"]) == 0, "%s: %d times 66 was left unsaid when it could be called %s" % [name, sum["missed_claims"], str(sum["notes"].slice(0, 3))])
		print("%s: %d hands ended with 66 reached only by the last trick (counting off: cannot be called, scores as the last trick)" % [name, sum["late_66"]])
		print("level %d against level %d: won %d of %d Bummerls = %.1f%% (floor %.0f%%); %d hands, %d moves; level %d closed %d times and won %d of them; %.1f s"
			% [pair[0], pair[1], sum["won"], sum["played"], share * 100.0, float(FLOOR[name]) * 100.0, sum["hands"], sum["moves"],
				pair[0], sum["closes"][pair[0]], sum["close_wins"][pair[0]], (Time.get_ticks_msec() - t0) / 1000.0])
		if pair[0] == 3 and int(sum["closes"][3]) >= 50:
			expect(float(sum["close_wins"][3]) >= 0.7 * float(sum["closes"][3]), "level 3 wins at least 70% of the hands it closes")


func timing() -> void:
	# one thread, every level against level 3, so the numbers are per decision on this machine
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var stats := _new_stats()
	var n: int = int(OS.get_environment("C66_TIMING")) if OS.get_environment("C66_TIMING") != "" else 40
	for i in n:
		_bummerl([1 + i % 3, 3], i % 2, rng, stats, true)
	var keys: Array = stats["time"].keys()
	keys.sort()
	var worst := 0
	for key: String in keys:
		var t: Array = stats["time"][key]
		print("ms per decision, level %s: mean %.3f, longest %.2f, %d decisions" % [key, t[1] / 1000.0 / t[0], t[2] / 1000.0, t[0]])
		worst = maxi(worst, int(t[2]))
	expect(worst < SLOW_US, "longest decision %.1f ms on this machine, limit 100 ms (a phone is several times slower; 300 ms there)" % (worst / 1000.0))
	expect(int(stats["illegal"]) == 0 and int(stats["wrong_claims"]) == 0, "timing games: illegal %d, wrong claims %d" % [stats["illegal"], stats["wrong_claims"]])
