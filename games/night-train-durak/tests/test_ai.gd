extends SceneTree
## The other players and the hint (scripts/ai.gd): always a legal move, nothing but the view is used, the time
## budget, each level is the fool less often than the level below, and every checkable hint reason is true.

const Rules = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

const LEVEL_NAMES := ["gentle", "steady", "sharp"]
const WHY_KEYS := ["why_lowest_beats", "why_none_higher", "why_cheapest_rank", "why_keep_trumps", "why_take_cheap",
	"why_must_take", "why_pass_nothing_fits", "why_pass_keep", "why_transfer", "why_low_lead", "why_low_trump", "why_pair",
	"why_cannot_beat", "why_take_not_all", "why_sharp"]
## Paired deals for three and four players: hands per table, and how much less often Sharp must be the fool.
const PAIRED_HANDS := 300

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 40:
			print("FAIL: ", what)


func _initialize() -> void:
	legal_moves()
	hidden_cards()
	endgame_knowledge()
	time_budget()
	levels()
	hints()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


# ---------------------------------------------------------------- positions

func opts_of(k: int) -> Dictionary:
	return {"transfer": k & 1 == 1, "neighbours_only": k & 2 == 2, "first_five": k & 4 == 0}


## Calls visit(state) for `count` positions that are not over, reached by seeded play: random moves, or (every
## other hand, when `mixed`) the computer players of all three levels.
func walk(count: int, seed_base: int, mixed: bool, visit: Callable, players: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_base
	var done := 0
	var hand_no := 0
	while done < count:
		hand_no += 1
		var n := players if players > 0 else 2 + hand_no % 3
		var s := Rules.new_hand(n, seed_base + hand_no, opts_of(hand_no / 3))
		var by_ai := mixed and hand_no % 2 == 0
		while s["phase"] != "over" and done < count:
			visit.call(s)
			done += 1
			var moves := Rules.legal(s)
			var move: Dictionary = moves[rng.randi() % moves.size()]
			if by_ai and rng.randf() < 0.85:
				move = AI.choose(Rules.view(s, s["turn"]), (int(s["turn"]) + hand_no) % 3, hand_no)
			s = Rules.play(s, move)


func listed(moves: Array, move: Dictionary) -> bool:
	for candidate: Dictionary in moves:
		if candidate == move:
			return true
	return false


# ---------------------------------------------------------------- always a legal move

func legal_moves() -> void:
	for level in 3:
		var phases := {}
		walk(4000, 1000 + level * 50000, level > 0, func(s: Dictionary) -> void:
			var seat: int = s["turn"]
			var view := Rules.view(s, seat)
			var before := view.duplicate(true)
			var tie := checks
			var move := AI.choose(view, level, tie)
			phases[s["phase"]] = true
			expect(listed(Rules.legal(s), move), "%s plays a legal move (%s in %s)" % [LEVEL_NAMES[level], move, s["phase"]])
			expect(view == before, "%s leaves the view as it was" % LEVEL_NAMES[level])
			expect(AI.choose(view, level, tie) == move, "%s gives the same move when asked again" % LEVEL_NAMES[level])
			if seat != 0 or checks % 50 == 0:
				var idle := Rules.view(s, (seat + 1) % int(s["players"]))
				expect(AI.choose(idle, level, 1) == {}, "%s has no move when it is not its turn" % LEVEL_NAMES[level]))
		expect(phases.size() == 3, "%s was asked to lead, to answer and to throw in" % LEVEL_NAMES[level])
	var over := Rules.new_hand(2, 1, {})
	expect(AI.choose(Rules.view(over, 1 - int(over["turn"])), AI.SHARP, 0) == {}, "no move for the seat that waits")


# ---------------------------------------------------------------- nothing but the view

## The same position with the cards this seat has never seen dealt differently among the other hands and the deck.
func reshuffled(s: Dictionary, seat: int, rng: RandomNumberGenerator) -> Dictionary:
	var other: Dictionary = s.duplicate(true)
	var slots: Array = []
	var pool: Array = []
	for who in int(s["players"]):
		if who == seat:
			continue
		var hand: Array = other["hands"][who]
		for i in hand.size():
			if not (other["seen"][who] as Array).has(hand[i]):
				slots.append([hand, i])
				pool.append(hand[i])
	var talon: Array = other["talon"]
	for i in range(1, talon.size()):
		slots.append([talon, i])
		pool.append(talon[i])
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: int = pool[i]
		pool[i] = pool[j]
		pool[j] = held
	for i in slots.size():
		slots[i][0][slots[i][1]] = pool[i]
	return other


func same_cards(a: Dictionary, b: Dictionary) -> bool:
	if a["talon"] != b["talon"]:
		return false
	for who in int(a["players"]):
		var mine: Array = (a["hands"][who] as Array).duplicate()
		var theirs: Array = (b["hands"][who] as Array).duplicate()
		mine.sort()
		theirs.sort()
		if mine != theirs:
			return false
	return true


func hidden_cards() -> void:
	for level in 3:
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + level
		var pairs := [0]
		var moved := [0]
		walk(9000, 200000 + level * 50000, true, func(s: Dictionary) -> void:
			if pairs[0] >= 2200:
				return
			var seat: int = s["turn"]
			var twin := reshuffled(s, seat, rng)
			if same_cards(s, twin):
				return
			pairs[0] += 1
			var view := Rules.view(s, seat)
			var twin_view := Rules.view(twin, seat)
			expect(view == twin_view, "the seat sees the same although the hidden cards differ")
			var move := AI.choose(view, level, pairs[0])
			expect(AI.choose(twin_view, level, pairs[0]) == move, "%s plays the same move whatever the hidden cards are" % LEVEL_NAMES[level])
			expect(listed(Rules.legal(twin), move), "%s: the move is legal in the other deal too" % LEVEL_NAMES[level])
			if level == AI.SHARP:
				expect(AI.hint(view) == AI.hint(twin_view), "the hint is the same whatever the hidden cards are")
			if Rules.view(twin, (seat + 1) % int(s["players"])) != Rules.view(s, (seat + 1) % int(s["players"])):
				moved[0] += 1)
		expect(pairs[0] >= 2000, "%s: at least 2,000 pairs of deals were compared (%d)" % [LEVEL_NAMES[level], pairs[0]])
		expect(moved[0] > pairs[0] / 2, "%s: the other seats did see a difference (%d)" % [LEVEL_NAMES[level], moved[0]])


## What the sharp player works out in a two-player endgame is the truth, and only then.
func endgame_knowledge() -> void:
	var known := [0]
	var searched := [0]
	walk(6000, 400000, true, func(s: Dictionary) -> void:
		var seat: int = s["turn"]
		var view := Rules.view(s, seat)
		var guess := AI.known_hand(view)
		if (s["talon"] as Array).size() > 1:
			expect(guess.is_empty(), "with cards in the deck the other hand is not known")
			return
		var truth: Array = (s["hands"][1 - seat] as Array).duplicate()
		truth.sort()
		known[0] += 1
		expect(guess == truth, "deck gone, two players: the other hand is counted exactly")
		if not AI._search(view).is_empty():
			searched[0] += 1, 2)
	expect(known[0] > 300, "two-player endgames were reached (%d)" % known[0])
	expect(searched[0] > 100, "the endgame search gave the move (%d times)" % searched[0])
	walk(600, 410000, false, func(s: Dictionary) -> void:
		expect(AI.known_hand(Rules.view(s, s["turn"])).is_empty(), "three or four players: no hand is known"), 3)
	# With three and four players the sharp player plays the hand out in its head once the deck is gone.
	var rolled := [0]
	var changed := [0]
	walk(3000, 420000, true, func(s: Dictionary) -> void:
		var view := Rules.view(s, s["turn"])
		if int(s["players"]) < 3 or not (s["talon"] as Array).is_empty() or Rules.legal(s).size() < 2:
			return
		rolled[0] += 1
		if AI.choose(view, AI.SHARP, 3) != AI.choose(view, AI.STEADY, 3):
			changed[0] += 1)
	expect(rolled[0] > 200 and changed[0] > 20, "deck gone, three or four players: counting changes the move (%d of %d)" % [changed[0], rolled[0]])


# ---------------------------------------------------------------- 50 ms

func time_budget() -> void:
	for level in 3:
		var worst := [0.0]
		var slow := [0]
		var total := [0.0]
		var asked := [0]
		walk(5000, 500000, true, func(s: Dictionary) -> void:
			var view := Rules.view(s, s["turn"])
			var began := Time.get_ticks_usec()
			AI.choose(view, level, 1)
			var ms := (Time.get_ticks_usec() - began) / 1000.0
			worst[0] = maxf(worst[0], ms)
			total[0] += ms
			asked[0] += 1
			slow[0] += 1 if ms > 50.0 else 0)
		print("%s: slowest move %.1f ms, mean %.3f ms, %d of %d above 50 ms" % [LEVEL_NAMES[level], worst[0], total[0] / asked[0], slow[0], asked[0]])
		expect(worst[0] < 150.0, "%s answers in time (slowest %.1f ms; the budget is 50 ms)" % [LEVEL_NAMES[level], worst[0]])


# ---------------------------------------------------------------- each level against the one below

## 400 two-player hands; the first attacker alternates every hand, the seats every two hands.
func duel(high: int, low: int, opts: Dictionary, seed_base: int) -> Array:
	var fools := [0, 0, 0]
	for h in 400:
		var high_seat := (h / 2) % 2
		var s := Rules.new_hand(2, seed_base + h, opts, h % 2)
		var moves := 0
		while s["phase"] != "over" and moves < 2000:
			var seat: int = s["turn"]
			var move := AI.choose(Rules.view(s, seat), high if seat == high_seat else low, h)
			expect(Rules.is_legal(s, move), "a legal move in a duel")
			s = Rules.play(s, move)
			moves += 1
		expect(s["phase"] == "over", "a duel ends")
		if int(s["fool"]) < 0:
			fools[2] += 1
		else:
			fools[0 if int(s["fool"]) == high_seat else 1] += 1
	return fools


func levels() -> void:
	for pair: Array in [[AI.STEADY, AI.GENTLE], [AI.SHARP, AI.STEADY]]:
		for transfer: bool in [false, true]:
			var fools := duel(pair[0], pair[1], {"transfer": transfer}, 900000 + int(pair[0]) * 10000 + (5000 if transfer else 0))
			var names := "%s against %s%s" % [LEVEL_NAMES[pair[0]], LEVEL_NAMES[pair[1]], ", transfer" if transfer else ""]
			print("%s over 400 hands: fool %d times against %d, %d draws" % [names, fools[0], fools[1], fools[2]])
			expect(fools[0] < fools[1], "%s is the fool less often (%d against %d)" % [names, fools[0], fools[1]])
	# Three and four players, paired: the same deals, one seat sharp or steady, everybody else steady.
	for players: int in [3, 4]:
		var fools := paired(players, AI.SHARP, AI.STEADY, 940000 + players * 1000)
		print("%d players, one seat over %d paired hands: the fool %d times as sharp, %d times as steady" % [players, PAIRED_HANDS, fools[0], fools[1]])
		expect(fools[0] * 4 < fools[1] * 3, "%d players: sharp is the fool less often than steady in the same seat and deals (%d against %d)" % [players, fools[0], fools[1]])


func table_hand(players: int, seed_value: int, lead: int, levels_by_seat: Array) -> int:
	var s := Rules.new_hand(players, seed_value, {}, lead)
	var moves := 0
	while s["phase"] != "over" and moves < 3000:
		var seat: int = s["turn"]
		s = Rules.play(s, AI.choose(Rules.view(s, seat), levels_by_seat[seat], seed_value + moves))
		moves += 1
	expect(s["phase"] == "over", "a hand at a table of %d ends" % players)
	return s["fool"]


## [times the seat was the fool at `high`, times at `low`] over PAIRED_HANDS deals; the others play `low`.
func paired(players: int, high: int, low: int, seed_base: int) -> Array:
	var fools := [0, 0]
	for h in PAIRED_HANDS:
		var seat := h % players
		var with_high: Array = []
		var all_low: Array = []
		for i in players:
			with_high.append(high if i == seat else low)
			all_low.append(low)
		var lead := (seat + h / players) % players
		fools[0] += 1 if table_hand(players, seed_base + h, lead, with_high) == seat else 0
		fools[1] += 1 if table_hand(players, seed_base + h, lead, all_low) == seat else 0
	return fools


# ---------------------------------------------------------------- the hint

func hints() -> void:
	var seen := {}
	var false_ones := [0]
	var tables := {}
	walk(21000, 700000, true, func(s: Dictionary) -> void:
		var seat: int = s["turn"]
		var view := Rules.view(s, seat)
		var given := AI.hint(view)
		var why: String = given["why"]
		var sharp := AI.choose(view, AI.SHARP, 0)
		seen[why] = int(seen.get(why, 0)) + 1
		tables[[int(s["players"]), s["opts"]["transfer"], s["opts"]["neighbours_only"], s["opts"]["first_five"]]] = true
		expect(listed(Rules.legal(s), given["move"]), "the hint is a legal move (%s)" % [given["move"]])
		expect(given["move"] == sharp, "the hint is the sharp player's move")
		expect(WHY_KEYS.has(why) and AI.checkable(why) and given["args"] is Array, "the hint gives a known reason (%s)" % why)
		expect(AI.why_holds(view, given), "%s holds in the view for %s in phase %s" % [why, given["move"], s["phase"]])
		var truth := reason_is_true(s, seat, given, sharp)
		false_ones[0] += 0 if truth else 1
		expect(truth, "%s is true for the whole state (%s, hand %s, table %s, trump %d)" % [why, given["move"], s["hands"][seat], s["table"], s["trump"]])
		if checks % 40 == 0:
			false_reasons(view, given))
	print("hint reasons over 21,000 positions: %s; false by the whole state: %d" % [seen, false_ones[0]])
	expect(false_ones[0] == 0, "no hint sentence is false (%d were)" % false_ones[0])
	expect(tables.size() == 24, "two, three and four players with every combination of the switches (%d of 24)" % tables.size())
	for why: String in AI.CHECKABLE:
		expect(seen.has(why), "the reason %s was given at least once" % why)
	expect(int(seen.get("why_sharp", 0)) * 5 < 21000, "the plain sentence is the exception (%d of 21,000)" % int(seen.get("why_sharp", 0)))
	var waiting := Rules.new_hand(3, 5, {})
	var idle := AI.hint(Rules.view(waiting, (int(waiting["turn"]) + 1) % 3))
	expect(idle == {"move": {}, "why": "", "args": []}, "no hint for a seat that is not to move")


func worth(card: int, trump: int) -> int:
	return card % 9 + (9 if card / 9 == trump else 0)


## The highest card a full defence must spend at least (its worth), by trying every way; -1 when there is none.
func defence_cost(hand: Array, open: Array, trump: int, used: Dictionary, i: int) -> int:
	if i >= open.size():
		return 0
	var best := -1
	for card: int in hand:
		if used.has(card) or not Rules.beats(card, open[i], trump):
			continue
		used[card] = true
		var rest := defence_cost(hand, open, trump, used, i + 1)
		used.erase(card)
		if rest >= 0 and (best < 0 or maxi(rest, worth(card, trump)) < best):
			best = maxi(rest, worth(card, trump))
	return best


## The whole sentence of the reason (i18n/ui/en.json), checked from the whole state and written again here
## without the AI's helpers.
func reason_is_true(s: Dictionary, seat: int, given: Dictionary, sharp: Dictionary) -> bool:
	var move: Dictionary = given["move"]
	var trump: int = s["trump"]
	var hand: Array = s["hands"][seat]
	var table: Array = s["table"]
	var card: int = move.get("c", -1)
	var kind: String = move["t"]
	var open: Array = []
	var ranks := {}
	for pair: Array in table:
		if int(pair[1]) < 0:
			open.append(int(pair[0]))
		for lying: int in pair:
			if lying >= 0:
				ranks[lying % 9] = true
	var fitting: Array = []
	var beating := 0
	for other: int in hand:
		if ranks.has(other % 9):
			fitting.append(other)
		for target: int in open:
			beating += 1 if Rules.beats(other, target, trump) else 0
	match str(given["why"]):
		"why_lowest_beats":       # "Lowest card that beats it."
			var target: int = table[move["on"]][0]
			for other: int in hand:
				if Rules.beats(other, target, trump) and worth(other, trump) < worth(card, trump):
					return false
			return kind == "defend" and Rules.beats(card, target, trump) and given["args"] == [card, target]
		"why_low_lead":           # "Your lowest card that is not a trump."
			for other: int in hand:
				if other / 9 != trump and other % 9 < card % 9:
					return false
			return kind == "attack" and table.is_empty() and card / 9 != trump and given["args"] == [card]
		"why_low_trump":          # "Your lowest trump."
			for other: int in hand:
				if other / 9 == trump and other < card:
					return false
			return kind == "attack" and table.is_empty() and card / 9 == trump and given["args"] == [card]
		"why_pair":               # "You hold another card of that rank."
			for other: int in hand:
				if other != card and other % 9 == card % 9:
					return kind == "attack" and table.is_empty() and given["args"] == [card]
			return false
		"why_cheapest_rank":      # "The cheapest card of a rank on the table."
			for other: int in fitting:
				if worth(other, trump) < worth(card, trump):
					return false
			return kind == "attack" and ranks.has(card % 9) and given["args"] == [card]
		"why_none_higher":        # "Nobody has a higher card of that suit left." Given only when no trump is left either.
			for who in int(s["players"]):
				for other: int in s["hands"][who]:
					if who != seat and Rules.beats(other, card, trump):
						return false
			for other: int in s["talon"]:
				if Rules.beats(other, card, trump):
					return false
			return kind == "attack" and given["args"] == [Rules.SUITS[card / 9]]
		"why_cannot_beat":        # "The defender cannot beat it."
			for other: int in s["hands"][s["defender"]]:
				if Rules.beats(other, card, trump):
					return false
			return kind == "attack" and not s["taking"] and int(s["defender"]) != seat and given["args"] == [card]
		"why_must_take":          # "Nothing in your hand beats it."
			return move == {"t": "take"} and beating == 0
		"why_take_not_all":       # "You cannot beat every card."
			return move == {"t": "take"} and beating > 0 and defence_cost(hand, open, trump, {}, 0) < 0
		"why_take_cheap":         # "Taking is cheaper than spending a high trump." High: the queen of trumps or more.
			return move == {"t": "take"} and defence_cost(hand, open, trump, {}, 0) >= 15
		"why_pass_nothing_fits":  # "No card of a rank on the table."
			return move == {"t": "pass"} and fitting.is_empty()
		"why_keep_trumps":        # "Keeps your trumps for later." Passing, when only trumps could be added.
			for other: int in fitting:
				if other / 9 != trump:
					return false
			return move == {"t": "pass"} and not fitting.is_empty()
		"why_pass_keep":          # "Better to keep what you hold." Passing, when only trumps, jacks or higher could be added.
			for other: int in fitting:
				if other / 9 != trump and other % 9 < 5:
					return false
			return move == {"t": "pass"} and not fitting.is_empty()
		"why_transfer":           # "Same rank: pass the attack on."
			return kind == "transfer" and card % 9 == int(table[0][0]) % 9 and given["args"] == [card]
		"why_sharp":              # "What a sharp player would do here."
			return move == sharp and given["args"] == []
	return false


## A reason that is not true for the position is not accepted.
func false_reasons(view: Dictionary, given: Dictionary) -> void:
	var moves := Rules.legal_in_view(view)
	var trump: int = view["trump"]
	var can := {}
	for move: Dictionary in moves:
		can[move["t"]] = true
	if can.has("defend"):
		expect(not AI.why_holds(view, {"move": {"t": "take"}, "why": "why_must_take", "args": []}), "\"nothing beats it\" is refused while a card beats it")
	if can.has("attack") and view["phase"] == "offer":
		for why: String in ["why_pass_nothing_fits"]:
			expect(not AI.why_holds(view, {"move": {"t": "pass"}, "why": why, "args": []}), "\"nothing fits\" is refused while a card fits")
	expect(not AI.why_holds(view, {"move": {"t": "attack", "c": 40}, "why": "why_low_lead", "args": [40]}), "a move that is not legal has no true reason")
	expect(not AI.why_holds(view, {"move": given["move"], "why": "why_no_such_reason", "args": []}), "an unknown reason is never true")
	for move: Dictionary in moves:
		if move != given["move"]:
			expect(not AI.why_holds(view, {"move": move, "why": "why_sharp", "args": []}), "another move is not the sharp player's")
			break
	for move: Dictionary in moves:
		if move["t"] != "attack":
			continue
		var card: int = move["c"]
		var args := [card]
		if card / 9 == trump:
			expect(not AI.why_holds(view, {"move": move, "why": "why_low_lead", "args": args}), "a trump is not \"your lowest card that is not a trump\"")
			if not AI.none_higher(view, card):
				expect(not AI.why_holds(view, {"move": move, "why": "why_none_higher", "args": [Rules.SUITS[card / 9]]}), "\"nobody has a higher card\" is refused while one is unseen")
		else:
			expect(not AI.why_holds(view, {"move": move, "why": "why_low_trump", "args": args}), "a plain card is not \"your lowest trump\"")
	for why: String in ["why_keep_trumps", "why_pass_keep"]:
		var holds := AI.why_holds(view, {"move": {"t": "pass"}, "why": why, "args": []})
		var trumps_only := true
		var any := false
		for move: Dictionary in moves:
			if move["t"] == "attack":
				any = true
				trumps_only = trumps_only and int(move["c"]) / 9 == trump
		if view["phase"] != "offer" or not any or (why == "why_keep_trumps" and not trumps_only):
			expect(not holds, "%s is refused when passing keeps no trump back" % why)
	var dearest: Dictionary = {}
	for move: Dictionary in moves:
		if move["t"] == "attack" and (dearest.is_empty() or worth(move["c"], trump) > worth(dearest["c"], trump)):
			dearest = move
	for move: Dictionary in moves:
		if move["t"] == "attack" and worth(move["c"], trump) < worth(dearest["c"], trump):
			for why: String in ["why_low_lead", "why_cheapest_rank"]:
				expect(not AI.why_holds(view, {"move": dearest, "why": why, "args": [dearest["c"]]}), "the dearest card is not the cheapest")
			return
