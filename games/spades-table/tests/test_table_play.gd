extends SceneTree
## Table play over 1,500 seeded deals. The computer players are measured in points against those of
## version 1.0.2 on the same cards, both ways round, a bag counted as the tenth of 100 it costs.
## (Not by how close bids come to the tricks taken: a missed bid costs far more than a bag, and
## players tuned that way lost 4 points a hand.) Also the reasons in six set positions. No scene.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const BEFORE = preload("res://tests/players_1_0_2.gd")
const DEALS := 1500
const SEED := 424242
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func shuffled_hands(rng: RandomNumberGenerator) -> Array:
	var d := R.deck()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = [[], [], [], []]
	for i in 52:
		hands[i % 4].append(d[i])
	return hands


## Plays one hand; `players` holds the script that plays each seat. Returns bids and tricks.
func play_hand(hands: Array, dealer: int, players: Array) -> Dictionary:
	var bids := [-1, -1, -1, -1]
	for k in 4:
		var s := (dealer + 1 + k) % 4
		bids[s] = players[s].choose_bid(hands[s], bids[R.partner(s)])
	var tricks := [0, 0, 0, 0]
	var seen: Array = []
	var voids: Array = [[], [], [], []]
	var broken := false
	var leader := (dealer + 1) % 4
	var left: Array = [hands[0].duplicate(), hands[1].duplicate(), hands[2].duplicate(), hands[3].duplicate()]
	for t in 13:
		var trick: Array = []
		for i in 4:
			var s := R.seat_of(leader, i)
			var ctx := _ctx(left[s], s, trick, leader, bids, tricks, broken, seen, voids)
			var pick: Dictionary = players[s].choose(ctx)
			var c: int = pick["card"]
			if not c in R.legal(left[s], trick, broken):
				push_error("FAIL: illegal card %s for seat %d" % [R.name_card(c), s])
				failures += 1
			if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[s]:
				voids[s].append(R.suit(trick[0]))
			if R.suit(c) == R.SPADE:
				broken = true
			left[s].erase(c)
			trick.append(c)
			seen.append(c)
		var w := R.seat_of(leader, R.winning_index(trick))
		tricks[w] += 1
		leader = w
	return {"bids": bids, "tricks": tricks}


func _ctx(hand: Array, seat: int, trick: Array, leader: int, bids: Array, tricks: Array,
		broken: bool, seen: Array, voids: Array) -> Dictionary:
	return {"hand": hand, "seat": seat, "trick": trick, "leader": leader, "bids": bids,
		"tricks": tricks, "broken": broken, "seen": seen, "voids": voids}


## Every deal twice: the new pair at seats 0 and 2, then at 1 and 3.
func _match() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var sum := {"edge": 0.0, "bags_new": 0, "bags_old": 0, "contracts": 0, "made": 0, "nils_old": 0, "broken": 0}
	for h in DEALS:
		var hands := shuffled_hands(rng)
		for side in 2:
			var players: Array = [AI, BEFORE, AI, BEFORE] if side == 0 else [BEFORE, AI, BEFORE, AI]
			var out := play_hand(hands, h % 4, players)
			var sc := R.score_hand(out["bids"], out["tricks"], [0, 0])
			var worth := func(t: int) -> float: return float(sc["delta"][t]) - 10.0 * float(sc["bags"][t])
			sum["edge"] += worth.call(side) - worth.call(1 - side)
			sum["bags_new"] += int(sc["bags"][side])
			sum["bags_old"] += int(sc["bags"][1 - side])
			if R.contract(out["bids"], side) > 0:
				sum["contracts"] += 1
				sum["made"] += int(R.counted_tricks(out["bids"], out["tricks"], side) >= R.contract(out["bids"], side))
			for s in [1 - side, 3 - side]:
				if out["bids"][s] == R.NIL:
					sum["nils_old"] += 1
					sum["broken"] += int(out["tricks"][s] > 0)
	var n := 2.0 * DEALS
	return {"edge": sum["edge"] / n, "bags_new": sum["bags_new"] / n, "bags_old": sum["bags_old"] / n,
		"made": float(sum["made"]) / sum["contracts"], "broken": float(sum["broken"]) / maxf(1.0, sum["nils_old"])}


