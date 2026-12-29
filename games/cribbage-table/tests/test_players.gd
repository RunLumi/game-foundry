extends SceneTree
## The computer (thinking.gd) against the frozen 1.0.2 player (players_1_0_2.gd): 600 seeded deals, both
## seats, whole hands with throws, pegging and counts. The new player must lead by more than 0.4 points a
## deal and by more than four standard errors. Also checks the helper maths: average_hand against a plain
## average over every starter, throws(), and choose() on 2,000 random positions.
const R = preload("res://scripts/rules.gd")
const T = preload("res://scripts/thinking.gd")
const O = preload("res://tests/players_1_0_2.gd")

var failures := 0
var checks := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog, test_players did not finish in 170 s")
		quit(1))
	call_deferred("run")


func run() -> void:
	_duel()
	_average_hand()
	_throws()
	_choose()
	print("test_players checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _duel() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1221
	var sum := 0.0
	var sq := 0.0
	var peg := 0.0
	var show := 0.0
	var deals := 600
	for n in deals:
		var d := R.deck()
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = d[i]
			d[i] = d[j]
			d[j] = t
		var diff := 0.0
		for seat in 2:
			var s := _deal(d, seat)
			if s.is_empty():
				expect(false, "deal %d did not finish" % n)
				return
			diff += s[0]
			peg += s[1]
			show += s[2]
		diff /= 2.0
		sum += diff
		sq += diff * diff
	var mean := sum / deals
	var variance := maxf(0.0, sq / deals - mean * mean)
	var se := sqrt(variance / deals)
	print("players edge %.3f se %.3f deals %d (pegging %.3f, counts %.3f per seat-deal)" % [mean, se, deals, peg / deals / 2.0, show / deals / 2.0])
	expect(mean > 0.4, "edge %.3f is not above 0.4" % mean)
	expect(mean > 4.0 * se, "edge %.3f is not above 4 standard errors (%.3f)" % [mean, 4.0 * se])


## One deal with the new player in `me`'s seat (0 is the dealer). Returns [edge, pegging edge, counts edge]
## for that seat, or [] when the pegging does not end.
func _deal(d: Array, me: int) -> Array:
	var six := [d.slice(0, 6), d.slice(6, 12)]
	var h := [six[0].duplicate(), six[1].duplicate()]
	var crib: Array = []
	for p in 2:
		var throw: Array = T.discards(six[p], p == 0) if p == me else O.cpu_discards(six[p])
		for c in throw:
			h[p].erase(c)
			crib.append(c)
	var starter: int = d[12]
	var kept: Array = [h[0].duplicate(), h[1].duplicate()]
	var peg := [0, 0]
	var seq: Array = []
	var total := 0
	var last := -1
	var passed := [false, false]
	var turn := 1
	var played: Array = []
	var guard := 0
	while not (h[0].is_empty() and h[1].is_empty()):
		guard += 1
		if guard > 400:
			return []
		var c := -1
		if not passed[turn]:
			if turn == me:
				var seen: Array = six[turn] + [starter] + played.filter(func(x: int) -> bool: return not x in six[turn])
				c = T.choose(h[turn], seq, total, seen, h[1 - turn].size())["card"]
			else:
				c = O.cpu_play(h[turn], seq, total)
		if c < 0:
			passed[turn] = true
			if passed[1 - turn]:
				if last >= 0:
					peg[last] += 1
				turn = 1 - last if last >= 0 else turn
				seq = []
				total = 0
				last = -1
				passed = [false, false]
				if h[turn].is_empty():
					turn = 1 - turn
			else:
				turn = 1 - turn
			continue
		peg[turn] += R.peg_points(seq, c, total)
		h[turn].erase(c)
		played.append(c)
		seq.append(c)
		total += R.value(c)
		last = turn
		turn = 1 - turn
		if total == 31:
			turn = 1 - last
			seq = []
			total = 0
			last = -1
			passed = [false, false]
			if h[turn].is_empty():
				turn = 1 - turn
		elif h[0].is_empty() and h[1].is_empty():
			peg[last] += 1
	var show := [int(R.hand_points(kept[0], starter)["total"]) + int(R.hand_points(crib, starter, true)["total"]),
		int(R.hand_points(kept[1], starter)["total"])]
	var o := 1 - me
	return [float(peg[me] + show[me] - peg[o] - show[o]), float(peg[me] - peg[o]), float(show[me] - show[o])]


func _plain_average(keep: Array, six: Array) -> float:
	var sum := 0.0
	var starters := 0
	for s in R.deck():
		if s in six:
			continue
		starters += 1
		sum += float(R.hand_points(keep, s)["total"])
	return sum / starters


func _average_hand() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 60
	var same_suit := 0
	var with_jack := 0
	var worst := 0.0
	for i in 60:
		var six: Array = []
		if i % 3 == 0:  # six cards of one suit: the four kept are same-suited
			var pool: Array = R.deck().filter(func(c: int) -> bool: return c / 13 == i % 4)
			for k in 6:
				var j := rng.randi_range(0, pool.size() - 1)
				six.append(pool[j])
				pool.remove_at(j)
		else:
			var d := R.deck()
			for k in 6:
				var j := rng.randi_range(0, d.size() - 1)
				six.append(d[j])
				d.remove_at(j)
			if i % 3 == 1:  # a jack among the kept cards
				var jack := six.find_custom(func(c: int) -> bool: return c % 13 == 10)
				if jack < 0:
					six[0] = 10 + 13 * rng.randi_range(0, 3)
					while six.count(six[0]) > 1:
						six[0] = 10 + 13 * rng.randi_range(0, 3)
		var keep: Array = six.slice(0, 4)
		if keep.all(func(c: int) -> bool: return c / 13 == keep[0] / 13):
			same_suit += 1
		if keep.any(func(c: int) -> bool: return c % 13 == 10):
			with_jack += 1
		var got := T.average_hand(keep, six)
		var want := _plain_average(keep, six)
		worst = maxf(worst, absf(got - want))
		expect(absf(got - want) < 0.0001, "average_hand %.5f, plain average %.5f for %s / %s" % [got, want, keep, six])
	expect(same_suit >= 5 and with_jack >= 5, "average_hand sample covers same-suit (%d) and jack (%d) hands" % [same_suit, with_jack])
	print("average_hand: 60 hands, same-suit %d, with jacks %d, worst difference %.6f" % [same_suit, with_jack, worst])


func _throws() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 15
	for trial in 100:
		var d := R.deck()
		var six: Array = []
		for k in 6:
			var j := rng.randi_range(0, d.size() - 1)
			six.append(d[j])
			d.remove_at(j)
		var own := trial % 2 == 0
		var list: Array = T.throws(six, own)
		expect(list.size() == 15, "throws returns 15 options, got %d" % list.size())
		var seen := {}
		var sorted := true
		for k in list.size():
			var pair: Array = list[k]["throw"]
			var key := str(mini(pair[0], pair[1]), ":", maxi(pair[0], pair[1]))
			seen[key] = true
			expect(pair[0] in six and pair[1] in six and pair[0] != pair[1], "throws: a pair from the six")
			if k > 0 and float(list[k]["net"]) > float(list[k - 1]["net"]) + 0.0000001:
				sorted = false
		expect(seen.size() == 15, "throws: the 15 pairs are all different")
		expect(sorted, "throws: sorted by net, best first")
		expect(T.discards(six, own) == list[0]["throw"], "discards: the best throw")


func _choose() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2000
	var made := 0
	while made < 2000:
		var d := R.deck()
		var hand: Array = []
		var n_hand := rng.randi_range(1, 4)
		for k in n_hand:
			var j := rng.randi_range(0, d.size() - 1)
			hand.append(d[j])
			d.remove_at(j)
		var seq: Array = []
		for k in rng.randi_range(0, 3):
			var j := rng.randi_range(0, d.size() - 1)
			seq.append(d[j])
			d.remove_at(j)
		var total := 0
		for c in seq:
			total += R.value(c)
		if total > 31:
			continue
		var seen: Array = hand + seq
		for k in rng.randi_range(0, 4):
			seen.append(d[rng.randi_range(0, d.size() - 1)])
		var others := rng.randi_range(0, 3)
		made += 1
		var hand0 := hand.duplicate()
		var seq0 := seq.duplicate()
		var seen0 := seen.duplicate()
		var r: Dictionary = T.choose(hand, seq, total, seen, others)
		expect(hand == hand0 and seq == seq0 and seen == seen0, "choose does not change its arguments")
		expect(r == T.choose(hand, seq, total, seen, others), "choose gives the same answer twice")
		var legal: Array = R.legal(hand, total)
		var card: int = r["card"]
		if legal.is_empty():
			expect(card == -1, "choose: -1 when no card fits")
			continue
		expect(card in legal, "choose returns a legal card")
		expect(r["pts"] == R.peg_points(seq, card, total), "choose reports the points of its card")
		var t := total + R.value(card)
		match r["code"]:
			"only":
				expect(legal.size() == 1, "reason 'only' with %d legal cards" % legal.size())
			"points":
				expect(R.peg_points(seq, card, total) > 0, "reason 'points' for a card that scores nothing")
			"low_lead":
				expect(seq.is_empty() and R.value(card) < 5, "reason 'low_lead' for a card that is not a low lead")
			"off":
				expect(t != 5 and t != 21, "reason 'off' when the count is %d" % t)
			"least":
				pass
			_:
				expect(false, "unknown reason code %s" % r["code"])
