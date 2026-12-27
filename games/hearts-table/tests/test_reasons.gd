extends SceneTree
## Reason codes are true of the cards. 1,500 seeded hands are played by the computer players only
## (real passes, AI.choose for all four seats, rules from rules.gd). Before every card the test
## rebuilds what the seat could see (its hand, the cards seen, the points each seat took) from the
## deal and the play alone, and checks that the code it was given is true of those cards. Every
## code must come up at least once.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const HANDS := 1500
const QS := R.QUEEN_SPADES
const KS := R.SPADE * 13 + 11
const AS := R.SPADE * 13 + 12
var checks := 0
var failures := 0
var reported: Dictionary = {}
var seen_codes: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if reported.size() < 40 and not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: reasons watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Shooting the moon as the cards show it: one other seat holds every point so far, with at least
## AI.GUARD_FROM of them. Returns that seat or -1.
func _moon_for(won: Array, seat: int) -> int:
	var holders: Array = []
	for s in 4:
		if R.trick_points(won[s]) > 0:
			holders.append(s)
	if holders.size() != 1 or holders[0] == seat:
		return -1
	return holders[0] if R.trick_points(won[holders[0]]) >= AI.GUARD_FROM else -1


func _max_rank(cards: Array) -> int:
	var m := -1
	for c in cards:
		m = maxi(m, R.rank(c))
	return m


func _min_rank(cards: Array) -> int:
	var m := 99
	for c in cards:
		m = mini(m, R.rank(c))
	return m


## The reason for card c, checked against what the seat could see. "" when the code is true.
func _false_reason(code: String, c: int, seat: int, hand: Array, trick: Array, leader: int,
		broken: bool, first: bool, seen: Array, won: Array) -> String:
	var legal: Array = R.legal(hand, trick, broken, first)
	var lead_case := trick.is_empty()
	var led := -1 if lead_case else R.suit(trick[0])
	var guard := QS in hand or KS in hand or AS in hand
	var qs_out := not QS in seen and not QS in hand
	var void_seat := not lead_case and R.count_suit(hand, led) == 0
	var moon := _moon_for(won, seat)
	var win_idx := R.winning_index(trick)
	var win: int = trick[win_idx] if not lead_case else -1
	var win_seat := R.seat_of(leader, win_idx) if not lead_case else -1
	var pts := R.trick_points(trick)
	var last := trick.size() == 3
	var safe: Array = legal.filter(func(x: int) -> bool: return x != QS)
	var beating: Array = safe.filter(func(x: int) -> bool: return R.beats(x, win, led)) if not lead_case else []
	var under: Array = safe.filter(func(x: int) -> bool: return not R.beats(x, win, led)) if not lead_case else []
	var points: Array = legal.filter(func(x: int) -> bool: return R.points_of(x) > 0)
	var played_moon := false
	for i in trick.size():
		played_moon = played_moon or R.seat_of(leader, i) == moon

	# Any lead: the queen of spades is led only when nothing else is legal.
	if lead_case and c == QS and legal.size() > 1:
		return "led the queen of spades while %d cards were legal" % legal.size()
	match code:
		"only":
			return "" if legal.size() == 1 else "only, but %d cards are legal" % legal.size()
		"flush":
			return "" if lead_case and R.suit(c) == R.SPADE and R.rank(c) < R.rank(QS) and qs_out and not guard \
				else "flush is not a low spade with the queen out"
		"low":
			return "" if lead_case and R.rank(c) <= AI.LOW_LEAD else "low is not a lead at or below the ten"
		"least":
			if not (lead_case and R.rank(c) > AI.LOW_LEAD):
				return "least is not a lead above the ten"
			for x in legal:
				if x != QS and R.suit(x) != R.HEART and not (guard and R.suit(x) == R.SPADE) and R.rank(x) <= AI.LOW_LEAD:
					return "least while a lower lead (%s) was open" % R.name_card(x)
			return ""
		"drop":
			return "" if not lead_case and c == QS and led == R.SPADE and R.rank(win) > R.rank(QS) and not (moon >= 0 and win_seat == moon) \
				else "drop is not the queen onto a higher spade"
		"free":
			return "" if last and pts == 0 and c != QS and R.rank(c) == _max_rank(safe) else "free is not the biggest safe card on a point-less last card"
		"under":
			return "" if not lead_case and c != QS and not R.beats(c, win, led) and not under.is_empty() \
				and R.rank(c) == _max_rank(under) else "under is not the highest card that stays under"
		"must":
			if not (last and c != QS and not safe.is_empty() and R.rank(c) == _max_rank(safe)):
				return "must is not the biggest safe card on the last card"
			for x in safe:
				if not R.beats(x, win, led):
					return "must while %s does not beat the winner" % R.name_card(x)
			return ""
		"cheap":
			if not (not last and c != QS and not safe.is_empty() and R.rank(c) == _min_rank(safe)):
				return "cheap is not the lowest safe card"
			for x in safe:
				if not R.beats(x, win, led):
					return "cheap while %s does not beat the winner" % R.name_card(x)
			return ""
		"stop":
			if not (last and moon >= 0 and pts >= 1 and pts <= 12 and win_seat == moon and c != QS and R.beats(c, win, led)):
				return "stop does not take a moon-holder's trick of 1 to 12 points"
			return "" if not beating.is_empty() and R.rank(c) == _max_rank(beating) else "stop is not the highest card taking the trick"
		"keep":
			if not lead_case and not void_seat:
				# Keep while following spades: the queen is in hand, the winner is a higher spade held by the moon-holder.
				if not (led == R.SPADE and QS in legal and R.rank(win) > R.rank(QS) and moon >= 0 and win_seat == moon):
					return "keep while following does not face the moon-holder's higher spade with the queen in hand"
				var want: Array = under if not under.is_empty() else safe
				return "" if c in want and R.rank(c) == _max_rank(want) else "keep while following is not the highest card under the winner"
			if not void_seat:
				return "keep without a suit led or a follow"
			if moon < 0 or points.is_empty() or R.points_of(c) > 0:
				return "keep without the moon-holder or with points played"
			if played_moon and win_seat != moon:
				return "keep where give applies"
			return ""
		"give":
			if not void_seat or moon < 0 or points.is_empty() or not played_moon or win_seat == moon:
				return "give is not a void play with the moon-holder played and not winning"
			if R.points_of(c) == 0:
				return "give plays no points"
			return "" if (c == QS if QS in points else R.rank(c) == _max_rank(points)) else "give is not the queen or the highest point card"
		"queen":
			return "" if void_seat and c == QS else "queen with a card of the suit led, or not the queen"
		"shed":
			return "" if void_seat and (c == KS or c == AS) and qs_out else "shed without the queen unseen and out of hand"
		"heart":
			if not (void_seat and R.suit(c) == R.HEART):
				return "heart is not a heart on a void"
			var hearts := hand.filter(func(x: int) -> bool: return R.suit(x) == R.HEART)
			return "" if R.rank(c) == _max_rank(hearts) else "heart is not the highest heart held"
		"spare":
			return "" if void_seat and R.points_of(c) == 0 and points.is_empty() else "spare while a point card was playable or a card of the suit led was held"
	return "unknown code %s" % code


