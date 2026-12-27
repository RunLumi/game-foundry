extends SceneTree
## Reason codes are true of the cards. 1,500 seeded hands are played by the computer players only
## (AI.choose_bid and AI.choose for all four seats, rules from rules.gd). Before every card the test
## rebuilds what the seat could see, from its own hand, the bids, the tricks won, the cards played
## and the voids shown in play, and checks that the code it was given is true of those cards,
## read literally. Every code must come up at least once. Nothing here bends to the AI.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const HANDS := 1500
var checks := 0
var failures := 0
var printed := 0
var seen_codes: Dictionary = {}
var counts: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if printed < 100000:
			printed += 1
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: reasons watchdog")
		quit(1))
	call_deferred("_run")


# ── what a seat can see ─────────────────────────────────────────────────────
func _alive(bids: Array, tricks: Array, s: int) -> bool:
	return int(bids[s]) == R.NIL and int(tricks[s]) == 0


func _team_need(bids: Array, tricks: Array, t: int) -> int:
	return R.contract(bids, t) - R.counted_tricks(bids, tricks, t)


## No higher card of c's suit is unplayed outside the hand.
func _master(c: int, hand: Array, seen: Array) -> bool:
	for r in range(R.rank(c) + 1, 13):
		var other: int = R.suit(c) * 13 + r
		if not other in hand and not other in seen:
			return false
	return true


func _min_rank(cards: Array) -> int:
	var m := 99
	for c in cards:
		m = mini(m, R.rank(c))
	return m


func _max_rank(cards: Array) -> int:
	var m := -1
	for c in cards:
		m = maxi(m, R.rank(c))
	return m


func _plain(cards: Array) -> Array:
	var out: Array = []
	for c in cards:
		if R.suit(c) != R.SPADE:
			out.append(c)
	return out


func _not_void(cards: Array, voids: Array) -> Array:
	var out: Array = []
	for c in cards:
		if not R.suit(c) in voids:
			out.append(c)
	return out


## A lead is low from the longest plain suit: c is a plain card, the lowest of its suit in hand,
## and that suit is the longest plain suit the seat may lead.
func _low_ok(c: int, hand: Array, legal: Array) -> bool:
	if R.suit(c) == R.SPADE:
		return false
	var s: int = R.suit(c)
	var n := R.count_suit(hand, s)
	for x in legal:
		if R.suit(x) != R.SPADE and R.count_suit(hand, R.suit(x)) > n:
			return false
	for h in hand:
		if R.suit(h) == s and R.rank(h) < R.rank(c):
			return false
	return true


# ── the reason, read literally ──────────────────────────────────────────────
## "" when the code is true of the cards the seat could see, else why it is not.
func _false_reason(code: String, c: int, v: Dictionary) -> String:
	var legal: Array = R.legal(v["hand"], v["trick"], v["broken"])
	if v["trick"].is_empty():
		return _lead_reason(code, c, v, legal)
	return _follow_reason(code, c, v, legal)


func _lead_reason(code: String, c: int, v: Dictionary, legal: Array) -> String:
	var seat: int = v["seat"]
	var hand: Array = v["hand"]
	var seen: Array = v["seen"]
	var bids: Array = v["bids"]
	var tricks: Array = v["tricks"]
	match code:
		"only":
			return "" if legal.size() == 1 else "only, with %d legal" % legal.size()
		"nil_lead":
			if not _alive(bids, tricks, seat):
				return "the seat's Nil is not alive"
			var pool: Array = _plain(legal)
			if pool.is_empty():
				pool = legal
			return "" if R.rank(c) == _min_rank(pool) else "not the lowest card a Nil may lead"
		"shield":
			if not _alive(bids, tricks, R.partner(seat)):
				return "the partner's Nil is not alive"
			return "" if _master(c, hand, seen) else "a higher card of its suit is still out"
		"boss":
			return "" if _master(c, hand, seen) else "a higher card of its suit is still out"
		"low":
			return "" if _low_ok(c, hand, legal) else "not the lowest card of the longest plain suit"
		"soft":
			return "" if R.rank(c) <= AI.LOW_LEAD else "not an eight or lower"
		"rest":
			if R.rank(c) <= AI.LOW_LEAD:
				return "an eight or lower"
			# Least risky: every lower lead is a spade, or in a suit an opponent can trump.
			var trumped: Array = v["voids"][R.next_seat(seat)] + v["voids"][(seat + 3) % 4]
			for x in _plain(legal):
				if R.rank(x) < R.rank(c) and not R.suit(x) in trumped:
					return "a lower card, %s, could be led safely" % R.name_card(x)
			return ""
		"probe":
			for o in [R.next_seat(seat), (seat + 3) % 4]:
				if not _alive(bids, tricks, o):
					continue
				var ok: Array = _not_void(_plain(legal), v["voids"][o])
				if c in ok and R.rank(c) == _min_rank(ok):
					return ""
			return "no live Nil opponent could be made to win it, or not the lowest such card"
	return "%s is not a code for a lead" % code


