extends SceneTree
## Proves the rules (rules.gd) and the count lines (count_lines.gd): the deck, card values, pegging,
## hand scoring checked against an independent brute-force scorer on 3,000 seeded hands, every count
## line naming the cards that justify it, and a few plain checks of the computer's choices (thinking.gd).
const R = preload("res://scripts/rules.gd")
const CL = preload("res://scripts/count_lines.gd")
const T = preload("res://scripts/thinking.gd")

var failures := 0
var checks := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog, test_rules did not finish in 120 s")
		quit(1))
	call_deferred("run")


func run() -> void:
	_basics()
	_pegging()
	_hands()
	_brute_force_hands()
	_count_lines()
	_thinking()
	print("test_rules checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _basics() -> void:
	expect(R.deck().size() == 52, "deck has 52 cards")
	expect(R.value(12) == 10 and R.rank(13) == 1, "ranks and values: king is 10, card 13 is an ace")
	expect(R.value(0) == 1 and R.value(10) == 10, "ace is 1, jack is 10")
	expect(R.legal([0, 12], 30) == [0], "legal: a king does not fit on 30")


func _pegging() -> void:
	expect(R.peg_points([], 4, 10) == 2, "fifteen scores 2")
	expect(R.peg_points([4], 17, 5) == 2, "pair scores 2")
	expect(R.peg_points([1, 3], 2, 6) == 3, "run of three set out of order scores 3")
	expect(R.peg_points([], 12, 25) == -1, "a card that makes 35 is illegal")
	expect(R.peg_points([0, 13], 26, 2) == 6, "three of a kind scores 6")
	expect(R.peg_points([0, 13, 26], 39, 3) == 12, "four of a kind scores 12")


func _hands() -> void:
	expect(R.hand_points([4, 17, 30, 49], 43)["total"] == 29, "29 hand: three fives, the jack of spades and the five of spades cut")
	expect(R.hand_points([0, 1, 2, 3], 17)["flush"] == 4, "hand flush scores 4 without the starter")
	expect(R.hand_points([0, 1, 2, 3], 17, true)["flush"] == 0, "crib flush needs the starter")
	expect(R.hand_points([0, 1, 2, 3], 4)["flush"] == 5, "five-card flush scores 5 in a hand")


## An independent scorer: every subset of the five cards, written without rules.gd.
func brute(hand: Array, starter: int, crib: bool) -> Dictionary:
	var all: Array = hand + [starter]
	var fifteen := 0
	var pairs := 0
	var by_len := {}
	for mask in range(1, 32):
		var idx: Array = []
		for i in 5:
			if mask & (1 << i):
				idx.append(i)
		var sum := 0
		var ranks: Array = []
		for i in idx:
			sum += mini(10, all[i] % 13 + 1)
			ranks.append(all[i] % 13 + 1)
		if sum == 15:
			fifteen += 2
		if idx.size() == 2 and ranks[0] == ranks[1]:
			pairs += 2
		if idx.size() >= 3:
			ranks.sort()
			var run := true
			for j in range(1, ranks.size()):
				run = run and ranks[j] == ranks[j - 1] + 1
			if run:
				by_len[idx.size()] = by_len.get(idx.size(), 0) + 1
	var runs := 0
	if not by_len.is_empty():
		var top: int = by_len.keys().max()
		runs = top * by_len[top]
	var same4 := true
	for c in hand:
		same4 = same4 and c / 13 == hand[0] / 13
	var same5: bool = same4 and starter / 13 == hand[0] / 13
	var flush := 5 if same5 else (4 if same4 and not crib else 0)
	var nobs := 0
	for c in hand:
		if c % 13 == 10 and c / 13 == starter / 13:
			nobs = 1
	return {"fifteen": fifteen, "pairs": pairs, "runs": runs, "flush": flush, "nobs": nobs,
		"total": fifteen + pairs + runs + flush + nobs}


func _brute_force_hands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var bad := 0
	for trial in 3000:
		var d := R.deck()
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = d[i]
			d[i] = d[j]
			d[j] = t
		var hand: Array = d.slice(0, 4)
		var crib: bool = trial % 2 == 0
		var want := brute(hand, d[4], crib)
		var got: Dictionary = R.hand_points(hand, d[4], crib)
		if int(got["total"]) != want["total"] or int(got["fifteen"]) != want["fifteen"] \
				or int(got["pairs"]) != want["pairs"] or int(got["runs"]) != want["runs"] \
				or int(got["flush"]) != want["flush"] or int(got["nobs"]) != want["nobs"]:
			bad += 1
			if bad <= 3:
				push_error("hand %s starter %d crib %s: rules %s, brute force %s" % [hand, d[4], crib, got, want])
	expect(bad == 0, "rules.hand_points differs from the brute-force scorer on %d of 3000 hands" % bad)


## Each count line: the points add up, at most five lines, and the cards named justify the line.
func _count_lines() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var bad := 0
	var worst := ""
	for trial in 3000:
		var d := R.deck()
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = d[i]
			d[i] = d[j]
			d[j] = t
		var hand: Array = d.slice(0, 4)
		var starter: int = d[4]
		var crib: bool = trial % 3 == 0
		var lines: Array = CL.lines(hand, starter, crib)
		var sum := 0
		for ln in lines:
			sum += int(ln["pts"])
		var b := brute(hand, starter, crib)
		var problem := ""
		if sum != b["total"]:
			problem = "points %d, brute %d" % [sum, b["total"]]
		elif lines.size() > 5:
			problem = "%d lines" % lines.size()
		else:
			problem = _justify(lines, hand, starter, b)
		if problem != "":
			bad += 1
			if worst == "":
				worst = "%s / %s crib %s: %s" % [hand, starter, crib, problem]
	expect(bad == 0, "count lines fail on %d hands, first: %s" % [bad, worst])


## "" when the lines match the brute-force parts in order and each names cards that justify it.
func _justify(lines: Array, hand: Array, starter: int, b: Dictionary) -> String:
	var all: Array = hand + [starter]
	var kinds: Array = []
	for k in ["fifteen", "pairs", "runs", "flush", "nobs"]:
		if b[k] > 0:
			kinds.append(k)
	if kinds.is_empty():
		kinds = ["none"]
	if lines.size() != kinds.size():
		return "%d lines for kinds %s" % [lines.size(), kinds]
	for i in kinds.size():
		var ln: Dictionary = lines[i]
		var cards: Array = ln["cards"]
		var pts := int(ln["pts"])
		var kind: String = kinds[i]
		if kind == "none":
			if pts != 0 or not cards.is_empty():
				return "empty line has points or cards"
			continue
		if pts != b[kind]:
			return "%s line has %d points, brute %d" % [kind, pts, b[kind]]
		if cards.is_empty() or not cards.all(func(c: int) -> bool: return c in all):
			return "%s line names cards not in the hand" % kind
		if kind == "fifteen":
			var fifteens := _fifteen_union(all)
			if not _same_set(cards, fifteens):
				return "fifteen line cards %s, expected %s" % [cards, fifteens]
		elif kind == "pairs":
			var paired: Array = all.filter(func(c: int) -> bool:
				return all.any(func(x: int) -> bool: return x != c and x % 13 == c % 13))
			if not _same_set(cards, paired):
				return "pair line cards %s, expected %s" % [cards, paired]
		elif kind == "runs":
			var msg := _run_check(cards, pts)
			if msg != "":
				return msg
		elif kind == "flush":
			var need := 5 if pts == 5 else 4
			var same: bool = cards.size() == need and cards.all(func(c: int) -> bool: return c / 13 == cards[0] / 13)
			if not same or (need == 4 and not _same_set(cards, hand)):
				return "flush line cards %s" % [cards]
		elif kind == "nobs":
			var jack_ok: bool = cards.size() == 2 and starter in cards and cards.any(func(c: int) -> bool:
				return c % 13 == 10 and c / 13 == starter / 13)
			if not jack_ok:
				return "nobs line cards %s" % [cards]
	return ""


## The cards of every fifteen in all five cards: a card is in one when some group of cards containing it sums to 15.
func _fifteen_union(all: Array) -> Array:
	var out: Array = []
	for mask in range(1, 32):
		var g: Array = []
		for i in 5:
			if mask & (1 << i):
				g.append(all[i])
		var sum := 0
		for c in g:
			sum += mini(10, c % 13 + 1)
		if sum == 15:
			for c in g:
				if not c in out:
					out.append(c)
	return out


## A run line: distinct ranks consecutive, length k of at least three, and points = k times the number of runs.
func _run_check(cards: Array, pts: int) -> String:
	var ranks: Array = cards.map(func(c: int) -> int: return c % 13 + 1)
	var distinct: Array = []
	for r in ranks:
		if not r in distinct:
			distinct.append(r)
	distinct.sort()
	var k := distinct.size()
	if k < 3:
		return "run line shorter than three"
	for j in range(1, k):
		if distinct[j] != distinct[j - 1] + 1:
			return "run line ranks %s not consecutive" % [distinct]
	var times := 1
	for r in distinct:
		times *= ranks.count(r)
	if pts != k * times:
		return "run line points %d, expected %d x %d" % [pts, k, times]
	return ""


func _same_set(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for c in a:
		if not c in b:
			return false
	return true


func _thinking() -> void:
	var six: Array = [0, 13, 26, 39, 5, 18]
	var pair: Array = T.discards(six, true)
	expect(pair.size() == 2 and pair[0] != pair[1] and pair[0] in six and pair[1] in six, "discards: two different cards from the six")
	expect(pair == T.throws(six, true)[0]["throw"], "discards: the best throw")
	expect(T.choose([12], [], 25, [12], 0)["card"] == -1, "choose: no card fits, -1")
	var only: Dictionary = T.choose([4], [], 0, [4], 0)
	expect(only["card"] == 4 and only["code"] == "only", "choose: one legal card is 'only'")
	var fifteen: Dictionary = T.choose([4, 1], [9], 10, [4, 1, 9], 0)
	expect(fifteen["card"] == 4 and fifteen["code"] == "points" and fifteen["pts"] == 2, "choose: a fifteen scores and is chosen")