func _run() -> void:
	_clean()
	var counts: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	for h in HANDS:
		rng.seed = 7000 + h
		var d := R.deck()
		for i in range(51, 0, -1):
			var j := rng.randi_range(0, i)
			var t: int = d[i]
			d[i] = d[j]
			d[j] = t
		var hands: Array = [[], [], [], []]
		for i in 52:
			hands[i % 4].append(d[i])
		var dir: int = h % 4
		# Real passes: every seat passes with the computer's choice, then the cards change hands.
		if dir != R.HOLD:
			var passes: Array = []
			for s in 4:
				passes.append(AI.choose_pass(hands[s]))
			for s in 4:
				for c in passes[s]:
					hands[s].erase(c)
			for s in 4:
				hands[R.pass_target(s, dir)].append_array(passes[s])
		var leader := R.first_leader(hands)
		var won: Array = [[], [], [], []]
		var voids: Array = [[], [], [], []]
		var seen: Array = []
		var broken := false
		for t in 13:
			var trick: Array = []
			var first := t == 0
			for i in 4:
				var seat := R.seat_of(leader, i)
				var hand: Array = hands[seat]
				var pick: Dictionary = AI.choose({"hand": hand, "seat": seat, "trick": trick.duplicate(), "leader": leader,
					"first": first, "broken": broken, "seen": seen.duplicate(), "voids": voids, "won": won})
				var c: int = pick["card"]
				var code: String = pick["code"]
				var legal: Array = R.legal(hand, trick, broken, first)
				expect(c in legal, "hand %d trick %d seat %d played an illegal card" % [h, t, seat])
				expect(HandLog.WHY.has(code), "hand %d: code %s is a known reason" % [h, code])
				var why := _false_reason(code, c, seat, hand, trick, leader, broken, first, seen, won)
				expect(why == "", "hand %d trick %d seat %d: %s (%s): %s" % [h, t, seat, code, R.name_card(c), why])
				seen_codes[code] = true
				counts[code] = int(counts.get(code, 0)) + 1
				# Play the card as the game does.
				if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
					voids[seat].append(R.suit(trick[0]))
				if R.suit(c) == R.HEART:
					broken = true
				hand.erase(c)
				trick.append(c)
				seen.append(c)
			var w := R.seat_of(leader, R.winning_index(trick))
			for c in trick:
				if R.points_of(c) > 0:
					won[w].append(c)
			leader = w
	var missing: Array = []
	for code in HandLog.WHY.keys():
		if not seen_codes.has(code):
			missing.append(code)
	expect(missing.is_empty(), "every reason code comes up (missing: %s)" % str(missing))
	print("reason counts: %s" % str(counts))
	_clean()
	print("test_reasons: %d hands, %d checks, %d failures" % [HANDS, checks, failures])
	quit(1 if failures > 0 else 0)