func _follow_reason(code: String, c: int, v: Dictionary, legal: Array) -> String:
	var seat: int = v["seat"]
	var hand: Array = v["hand"]
	var trick: Array = v["trick"]
	var seen: Array = v["seen"]
	var bids: Array = v["bids"]
	var tricks: Array = v["tricks"]
	var leader: int = v["leader"]
	var led: int = R.suit(trick[0])
	var wi := R.winning_index(trick)
	var win: int = trick[wi]
	var win_seat := R.seat_of(leader, wi)
	var winners: Array = []
	var losers: Array = []
	for x in legal:
		if R.beats(x, win, led):
			winners.append(x)
		else:
			losers.append(x)
	var partner := R.partner(seat)
	var team := R.team(seat)
	match code:
		"only":
			return "" if legal.size() == 1 else "only, with %d legal" % legal.size()
		"under":
			if not _alive(bids, tricks, seat):
				return "the seat's Nil is not alive"
			if losers.is_empty():
				return "no card here stays under the winner"
			var pool: Array = _plain(losers)
			if pool.is_empty():
				pool = losers
			return "" if c in pool and R.rank(c) == _max_rank(pool) else "not the highest card under the winner"
		"below":
			return "" if c in losers and R.rank(c) == _max_rank(losers) else "not the highest card that stays under the winner"
		"over":
			return "" if losers.is_empty() and R.rank(c) == _max_rank(legal) else "a card here stays under the winner, or not the highest"
		"cover":
			if not _alive(bids, tricks, partner):
				return "the partner's Nil is not alive"
			if win_seat != partner:
				return "the partner is not winning"
			return "" if c in winners and R.rank(c) == _min_rank(winners) else "not the cheapest card that takes the partner's trick"
		"high":
			if not _alive(bids, tricks, partner):
				return "the partner's Nil is not alive"
			if (partner - leader + 4) % 4 < trick.size():
				return "the partner has already played"
			return "" if c in winners and R.rank(c) == _max_rank(winners) else "not the highest card that wins"
		"leave":
			if R.team(win_seat) == team or not _alive(bids, tricks, win_seat):
				return "the winner is not an opposing live Nil"
			return "" if c in losers and R.rank(c) == _min_rank(losers) else "not the lowest card that does not win"
		"duck":
			if _team_need(bids, tricks, team) > 0:
				return "the team has not made its bid"
			return "" if c in losers and R.rank(c) == _max_rank(losers) else "not the highest card that does not win"
		"cheap":
			return "" if losers.is_empty() and R.rank(c) == _min_rank(legal) else "a card here does not win, or not the lowest"
		"set":
			# A broken Nil has no part in its own team's bid, so it may set the others at any time.
			if _team_need(bids, tricks, team) > 0 and int(bids[seat]) != R.NIL:
				return "the team has not made its bid"
			if R.team(win_seat) == team:
				return "the partner is winning"
			var ot := (team + 1) % 2
			var need := _team_need(bids, tricks, ot)
			var left := 13
			for n in tricks:
				left -= int(n)
			if need <= 0 or need > left:
				return "the other team does not still need tricks it can still miss"
			return "" if c in winners else "does not beat the winner"
		"partner":
			return "" if win_seat == partner else "the partner is not winning"
		"safe":
			if win_seat != partner:
				return "the partner is not winning"
			return "" if c in winners and _master(c, hand, seen) else "does not win with a master card"
		"lost":
			return "" if winners.is_empty() and R.rank(c) == _min_rank(legal) else "a card here can win, or not the lowest"
		"win":
			return "" if c in winners and R.rank(c) == _min_rank(winners) else "not the cheapest card that wins"
		"trump":
			if R.count_suit(hand, led) > 0:
				return "the seat holds the suit led"
			return "" if R.suit(c) == R.SPADE and c in winners else "not a spade that takes the trick"
		"third":
			if trick.size() != 2:
				return "not third to play"
			return "" if c in winners and R.rank(c) == _max_rank(winners) else "not the highest card that wins"
		"second":
			if trick.size() != 1:
				return "not second to play"
			return "" if c in losers and R.rank(c) == _min_rank(losers) else "not the lowest card that does not win"
		"boss":
			return "" if c in winners and _master(c, hand, seen) else "does not win with a master card"
	return "%s is not a code for a follow" % code


