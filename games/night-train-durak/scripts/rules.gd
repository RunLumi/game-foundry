extends RefCounted
## Night Train Durak: the rules (DESIGN "Rules as built"). Static, pure and deterministic: the only randomness is the
## shuffle from the seed. A state is a plain JSON-safe Dictionary; a loaded save must pass valid() and then go through
## normalised() before it is played (JSON turns every number into a float).
##
## Seats run clockwise with rising numbers: the player after seat s is (s + 1) % players, the player on its right is
## (s - 1). A card is 0..35: suit = card / 9, rank = card % 9 (six to ace).

const RANKS := ["6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const SUITS := ["clubs", "diamonds", "hearts", "spades"]
const PHASES := ["attack", "defend", "offer", "over"]
const DECK := 36
const FULL_HAND := 6
const MAX_WHOLE := 9007199254740992.0
const INT_KEYS := ["v", "seed", "players", "trump", "trump_card", "lead", "defender", "limit", "bout", "turn", "fool"]
const LIST_KEYS := ["deck_order", "talon", "discard", "passed", "out"]
const NESTED_KEYS := ["hands", "seen", "table"]
const OPT_KEYS := ["transfer", "neighbours_only", "first_five"]


# ---------------------------------------------------------------- cards

static func suit_of(card: int) -> int:
	@warning_ignore("integer_division")
	return card / 9


static func rank_of(card: int) -> int:
	return card % 9


static func beats(card: int, other: int, trump: int) -> bool:
	if suit_of(card) == suit_of(other):
		return rank_of(card) > rank_of(other)
	return suit_of(card) == trump


static func card_name_key(card: int) -> Array:
	return [RANKS[rank_of(card)], SUITS[suit_of(card)]]


static func sort_hand(hand: Array, trump: int) -> Array:
	var sorted: Array = hand.duplicate()
	sorted.sort_custom(func(a: int, b: int) -> bool: return _sort_key(a, trump) < _sort_key(b, trump))
	return sorted


static func _sort_key(card: int, trump: int) -> int:
	var suit := suit_of(card)
	return (4 if suit == trump else suit) * 9 + rank_of(card)


# ---------------------------------------------------------------- the deal

## All 36 cards in the order they leave the shuffled deck: card i goes to seat i % players for the first
## 6 * players cards, the next one is turned up as trump, the rest are drawn in order.
static func deck_of(seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var deck: Array = range(DECK)
	for i in range(DECK - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var held: int = deck[i]
		deck[i] = deck[j]
		deck[j] = held
	return deck


## The deck after the deal: talon[0] is the trump card (drawn last), the back of the array is drawn first.
static func talon_of(deck: Array, players: int) -> Array:
	var talon: Array = [deck[FULL_HAND * players]]
	for i in range(DECK - 1, FULL_HAND * players, -1):
		talon.append(deck[i])
	return talon


## The hand has no dealer in its state; the seed names one, so "the player after the dealer" is reproducible.
static func dealer_of(players: int, seed_value: int) -> int:
	return posmod(seed_value, players)


static func clean_opts(opts: Dictionary) -> Dictionary:
	return {
		"transfer": opts.get("transfer", false) == true,
		"neighbours_only": opts.get("neighbours_only", false) == true,
		"first_five": opts.get("first_five", true) != false,
	}


## Seat holding the lowest trump, or -1 when nobody holds one.
static func lowest_trump_holder(hands: Array, trump: int) -> int:
	var best := 99
	var holder := -1
	for seat in hands.size():
		for card: int in hands[seat]:
			if suit_of(card) == trump and rank_of(card) < best:
				best = rank_of(card)
				holder = seat
	return holder


static func new_hand(players: int, seed_value: int, opts: Dictionary, first_attacker: int = -1, fool_before: int = -1) -> Dictionary:
	var n := clampi(players, 2, 4)
	var deck := deck_of(seed_value)
	var hands: Array = []
	var seen: Array = []
	for seat in n:
		hands.append([])
		seen.append([])
	for i in FULL_HAND * n:
		(hands[i % n] as Array).append(deck[i])
	var talon := talon_of(deck, n)
	var trump_card: int = talon[0]
	var state := {
		"v": 1, "seed": seed_value, "players": n, "opts": clean_opts(opts), "deck_order": deck, "hands": hands,
		"talon": talon, "trump": suit_of(trump_card), "trump_card": trump_card, "lead": 0, "defender": 1, "table": [],
		"discard": [], "taking": false, "passed": [], "limit": FULL_HAND, "bout": 0, "turn": 0, "phase": "attack",
		"out": [], "fool": -1, "epaulettes": false, "seen": seen, "last_bout": {},
	}
	_begin(state, _first_lead(state, first_attacker, fool_before))
	return state


static func _first_lead(state: Dictionary, first_attacker: int, fool_before: int) -> int:
	var n: int = state["players"]
	if first_attacker >= 0 and first_attacker < n:
		return first_attacker
	if fool_before >= 0 and fool_before < n:
		return posmod(fool_before - 1, n)
	var holder := lowest_trump_holder(state["hands"], state["trump"])
	if holder >= 0:
		return holder
	return (dealer_of(n, state["seed"]) + 1) % n


# ---------------------------------------------------------------- what may be played

static func legal(state: Dictionary) -> Array:
	if str(state.get("phase", "over")) == "over":
		return []
	return _moves(_light_view(state, state["turn"]))


static func legal_in_view(seat_view: Dictionary) -> Array:
	if int(seat_view["turn"]) != int(seat_view["seat"]):
		return []
	return _moves(seat_view)


static func is_legal(state: Dictionary, move: Dictionary) -> bool:
	for candidate: Dictionary in legal(state):
		if same_move(candidate, move):
			return true
	return false


static func same_move(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("t", "")) == str(b.get("t", "")) and _num(a, "c") == _num(b, "c") and _num(a, "on") == _num(b, "on")


static func _num(move: Dictionary, key: String) -> int:
	var x: Variant = move.get(key, -1)
	if _whole(x):
		return int(x)
	return -9


static func _moves(v: Dictionary) -> Array:
	var phase: String = v["phase"]
	var hand: Array = v["hand"]
	var table: Array = v["table"]
	var moves: Array = []
	if phase == "attack":
		for card: int in hand:
			moves.append({"t": "attack", "c": card})
	elif phase == "defend":
		moves = _defences(hand, table, v["trump"])
		moves.append_array(_transfers(v))
		moves.append({"t": "take"})
	elif phase == "offer":
		var counts: Array = v["counts"]
		if _may_add(table, v["limit"], counts[v["defender"]]):
			for card: int in hand:
				if _fits(card, table):
					moves.append({"t": "attack", "c": card})
		moves.append({"t": "pass"})
	return moves


static func _defences(hand: Array, table: Array, trump: int) -> Array:
	var moves: Array = []
	for i in table.size():
		var pair: Array = table[i]
		if int(pair[1]) >= 0:
			continue
		for card: int in hand:
			if beats(card, pair[0], trump):
				moves.append({"t": "defend", "c": card, "on": i})
	return moves


## Transfer: nothing beaten yet, a card of the same rank, at most as many attack cards as a bout may have, and the
## next player holds at least as many cards as will then lie on the table.
static func _transfers(v: Dictionary) -> Array:
	var opts: Dictionary = v["opts"]
	var table: Array = v["table"]
	if not opts["transfer"] or table.is_empty() or unbeaten(table) != table.size():
		return []
	var seat: int = v["seat"]
	var target := _next_seat(seat, v["players"], v["out"])
	var counts: Array = v["counts"]
	var lying := table.size() + 1
	if target == seat or lying > cap_of(opts, v["bout"]) or int(counts[target]) < lying:
		return []
	var moves: Array = []
	var rank := rank_of(table[0][0])
	for card: int in v["hand"]:
		if rank_of(card) == rank:
			moves.append({"t": "transfer", "c": card})
	return moves


static func unbeaten(table: Array) -> int:
	var count := 0
	for pair: Array in table:
		if int(pair[1]) < 0:
			count += 1
	return count


static func _fits(card: int, table: Array) -> bool:
	for pair: Array in table:
		for lying: int in pair:
			if lying >= 0 and rank_of(lying) == rank_of(card):
				return true
	return false


## One more attack card may come: below the limit, and never more unbeaten cards than the defender holds.
static func _may_add(table: Array, limit: int, defender_cards: int) -> bool:
	return table.size() < limit and unbeaten(table) < defender_cards


static func cap_of(opts: Dictionary, bout: int) -> int:
	return 5 if bout == 0 and opts["first_five"] else 6


# ---------------------------------------------------------------- what a seat may know

static func view(state: Dictionary, seat: int) -> Dictionary:
	return _light_view(state, seat).duplicate(true)


## The same keys as view(), sharing the state's arrays (internal: never handed out).
static func _light_view(state: Dictionary, seat: int) -> Dictionary:
	var hands: Array = state["hands"]
	var talon: Array = state["talon"]
	var counts: Array = []
	for hand: Array in hands:
		counts.append(hand.size())
	return {
		"seat": seat, "players": state["players"], "opts": state["opts"], "hand": hands[seat], "counts": counts,
		"table": state["table"], "discard": state["discard"], "trump": state["trump"],
		"trump_card": -1 if talon.is_empty() else int(state["trump_card"]), "talon_count": talon.size(),
		"lead": state["lead"], "defender": state["defender"], "taking": state["taking"], "passed": state["passed"],
		"limit": state["limit"], "bout": state["bout"], "turn": state["turn"], "phase": state["phase"],
		"out": state["out"], "seen": state["seen"],
	}


# ---------------------------------------------------------------- playing a move

static func play(state: Dictionary, move: Dictionary) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	if not is_legal(state, move):
		return s
	var card := _num(move, "c")
	match str(move["t"]):
		"attack":
			_attack(s, card)
		"defend":
			_defend(s, card, _num(move, "on"))
		"transfer":
			_transfer(s, card)
		"take":
			s["taking"] = true
			s["passed"] = []
			_offer_or_end(s)
		"pass":
			(s["passed"] as Array).append(s["turn"])
			_offer_or_end(s)
	return s


static func _attack(s: Dictionary, card: int) -> void:
	var seat: int = s["turn"]
	_leave_hand(s, seat, card)
	(s["table"] as Array).append([card, -1])
	s["passed"] = []
	_mark_out(s, seat)
	if s["taking"]:
		_offer_or_end(s)
	else:
		s["phase"] = "defend"
		s["turn"] = s["defender"]


static func _defend(s: Dictionary, card: int, on: int) -> void:
	_leave_hand(s, s["defender"], card)
	s["table"][on][1] = card
	if unbeaten(s["table"]) == 0:
		s["passed"] = []
		_offer_or_end(s)


static func _transfer(s: Dictionary, card: int) -> void:
	var seat: int = s["defender"]
	var target := _next_in(s, seat)
	_leave_hand(s, seat, card)
	(s["table"] as Array).append([card, -1])
	s["lead"] = seat
	s["defender"] = target
	s["limit"] = _limit(s)
	s["passed"] = []
	s["turn"] = target
	_mark_out(s, seat)


static func _leave_hand(s: Dictionary, seat: int, card: int) -> void:
	(s["hands"][seat] as Array).erase(card)
	(s["seen"][seat] as Array).erase(card)


## The next thrower is asked, or the bout ends when nobody is left to ask or nothing more may be added.
static func _offer_or_end(s: Dictionary) -> void:
	var defender_hand: Array = s["hands"][s["defender"]]
	if _may_add(s["table"], s["limit"], defender_hand.size()):
		var next := _next_thrower(s)
		if next >= 0:
			s["phase"] = "offer"
			s["turn"] = next
			return
	_end_bout(s)


## Who may throw in, in order: the leading attacker, then clockwise from the defender's left. Only players holding
## cards; with "only neighbours" only the nearest card holder on each side of the defender.
static func throwers(s: Dictionary) -> Array:
	var n: int = s["players"]
	var defender: int = s["defender"]
	var hands: Array = s["hands"]
	var order: Array = [s["lead"]]
	for k in range(1, n):
		var seat := (defender + k) % n
		if seat != int(s["lead"]):
			order.append(seat)
	var near := _neighbours(hands, defender)
	var list: Array = []
	for seat: int in order:
		if seat == defender or (hands[seat] as Array).is_empty():
			continue
		if s["opts"]["neighbours_only"] and not near.has(seat):
			continue
		list.append(seat)
	return list


static func _neighbours(hands: Array, defender: int) -> Array:
	var n := hands.size()
	var near: Array = []
	for step: int in [1, -1]:
		for k in range(1, n):
			var seat := posmod(defender + step * k, n)
			if not (hands[seat] as Array).is_empty():
				near.append(seat)
				break
	return near


static func _next_thrower(s: Dictionary) -> int:
	var passed: Array = s["passed"]
	for seat: int in throwers(s):
		if not passed.has(seat):
			return seat
	return -1


# ---------------------------------------------------------------- the end of a bout

static func _end_bout(s: Dictionary) -> void:
	var table: Array = s["table"]
	var defender: int = s["defender"]
	var taken: bool = s["taking"]
	s["last_bout"] = {"table": table.duplicate(true), "taken": taken, "defender": defender}
	var pile: Array = s["hands"][defender] if taken else s["discard"]
	for pair: Array in table:
		for card: int in pair:
			if card >= 0:
				pile.append(card)
				if taken:
					(s["seen"][defender] as Array).append(card)
	s["table"] = []
	s["taking"] = false
	s["passed"] = []
	var order := draw_order(s)
	for seat: int in order:
		_draw(s, seat)
	for seat: int in order:
		_mark_out(s, seat)
	_next_bout(s, taken)


## Drawing: the attacker who led the bout first, then the others clockwise, the defender last.
static func draw_order(s: Dictionary) -> Array:
	var n: int = s["players"]
	var lead: int = s["lead"]
	var defender: int = s["defender"]
	var order: Array = []
	for k in n:
		var seat := (lead + k) % n
		if seat != defender:
			order.append(seat)
	order.append(defender)
	return order


static func _draw(s: Dictionary, seat: int) -> void:
	var hand: Array = s["hands"][seat]
	var talon: Array = s["talon"]
	while hand.size() < FULL_HAND and not talon.is_empty():
		hand.append(talon.pop_back())


## When the deck is gone, a player without cards is out of the hand.
static func _mark_out(s: Dictionary, seat: int) -> void:
	var out: Array = s["out"]
	if (s["talon"] as Array).is_empty() and (s["hands"][seat] as Array).is_empty() and not out.has(seat):
		out.append(seat)


static func _next_bout(s: Dictionary, taken: bool) -> void:
	var n: int = s["players"]
	var out: Array = s["out"]
	var defender: int = s["defender"]
	if n - out.size() < 2:
		_finish(s)
		return
	s["bout"] = int(s["bout"]) + 1
	_begin(s, _next_in(s, defender) if taken or out.has(defender) else defender)


static func _begin(s: Dictionary, lead: int) -> void:
	s["lead"] = lead
	s["defender"] = _next_in(s, lead)
	s["table"] = []
	s["taking"] = false
	s["passed"] = []
	s["limit"] = _limit(s)
	s["phase"] = "attack"
	s["turn"] = lead


static func _finish(s: Dictionary) -> void:
	var fool := -2
	for seat in int(s["players"]):
		if not (s["hands"][seat] as Array).is_empty():
			fool = seat
	s["phase"] = "over"
	s["turn"] = -1
	s["fool"] = fool
	s["epaulettes"] = _epaulettes(s)


## The fool was the defender of the last bout and its last two attack cards were sixes.
static func _epaulettes(s: Dictionary) -> bool:
	var last: Dictionary = s["last_bout"]
	if int(s["fool"]) < 0 or last.is_empty() or int(last["defender"]) != int(s["fool"]):
		return false
	var table: Array = last["table"]
	var k := table.size()
	return k >= 2 and rank_of(table[k - 1][0]) == 0 and rank_of(table[k - 2][0]) == 0


static func _limit(s: Dictionary) -> int:
	var hand: Array = s["hands"][s["defender"]]
	return mini(cap_of(s["opts"], s["bout"]), hand.size())


static func _next_in(s: Dictionary, seat: int) -> int:
	return _next_seat(seat, s["players"], s["out"])


## The next seat clockwise that is not out; the seat itself when it is alone.
static func _next_seat(seat: int, players: int, out: Array) -> int:
	for k in range(1, players):
		var other := (seat + k) % players
		if not out.has(other):
			return other
	return seat


# ---------------------------------------------------------------- checking a loaded save

static func valid(state: Variant) -> bool:
	if not _shape_ok(state):
		return false
	var s := normalised(state)
	if not (_deal_ok(s) and _cards_ok(s) and _seats_ok(s) and _table_ok(s)):
		return false
	return _over_ok(s) if s["phase"] == "over" else _playing_ok(s)


## The same state with every whole float turned into an int (deep copy). {} for anything that is not a Dictionary.
static func normalised(state: Variant) -> Dictionary:
	if typeof(state) != TYPE_DICTIONARY:
		return {}
	return _norm(state)


static func _norm(x: Variant) -> Variant:
	match typeof(x):
		TYPE_FLOAT:
			if _whole(x):
				return int(x)
			return x
		TYPE_ARRAY:
			var list: Array = []
			for item: Variant in x:
				list.append(_norm(item))
			return list
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			for key: Variant in x:
				d[key] = _norm(x[key])
			return d
	return x


static func _whole(x: Variant) -> bool:
	if typeof(x) == TYPE_INT:
		return true
	if typeof(x) != TYPE_FLOAT:
		return false
	var f: float = x
	return is_finite(f) and f == floorf(f) and absf(f) <= MAX_WHOLE


static func _int_list(x: Variant) -> bool:
	if typeof(x) != TYPE_ARRAY:
		return false
	for item: Variant in x:
		if not _whole(item):
			return false
	return true


static func _nested(x: Variant) -> bool:
	if typeof(x) != TYPE_ARRAY:
		return false
	for item: Variant in x:
		if not _int_list(item):
			return false
	return true


static func _shape_ok(state: Variant) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = state
	for key: String in INT_KEYS:
		if not _whole(d.get(key)):
			return false
	for key: String in LIST_KEYS:
		if not _int_list(d.get(key)):
			return false
	for key: String in NESTED_KEYS:
		if not _nested(d.get(key)):
			return false
	if typeof(d.get("taking")) != TYPE_BOOL or typeof(d.get("epaulettes")) != TYPE_BOOL:
		return false
	if typeof(d.get("phase")) != TYPE_STRING or not PHASES.has(d["phase"]):
		return false
	return _opts_ok(d.get("opts")) and _last_ok(d.get("last_bout"))


static func _opts_ok(x: Variant) -> bool:
	if typeof(x) != TYPE_DICTIONARY:
		return false
	for key: String in OPT_KEYS:
		if typeof(x.get(key)) != TYPE_BOOL:
			return false
	return true


static func _last_ok(x: Variant) -> bool:
	if typeof(x) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = x
	if d.is_empty():
		return true
	return _nested(d.get("table")) and typeof(d.get("taken")) == TYPE_BOOL and _whole(d.get("defender"))


static func _is_card(x: int) -> bool:
	return x >= 0 and x < DECK


## The deck is the one the seed shuffles, and what is left of it is its undrawn end.
static func _deal_ok(s: Dictionary) -> bool:
	var n: int = s["players"]
	if int(s["v"]) != 1 or n < 2 or n > 4:
		return false
	var deck := deck_of(s["seed"])
	if s["deck_order"] != deck:
		return false
	var full := talon_of(deck, n)
	var talon: Array = s["talon"]
	if talon.size() > full.size() or talon != full.slice(0, talon.size()):
		return false
	return int(s["trump_card"]) == int(full[0]) and int(s["trump"]) == suit_of(full[0])


## Every one of the 36 cards lies in exactly one place; "seen" cards are in the hand they were seen going to.
static func _cards_ok(s: Dictionary) -> bool:
	var n: int = s["players"]
	var hands: Array = s["hands"]
	var seen: Array = s["seen"]
	if hands.size() != n or seen.size() != n:
		return false
	var all: Array = (s["talon"] as Array) + (s["discard"] as Array)
	for seat in n:
		all.append_array(hands[seat])
		var known: Array = seen[seat]
		for card: int in known:
			if not (hands[seat] as Array).has(card) or known.count(card) != 1:
				return false
	for pair: Array in s["table"]:
		if pair.size() != 2:
			return false
		all.append(pair[0])
		if int(pair[1]) != -1:
			all.append(pair[1])
	all.sort()
	return all == range(DECK)


static func _seat_list(list: Array, n: int) -> bool:
	for seat: int in list:
		if seat < 0 or seat >= n or list.count(seat) != 1:
			return false
	return true


static func _seats_ok(s: Dictionary) -> bool:
	var n: int = s["players"]
	var lead: int = s["lead"]
	var defender: int = s["defender"]
	if lead < 0 or lead >= n or defender < 0 or defender >= n or lead == defender:
		return false
	if not _seat_list(s["passed"], n) or not _seat_list(s["out"], n) or (s["passed"] as Array).has(defender):
		return false
	var limit: int = s["limit"]
	var bout: int = s["bout"]
	if bout < 0 or limit < 1 or limit > cap_of(s["opts"], bout):
		return false
	var fool: int = s["fool"]
	if fool < -2 or fool >= n:
		return false
	var last: Dictionary = s["last_bout"]
	if last.is_empty():
		return true
	var last_defender: int = last["defender"]
	if last_defender < 0 or last_defender >= n or (last["table"] as Array).is_empty():
		return false
	for pair: Array in last["table"]:
		if pair.size() != 2 or not _is_card(pair[0]) or int(pair[1]) < -1 or int(pair[1]) >= DECK:
			return false
	return true


## The table: no more attack cards than the limit, every defence card beats its attack card, every later attack
## card has a rank that lay on the table before it.
static func _table_ok(s: Dictionary) -> bool:
	var table: Array = s["table"]
	if table.size() > int(s["limit"]):
		return false
	for i in table.size():
		var attack: int = table[i][0]
		var defence: int = table[i][1]
		if not _is_card(attack) or defence < -1 or defence >= DECK:
			return false
		if defence >= 0 and not beats(defence, attack, s["trump"]):
			return false
		if i > 0 and not _fits(attack, table.slice(0, i)):
			return false
	return true


static func _playing_ok(s: Dictionary) -> bool:
	var n: int = s["players"]
	var hands: Array = s["hands"]
	var turn: int = s["turn"]
	var defender_hand: Array = hands[s["defender"]]
	var talon_empty: bool = (s["talon"] as Array).is_empty()
	if turn < 0 or turn >= n or int(s["fool"]) != -1 or s["epaulettes"]:
		return false
	for seat in n:
		if (s["out"] as Array).has(seat) != (talon_empty and (hands[seat] as Array).is_empty()):
			return false
	if defender_hand.is_empty() or unbeaten(s["table"]) > defender_hand.size():
		return false
	if (int(s["bout"]) == 0) != (s["last_bout"] as Dictionary).is_empty():
		return false
	if int(s["bout"]) == 0 and not (s["discard"] as Array).is_empty():
		return false
	match str(s["phase"]):
		"attack":
			return _attack_ok(s)
		"defend":
			return _defend_ok(s)
	return _offer_ok(s)


static func _attack_ok(s: Dictionary) -> bool:
	var hands: Array = s["hands"]
	var lead: int = s["lead"]
	if not (s["table"] as Array).is_empty() or s["taking"] or not (s["passed"] as Array).is_empty():
		return false
	if int(s["turn"]) != lead or (hands[lead] as Array).is_empty():
		return false
	if int(s["defender"]) != _next_in(s, lead) or int(s["limit"]) != _limit(s):
		return false
	if not (s["talon"] as Array).is_empty():
		for hand: Array in hands:
			if hand.size() < FULL_HAND:
				return false
	return true


static func _defend_ok(s: Dictionary) -> bool:
	if s["taking"] or not (s["passed"] as Array).is_empty() or int(s["turn"]) != int(s["defender"]):
		return false
	return unbeaten(s["table"]) > 0


static func _offer_ok(s: Dictionary) -> bool:
	var table: Array = s["table"]
	var defender_hand: Array = s["hands"][s["defender"]]
	if table.is_empty() or bool(s["taking"]) != (unbeaten(table) > 0):
		return false
	if not _may_add(table, s["limit"], defender_hand.size()):
		return false
	return int(s["turn"]) == _next_thrower(s)


static func _over_ok(s: Dictionary) -> bool:
	var n: int = s["players"]
	var fool: int = s["fool"]
	var out: Array = s["out"]
	if int(s["turn"]) != -1 or fool == -1 or s["taking"] or (s["last_bout"] as Dictionary).is_empty():
		return false
	if not ((s["talon"] as Array).is_empty() and (s["table"] as Array).is_empty() and (s["passed"] as Array).is_empty()):
		return false
	for seat in n:
		var holds: bool = not (s["hands"][seat] as Array).is_empty()
		if holds != (seat == fool) or out.has(seat) == holds:
			return false
	return bool(s["epaulettes"]) == _epaulettes(s)