# Trick used by the set and duck positions: seat 1 leads H9, partner H5, seat 3 H2.
# Seat 0 (you) plays last: HK beats it, H3 does not.
func _set_duck_ctx(bids: Array, tricks: Array) -> Dictionary:
	var hand := [37, 27]  # HK, H3
	var trick := [33, 29, 26]
	return _ctx(hand, 0, trick, 1, bids, tricks, true, trick.duplicate(), [[], [], [], []])


func _positions() -> void:
	# Set: our contract (4) is made and the other team (9) needs every trick left (8): take the trick.
	var set_ctx := _set_duck_ctx([2, 5, 2, 4], [2, 1, 2, 0])
	var set_pick: Dictionary = AI.choose(set_ctx)
	expect(set_pick["card"] == 37 and set_pick["code"] == "set", "set: take the trick with HK, got %s %s" % [R.name_card(set_pick["card"]), set_pick["code"]])
	# Duck: our contract is made and theirs (2) is already made: stay under the trick.
	var duck_ctx := _set_duck_ctx([2, 1, 2, 1], [2, 2, 2, 0])
	var duck_pick: Dictionary = AI.choose(duck_ctx)
	expect(duck_pick["card"] == 27 and duck_pick["code"] == "duck", "duck: play H3, got %s %s" % [R.name_card(duck_pick["card"]), duck_pick["code"]])
	# Probe: seat 1 bid Nil and has taken nothing; our contract is made, so lead low in a plain suit.
	var probe_hand := [0, 13, 26, 51]  # C2, D2, H2, SA
	var probe_pick: Dictionary = AI.choose(_ctx(probe_hand, 0, [], 0, [2, 0, 1, 3], [2, 0, 1, 0], false, [], [[], [], [], []]))
	expect(probe_pick["code"] == "probe" and R.suit(probe_pick["card"]) != R.SPADE and R.rank(probe_pick["card"]) == 0,
		"probe: a low plain card to the live Nil, got %s %s" % [R.name_card(probe_pick["card"]), probe_pick["code"]])
	# The Nil is tested before a sure winner is cashed, even while the bid is still open.
	var early: Dictionary = AI.choose(_ctx([12, 0, 14, 28, 51], 0, [], 0, [4, 0, 3, 3], [0, 0, 0, 0], false, [], [[], [], [], []]))
	expect(early["code"] == "probe" and early["card"] == 0, "early probe: the two of clubs before the ace, got %s %s" % [R.name_card(early["card"]), early["code"]])
	# Cover: partner bid Nil and is winning with H9 after seat 1 led H2; take it with HK.
	var cover_trick := [26, 33, 28]
	var cover_ctx := _ctx([37, 27], 0, cover_trick, 1, [2, 3, 0, 2], [2, 1, 0, 0], true, cover_trick.duplicate(), [[], [], [], []])
	var cover_pick: Dictionary = AI.choose(cover_ctx)
	expect(cover_pick["card"] == 37 and cover_pick["code"] == "cover", "cover: take the partner's Nil trick with HK, got %s %s" % [R.name_card(cover_pick["card"]), cover_pick["code"]])
	# Shield: partner bid Nil; we lead the spade ace, a master that no one can beat.
	var shield_hand := [51, 13, 0, 26]
	var shield_pick: Dictionary = AI.choose(_ctx(shield_hand, 0, [], 0, [3, 3, 0, 3], [0, 0, 0, 0], true, [], [[], [], [], []]))
	expect(shield_pick["card"] == 51 and shield_pick["code"] == "shield", "shield: lead SA for the partner's Nil, got %s %s" % [R.name_card(shield_pick["card"]), shield_pick["code"]])


func _initialize() -> void:
	var s := _match()
	expect(s["edge"] >= 2.0, "the computer pair scores at least 2 points a hand more than the pair of 1.0.2 (%.2f; 3.5 over 16,000 deals)" % s["edge"])
	expect(s["bags_new"] < s["bags_old"], "it takes fewer bags (%.2f, %.2f)" % [s["bags_new"], s["bags_old"]])
	expect(s["made"] >= 0.85, "it makes at least 85%% of its contracts (%.3f)" % s["made"])
	expect(s["broken"] >= 0.22, "it breaks at least 22%% of the Nils against it (%.2f; the pair of 1.0.2 about 0.16)" % s["broken"])
	_positions()
	print("table play checks=%d failures=%d edge=%.2f made=%.3f bags=%.2f/%.2f nils broken=%.2f" % [checks, failures, s["edge"], s["made"], s["bags_new"], s["bags_old"], s["broken"]])
	quit(1 if failures > 0 else 0)