# ── the hands ───────────────────────────────────────────────────────────────
func _run() -> void:
	var rng := RandomNumberGenerator.new()
	for h in HANDS:
		rng.seed = 7000 + h
		var d := R.deck()
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = d[i]
			d[i] = d[j]
			d[j] = t
		var dealer := h % 4
		var hands: Array = [[], [], [], []]
		for i in 52:
			hands[(dealer + 1 + i) % 4].append(d[i])
		_play_hand(h, hands, dealer)
	var missing: Array = []
	for code in HandLog.WHY.keys():
		if not seen_codes.has(code):
			missing.append(code)
	expect(missing.is_empty(), "every reason code comes up (missing: %s)" % str(missing))
	var keys := counts.keys()
	keys.sort()
	for k in keys:
		print("reason %s: %d" % [k, counts[k]])
	print("test_reasons: %d hands, %d checks, %d failures" % [HANDS, checks, failures])
	quit(1 if failures > 0 else 0)


func _play_hand(h: int, hands: Array, dealer: int) -> void:
	var bids: Array = [-1, -1, -1, -1]
	var first := R.next_seat(dealer)
	for i in 4:
		var bidder := (first + i) % 4
		bids[bidder] = AI.choose_bid(hands[bidder], bids[R.partner(bidder)])
	var tricks: Array = [0, 0, 0, 0]
	var voids: Array = [[], [], [], []]
	var seen: Array = []
	var broken := false
	var leader := first
	for t in 13:
		var trick: Array = []
		for i in 4:
			var seat := R.seat_of(leader, i)
			var hand: Array = hands[seat]
			var view := {"hand": hand.duplicate(), "seat": seat, "trick": trick.duplicate(), "leader": leader,
				"bids": bids.duplicate(), "tricks": tricks.duplicate(), "broken": broken,
				"seen": seen.duplicate(), "voids": voids.duplicate(true)}
			var pick: Dictionary = AI.choose(view)
			var c: int = pick["card"]
			var code: String = pick["code"]
			var where := "hand %d trick %d seat %d" % [h, t, seat]
			expect(c in R.legal(hand, trick, broken), "%s: %s is not a legal card" % [where, R.name_card(c)])
			expect(HandLog.WHY.has(code), "%s: code '%s' is not a reason" % [where, code])
			var why := _false_reason(code, c, view)
			expect(why == "", "%s: %s (%s): %s" % [where, code, R.name_card(c), why])
			if HandLog.WHY.has(code):
				seen_codes[code] = true
				counts[code] = int(counts.get(code, 0)) + 1
			# Play the card as the game does.
			if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
				voids[seat].append(R.suit(trick[0]))
			if R.suit(c) == R.SPADE:
				broken = true
			hand.erase(c)
			trick.append(c)
			seen.append(c)
		var w := R.seat_of(leader, R.winning_index(trick))
		tricks[w] += 1
		leader = w
