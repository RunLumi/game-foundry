extends SceneTree
## The rules (scripts/round.gd), the odds (scripts/odds.gd) and the others (scripts/seat.gd): every rule of DESIGN.md,
## the odds against counting every throw, fair dice, saved rounds, junk, whole games of the three among themselves.
## GAMES=2000 as an environment variable shows how strong the three are.

const Round = preload("res://scripts/round.gd")
const Odds = preload("res://scripts/odds.gd")
const Seat = preload("res://scripts/seat.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	claiming()
	settling()
	rolls()
	odds()
	fair_dice()
	saved()
	others()
	advice()
	games(int(OS.get_environment("GAMES")) if OS.get_environment("GAMES") != "" else 120)
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func claiming() -> void:
	var r = Round.start(1, 3, 0, true, true)
	expect(r.total() == 15 and r.left == [5, 5, 5] and not r.call_it("doubt"), "five dice each, and nothing to doubt yet")
	expect(not r.may_claim(1, 1) and r.may_claim(1, 2) and not r.may_claim(0, 3) and not r.may_claim(16, 3) and not r.may_claim(2, 7), "wild ones are not claimed; one to all dice")
	expect(r.say(3, 4) and r.turn == 1, "a claim, and the next one is on turn")
	expect(not r.may_claim(3, 4) and not r.may_claim(3, 3) and not r.may_claim(2, 6) and r.may_claim(3, 5) and r.may_claim(4, 2), "more dice, or a higher number")
	expect(r.least(5) == 3 and r.least(4) == 4 and r.least(1) == 0, "the smallest raise for each number")
	r.say(15, 6)
	expect(not r.can_raise() and r.claims == [[0, 3, 4], [1, 15, 6]], "nothing is bigger than all dice of the highest number")
	var plain = Round.start(1, 2, 1, false, false)
	expect(plain.turn == 1 and plain.may_claim(1, 1) and plain.say(2, 1) and not plain.call_it("spot"), "plain ones can be claimed; Exactly can be switched off")


func _with(seats: int, fits: Callable, wild: bool = true):
	for s in 5000:
		var r = Round.start(s, seats, 0, wild, true)
		if fits.call(r):
			return r
	return null


func settling() -> void:
	var r = _with(3, func(x) -> bool: return x.actual(5) == 4)
	r.say(4, 5)
	r.call_it("doubt")
	expect(r.result["actual"] == 4 and r.result["losers"] == [1] and r.left == [5, 4, 5], "the claim holds: whoever doubted loses a die")
	expect(r.is_open() and not r.may_claim(5, 5) and not r.call_it("doubt"), "with the mugs up nothing more is said")
	r.next_roll()
	expect(r.turn == 1 and r.rolled == [5, 4, 5] and r.claims.is_empty() and r.dice(1).size() == 4, "whoever lost a die begins")
	r = _with(3, func(x) -> bool: return x.actual(5) == 4)
	r.say(5, 5)
	r.call_it("doubt")
	expect(r.result["losers"] == [0], "too big: whoever claimed it loses a die")
	r = _with(3, func(x) -> bool: return x.actual(5) == 4)
	r.say(4, 5)
	r.call_it("spot")
	expect(r.result["losers"] == [0, 2] and r.left == [4, 5, 4], "exactly: everybody else loses a die")
	r.next_roll()
	expect(r.turn == 1, "and whoever said so begins")
	r = _with(2, func(x) -> bool: return x.actual(5) == 3)
	r.say(3, 5)
	r.call_it("spot")
	r.next_roll()
	expect(r.left == [4, 5] and r.turn == 1, "also when only one other is there to lose a die")
	r = _with(3, func(x) -> bool: return x.actual(5) == 4)
	r.say(3, 5)
	r.call_it("spot")
	expect(r.result["losers"] == [1], "not exactly: whoever said so loses one")
	r = Round.start(9, 4, 0, true, true)
	r.left = [2, 0, 1, 3]
	r.rolled = r.left.duplicate()
	expect(r.after(0) == 2, "empty seats are passed over")
	r.say(r.total(), 6)
	r.say(r.total(), 6)
	r.turn = 0
	r.claims = [[2, 6, 6]]
	r.call_it("doubt")
	r.next_roll()
	expect(r.left == [2, 0, 0, 3] and r.turn == 3, "when the loser is out the next one begins (%s, %d)" % [str(r.left), r.turn])
	expect(not r.is_over(), "two are left")
	r.left = [0, 0, 1, 3]
	expect(r.is_over() and not r.has_won(), "without dice the game is over for the player at once")
	r.left = [1, 0, 0, 0]
	expect(r.is_over() and r.has_won() and not r.next_roll(), "the last one with dice has won")
	r = _with(2, func(x) -> bool: return 1 in x.dice(0) and x.actual(3) > 0, false)
	var with_ones: int = r.dice(0).count(1) + r.dice(1).count(1)
	expect(r.actual(1) == with_ones and r.actual(3) == r.dice(0).count(3) + r.dice(1).count(3), "without wild ones every number counts for itself")
	r.wild = true
	expect(r.actual(3) == r.dice(0).count(3) + r.dice(1).count(3) + with_ones, "wild ones count for all")


func rolls() -> void:
	var a = Round.start(77, 3, 0, true, true)
	var before := str(a.dice(0) + a.dice(1) + a.dice(2))
	a.say(1, 2)
	a.say(9, 6)
	expect(str(a.dice(0) + a.dice(1) + a.dice(2)) == before, "nothing that is said changes the dice")
	a.call_it("doubt")
	a.next_roll()
	expect(str(a.dice(0)) != before.left(15) or a.roll == 1, "a new roll")


## Against all 6^n throws.
func odds() -> void:
	for wild in [true, false]:
		for n in [0, 1, 3, 5]:
			for face in [1, 4]:
				var hits: Array = []
				hits.resize(n + 1)
				hits.fill(0)
				for k in int(pow(6, n)):
					var c := 0
					var x := k
					for _i in n:
						c += 1 if Round.counts(x % 6 + 1, face, wild and face != 1) else 0
						x /= 6
					hits[c] += 1
				var s := Odds.spread(Odds.hidden(n, face, wild))
				for i in n + 1:
					expect(absf(s[i] - hits[i] / pow(6, n)) < 0.000001, "%d of %d dice, face %d, wild %s" % [i, n, face, wild])
	expect(is_equal_approx(Odds.holds(3, 4, [1, 4, 4, 2, 6], 10, true), 1.0), "what lies under your own mug is certain")
	expect(Odds.holds(14, 4, [2, 2, 2, 2, 2], 9, true) == 0.0, "more than there can be is impossible")
	expect(Odds.likely(4, [4, 4, 2, 3, 6], 10, true) == 5, "two of yours and three of ten others are likely")
	for own in 5:
		var d := [4, 4, 4, 4, 4].slice(0, own) + [2, 2, 2, 2, 2].slice(0, 5 - own)
		var l := Odds.likely(4, d, 10, false)
		expect(Odds.holds(l, 4, d, 10, false) >= 0.5 and Odds.holds(l + 1, 4, d, 10, false) < 0.5, "the likely size is the last one that holds half the time")


## Every number comes up a sixth of the time, under every mug and in every roll.
func fair_dice() -> void:
	var seen := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
	for g in 6000:
		var t := Round.throw(g * 7919, g % 9, [5, 5, 5])
		for s in 3:
			for v in t[s]:
				seen[s][v - 1] += 1
	for s in 3:
		var chi := 0.0
		for n in seen[s]:
			chi += pow(n - 5000.0, 2) / 5000.0
		expect(chi < 20.5, "seat %d rolls fair dice (chi square %.1f, limit 20.5 for one in a thousand)" % [s, chi])


func saved() -> void:
	var r = Round.start(-8123456789012345678, 4, 2, true, true)
	r.say(2, 3)
	r.say(3, 3)
	var back = Round.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	expect(back != null and str(back.to_dict()) == str(r.to_dict()) and back.turn == r.turn and str(back.dice(0)) == str(r.dice(0)), "a saved round is the same, dice too")
	r.call_it("doubt")
	back = Round.from_dict(JSON.parse_string(JSON.stringify(r.to_dict())))
	expect(back != null and back.is_open() and back.left == r.left and str(back.result) == str(r.result), "also with the mugs up")
	for bad in [{"claims": [[3, 3], [2, 2]]}, {"claims": [[21, 3]]}, {"claims": 4}, {"rolled": [5, 5]}, {"rolled": [5, 5, 5, 9]}, {"rolled": [0, 5, 5, 5]}, {"rolled": [5, 5, 0, 5]},
			{"seed": 4}, {"seed": "x"}, {"kind": "steal"}, {"kind": null}, {"seats": 7}, {"wild": 1}, {"first": 9}, {"roll": -2}, {"roll": 2.5}]:
		var d: Dictionary = r.to_dict()
		d.merge(bad, true)
		expect(Round.from_dict(d) == null, "a broken round is not loaded: %s" % str(bad))
	for junk in [null, 3, "x", [], {}]:
		expect(Round.from_dict(junk) == null, "junk is no round")


func others() -> void:
	var r = Round.start(5, 4, 1, true, true)
	var v := Seat.view(r)
	expect(v.keys() == ["seat", "dice", "counts", "claims", "wild", "spot", "roll"] and v["dice"] == r.dice(1), "a seat is told its own dice, the numbers of dice and what was said")
	expect(not FileAccess.get_file_as_string("res://scripts/seat.gd").contains("seed"), "and never the seed")
	for who in Seat.WHO:
		for s in 300:
			r = Round.start(s, 2 + s % 3, 1, s % 2 == 0, s % 5 != 0)
			for _k in s % 4:
				var c := Seat.choose("rita", Seat.view(r), 0.9)
				if c["do"] != "claim" or not r.say(c["count"], c["face"]):
					break
			var got := Seat.choose(who, Seat.view(r), float(s % 100) / 100.0)
			expect(str(got) == str(Seat.choose(who, Seat.view(r), float(s % 100) / 100.0)), "the same view, the same answer")
			match got["do"]:
				"claim":
					expect(r.may_claim(got["count"], got["face"]), "%s claims by the rules: %s after %s" % [who, str(got), str(r.claims)])
				"spot":
					expect(r.spot and not r.claims.is_empty(), "%s says Exactly only when it is allowed" % who)
				_:
					expect(not r.claims.is_empty(), "%s doubts only what was said" % who)


## The hint never advises a move that is right less often than another one, with the chances it shows.
func advice() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for s in 1500:
		var r = Round.start(s, 2 + s % 3, 1, s % 2 == 0, s % 3 != 0)
		for _k in 1 + s % 5:
			var c := Seat.choose(["rita", "maud", "olaf"][s % 3], Seat.view(r), rng.randf())
			if c["do"] != "claim" or not r.say(c["count"], c["face"]):
				break
		if r.claims.is_empty():
			continue
		var v := Seat.view(r)
		var now: Array = r.claim()
		var wrong := 1.0 - Seat.chance(v, now[0], now[1])
		var got := Seat.advise(v)
		if got["do"] == "claim":
			expect(is_equal_approx(got["p"], Seat.chance(v, got["count"], got["face"])) and got["p"] >= wrong and r.may_claim(got["count"], got["face"]), "advises %s when doubting is right %.2f" % [str(got), wrong])
		elif got["do"] == "doubt":
			expect(is_equal_approx(got["p"], 1.0 - wrong), "says the chance of the claim it doubts")
			for f in range(1, 7):
				if r.least(f) > 0:
					expect(Seat.chance(v, r.least(f), f) <= wrong + 0.000001, "advises doubt although a claim is right more often")


## Whole games: they end, somebody wins, and the three are different people.
func games(n: int) -> void:
	var told := {"maud": [0, 0], "olaf": [0, 0], "rita": [0, 0]}
	var won := {"maud": 0, "olaf": 0, "rita": 0}
	var longest := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for g in n:
		var r = Round.start(g * 31 + 5, 3, g, g % 4 != 3, true)
		var who: Array = [Seat.WHO[g % 3], Seat.WHO[(g + 1) % 3], Seat.WHO[(g + 2) % 3]]
		var steps := 0
		while r.left.count(0) < 2 and steps < 400:
			steps += 1
			var c := Seat.choose(who[r.turn], Seat.view(r), rng.randf())
			if c["do"] == "claim":
				var said: int = r.turn
				told[who[said]][0] += 1
				told[who[said]][1] += 1 if r.actual(c["face"]) < c["count"] else 0
				r.say(c["count"], c["face"])
				continue
			var sum: int = r.left.reduce(func(a: int, b: int) -> int: return a + b, 0)
			r.call_it(c["do"])
			expect(r.left.reduce(func(a: int, b: int) -> int: return a + b, 0) < sum, "every call costs a die")
			if r.left.count(0) < 2 and not r.next_roll():
				r = _go_on(r)
		longest = maxi(longest, steps)
		expect(r.left.count(0) == 2, "a game ends")
		for s in 3:
			won[who[s]] += 1 if r.left[s] > 0 else 0
	print("won %s; too big: maud %.0f%%, olaf %.0f%%, rita %.0f%%; longest %d" % [str(won), 100.0 * told["maud"][1] / told["maud"][0], 100.0 * told["olaf"][1] / told["olaf"][0], 100.0 * told["rita"][1] / told["rita"][0], longest])
	expect(1.0 * told["rita"][1] / told["rita"][0] > 1.0 * told["maud"][1] / told["maud"][0] + 0.08, "Rita's claims are too big more often than Maud's")
	expect(won.values().min() >= n / 10, "none of the three is a push-over: %s" % str(won))


## Seat 0 is out, which ends a game for a player at the phone; here the others go on.
func _go_on(r):
	var first: int = r.result["caller"] if r.result["kind"] == "spot" and r.result["actual"] == r.claim()[0] else r.result["losers"][0]
	r.turn = first if r.left[first] > 0 else r.after(first)
	r.roll += 1
	r.rolled = r.left.duplicate()
	r.claims = []
	r.result = {}
	return r
