extends SceneTree
## The rules of solo whist (scripts/hand.gd): the deal, the order and the limits of the auction, following suit,
## who wins a trick, when a hand is decided, the score, and that a saved hand comes back the same.

const Hand = preload("res://scripts/hand.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	deals()
	auction()
	contracts()
	following()
	deciding()
	scores()
	saving()
	random_hands()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Says these bids in order; true when every one was allowed.
func _says(h, bids: Array) -> bool:
	return bids.all(func(b: int) -> bool: return h.say(b))


func deals() -> void:
	var trumps_seen := 0
	for s in 2000:
		var h = Hand.deal(s * 7919 + 1, s % 4)
		var all: Array = []
		for seat in 4:
			expect(h.dealt[seat].size() == 13, "thirteen each")
			all += h.dealt[seat]
		all.sort()
		expect(all == range(52), "every card once")
		expect(h.turned in h.dealt[h.dealer], "the turned card is the dealer's")
		expect(h.turn == (h.dealer + 1) % 4, "left of the dealer begins")
		trumps_seen += h.dealt[h.eldest()].filter(func(c: int) -> bool: return Hand.suit(c) == Hand.suit(h.turned)).size()
	# 12 trumps besides the turned one lie in 51 places, 13 of them this seat's: 3.06 on average.
	expect(absf(trumps_seen / 2000.0 - 12.0 * 13.0 / 51.0) < 0.12, "nobody is dealt fewer trumps than chance says (%.3f)" % (trumps_seen / 2000.0))
	expect(Hand.deal(5, 0).dealt == Hand.deal(5, 0).dealt and Hand.deal(5, 0).dealt != Hand.deal(6, 0).dealt, "a seed is a deal")


func auction() -> void:
	var h = Hand.deal(1, 3)  # seat 0 begins
	expect(h.options(0) == [0, 1, 3, 4, 5, 7, 8] and h.options(1) == [], "no cop without a prop, no abundance in trumps without an abundance")
	expect(not h.say(Hand.COP), "and it cannot be said")
	expect(_says(h, [0, 0, 0, 0]) and h.is_thrown_in(), "four passes: thrown in")
	h = Hand.deal(1, 3)
	h.say(Hand.PROP)
	expect(h.options(1) == [0, 2, 3, 4, 5, 7, 8], "a prop can be accepted or passed over")
	expect(_says(h, [Hand.COP, 0, 0]) and h.phase == "play", "prop, cop, two passes: that is it")
	expect(h.declarer == 0 and h.partner == 1 and h.trumps == Hand.suit(h.turned) and h.turn == 0, "0 and 1 play together in the turned suit, left of the dealer leads")
	h = Hand.deal(1, 3)
	expect(_says(h, [0, 1, 0, 0]) and h.turn == 0 and h.options(0) == [0, 2], "the first to speak may still accept after passing")
	expect(h.say(Hand.COP) and h.phase == "play" and h.declarer == 1 and h.partner == 0, "and then plays with the proposer")
	h = Hand.deal(1, 3)
	expect(_says(h, [0, 1, 0, 0, 0]) and h.turn == 1 and h.is_left_alone(), "if not, the proposer is left alone")
	expect(h.options(1) == [0, 3, 4, 5, 7, 8], "and may go higher or give up")
	expect(h.say(Hand.SOLO) and h.phase == "play" and h.declarer == 1 and h.partner == Hand.NOBODY, "to a solo, say")
	h = Hand.deal(1, 3)
	expect(_says(h, [0, 1, 0, 0, 0, 0]) and h.is_thrown_in(), "or throw in")
	h = Hand.deal(1, 3)
	expect(_says(h, [0, 0, 1, 0]) and h.turn == 0 and h.options(0) == [0, 2], "only the first to speak has this right")
	h = Hand.deal(1, 3)
	expect(_says(h, [1, 0, 0, 0]) and h.turn == 0 and h.is_left_alone(), "the first to speak can be left alone too")
	h = Hand.deal(1, 3)
	expect(_says(h, [0, 3, 0, 0]) and h.phase == "play", "nobody comes back over a solo")
	h = Hand.deal(1, 3)
	expect(_says(h, [1, 2, 3]) and h.turn == 3, "a solo goes over prop and cop")
	expect(h.say(0) and h.turn == 0 and h.options(0) == [0, 4, 5, 7, 8], "the proposer may go higher still")
	expect(h.say(0) and h.turn == 1 and h.say(4) and h.turn == 2, "so may the one who accepted")
	expect(h.say(0) and h.phase == "play" and h.contract == Hand.MISERE and h.declarer == 1 and h.partner == Hand.NOBODY, "and the highest plays alone")
	h = Hand.deal(1, 3)
	expect(_says(h, [0, 5]) and h.options(2) == [0, 6, 7, 8], "over an abundance, one in the turned suit")
	expect(_says(h, [6, 0, 0]) and h.phase == "play" and h.trumps == Hand.suit(h.turned), "which has its trumps already")
	h = Hand.deal(1, 3)
	expect(h.say(8) and h.options(1) == [0], "nothing is higher than all thirteen")


func contracts() -> void:
	for bid in [3, 4, 5, 7, 8]:
		for who in 4:
			var h = Hand.deal(44, 3)
			for s in 4:
				h.say(bid if s == who else 0)
			expect(h.contract == bid and h.declarer == who, "contract %d of %d" % [bid, who])
			if bid == 5:
				expect(h.phase == "suit" and h.turn == who and h.legal(who).is_empty(), "an abundance names its trumps first")
				expect(not h.name_trumps(4) and h.name_trumps(2) and h.trumps == 2, "any suit")
			expect(h.phase == "play" and h.turn == (who if bid == 8 else 0), "%d: who leads" % bid)
			expect(h.trumps == (Hand.suit(h.turned) if bid == 3 else 2 if bid == 5 else -1), "%d: the trumps" % bid)


func following() -> void:
	expect(Hand.beats(12, 11, -1) and not Hand.beats(11, 12, -1), "the higher card")
	expect(not Hand.beats(25, 3, -1) and Hand.beats(13, 12, 1) and not Hand.beats(12, 13, 1), "another suit loses, a trump wins")
	expect(Hand.winner_of([[2, 5], [3, 20], [0, 9], [1, 39]], 3) == [1, 39], "the only trump")
	expect(Hand.winner_of([[2, 5], [3, 20], [0, 9], [1, 39]], -1) == [0, 9], "no trumps")


## Looks for a deal in which random play gives the side that bid one of these numbers of tricks at the end.
func _ends_with(bids: Array, want: Array) -> Object:
	for s in 4000:
		var h = Hand.deal(s, 3)
		if not _says(h, bids):
			return null
		if h.phase == "suit":
			h.name_trumps(0)
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		while h.phase == "play":
			var can: Array = h.legal(h.turn)
			h.play(can[rng.randi() % can.size()])
		if h.made() in want:
			return h
	return null


func deciding() -> void:
	var h = _ends_with([3, 0, 0, 0], [5])
	expect(h != null and h.decided() == 1 and h.tricks()[0] == 5, "a solo stops at the fifth trick")
	h = _ends_with([3, 0, 0, 0], [0, 1, 2])
	expect(h != null and h.decided() == -1 and h.plays.size() < 52, "and as soon as five are out of reach")
	h = _ends_with([4, 0, 0, 0], [1])
	expect(h != null and h.decided() == -1 and Hand.winner_of(h.last_trick(), -1)[0] == 0, "a misère stops at its first trick")
	h = _ends_with([4, 0, 0, 0], [0])
	expect(h != null and h.decided() == 1 and h.plays.size() == 52, "and is only made after thirteen")
	h = _ends_with([8, 0, 0, 0], [0, 1, 2, 3])
	expect(h != null and h.decided() == -1 and h.score() == [-18, 6, 6, 6], "all thirteen is lost at the first that is missing")


func scores() -> void:
	for row in [[[3, 0, 0, 0], 1, [5], [3, -1, -1, -1]], [[3, 0, 0, 0], -1, [0, 1, 2, 3, 4], [-3, 1, 1, 1]], [[4, 0, 0, 0], 1, [0], [6, -2, -2, -2]],
			[[1, 2, 0, 0], 1, [8], [1, 1, -1, -1]], [[1, 0, 2, 0], -1, [0, 1, 2, 3, 4, 5, 6, 7], [-1, 1, -1, 1]], [[7, 0, 0, 0], -1, [1], [-12, 4, 4, 4]], [[5, 0, 0, 0], -1, [0, 1, 2, 3], [-9, 3, 3, 3]]]:
		var h = _ends_with(row[0], row[2])
		expect(h != null and h.decided() == row[1] and h.score() == row[3], "%s gives %s" % [str(row[0]), str(h.score()) if h != null else "nothing"])
	var h2 = Hand.deal(3, 3)
	expect(_says(h2, [7, 0, 0, 0]) and not h2.is_shown(0), "an open misère is not shown at once")
	for _k in 4:
		h2.play(h2.legal(h2.turn)[0])
	expect(h2.phase == "over" or h2.is_shown(0) and not h2.is_shown(1), "but after the first trick")


func saving() -> void:
	for bad in [null, {}, {"seed": "x", "dealer": 0, "bids": [], "cards": [], "trumps": -1}, {"seed": "1", "dealer": 9, "bids": [], "cards": [], "trumps": -1},
			{"seed": "1", "dealer": 0, "bids": [2], "cards": [], "trumps": -1}, {"seed": "1", "dealer": 0, "bids": [], "cards": [5], "trumps": -1}, {"seed": "1", "dealer": 0, "bids": [0.5], "cards": [], "trumps": -1}]:
		expect(Hand.from_dict(bad) == null, "not a hand: %s" % str(bad))


func random_hands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var kinds := {}
	for n in 1500:
		var h = Hand.deal(rng.randi(), n % 4, n % 3 != 0)
		var guard := 0
		while h.phase != "over" and guard < 200:
			guard += 1
			if h.phase == "bid":
				var o: Array = h.options(h.turn)
				expect(h.turn >= 0 and o.size() > 0 and o[0] == 0, "somebody is always asked, and may always pass")
				h.say(o[rng.randi() % o.size()] if rng.randf() < 0.3 else 0)
			elif h.phase == "suit":
				h.name_trumps(rng.randi() % 4)
			else:
				var can: Array = h.legal(h.turn)
				var on: Array = h.trick()
				if not on.is_empty() and h.hand(h.turn).any(func(c: int) -> bool: return Hand.suit(c) == Hand.suit(on[0][1])):
					expect(can.all(func(c: int) -> bool: return Hand.suit(c) == Hand.suit(on[0][1])), "follow suit")
				h.play(can[rng.randi() % can.size()])
			if rng.randf() < 0.04:
				var text := JSON.stringify(h.to_dict())
				var back = Hand.from_dict(JSON.parse_string(text))
				expect(back != null and JSON.stringify(back.to_dict()) == text and back.turn == h.turn and back.phase == h.phase and back.tricks() == h.tricks() and back.bids == h.bids, "a saved hand comes back the same")
				var was = h.before_last_of(1)
				expect(was == null or was.turn == 1, "taken back, it is that seat's turn again")
		expect(h.phase == "over", "every hand ends")
		var sum: int = h.score().reduce(func(a: int, b: int) -> int: return a + b, 0)
		expect(sum == 0, "the four scores add up to nothing")
		expect(h.is_thrown_in() or h.decided() != 0, "and is decided")
		expect(h.stops or h.is_thrown_in() or h.plays.size() == 52, "played to the end when asked")
		kinds[h.contract] = kinds.get(h.contract, 0) + 1
	expect(kinds.size() == 8, "all kinds came up: %s" % str(kinds))
