extends RefCounted
## Night Train Durak: the sharp player's counting when the deck is nearly gone. Static, pure and synchronous, and
## handed nothing but Rules.view(state, seat).
##
## The cards this seat has not seen are dealt at random to the other hands (a card everybody saw somebody pick up
## stays where it went) and to the deck, many times. In each such deal every candidate move is played, and the hand
## is then played out to its end by plain players of the steady kind. The move after which this seat was least
## often left as the fool is the answer; the steady move is kept unless another did clearly better. So the count
## of unseen cards, what was picked up, who is nearly out and what the defender can probably not beat all weigh
## in, without any rule written for each.
##
## A card is kept as a key: worth * 64 + card, so a sorted hand has its cheapest card first.

const Rules = preload("res://scripts/rules.gd")

const ATT := 0
const DEF := 1
const TR := 2
const TAKE := 3
const PASS := 4
const TRUMP_KEY := 576        # 9 * 64: every trump's key is at least this
## Steps of play (one card, one pass) all the playouts of one decision may take together.
const STEPS := 3600
const MIN_ROUNDS := 6
const MAX_ROUNDS := 40
const MAX_MOVES := 9
## Another move replaces the steady one when it left this seat the fool less often by this share of the deals.
const MARGIN := 0.12


## The move to play: `base` (the steady choice) or a move that did better in the playouts.
static func best(view: Dictionary, moves: Array, base: Dictionary, rng_seed: int, steps: int = STEPS) -> Dictionary:
	var n: int = view["players"]
	var me: int = view["seat"]
	var trump: int = view["trump"]
	var key: Array = []
	for c in Rules.DECK:
		key.append((Rules.rank_of(c) + (9 if Rules.suit_of(c) == trump else 0)) * 64 + c)
	var tried := _candidates(moves, base, key)
	if tried.size() < 2:
		return base
	# What this seat has not seen, and where it must be.
	var gone: Dictionary = {}
	for c: int in view["hand"]:
		gone[c] = true
	for c: int in view["discard"]:
		gone[c] = true
	var att: Array = []
	var dfn: Array = []
	for pair: Array in view["table"]:
		gone[int(pair[0])] = true
		gone[int(pair[1])] = true
		att.append(key[pair[0]])
		dfn.append(key[pair[1]] if int(pair[1]) >= 0 else -1)
	var deck: int = view["talon_count"]
	if deck > 0:
		gone[int(view["trump_card"])] = true
	var fixed: Array = []
	var need: Array = []
	var wanted := maxi(0, deck - 1)
	for p in n:
		var held: Array = []
		if p == me:
			for c: int in view["hand"]:
				held.append(key[c])
		else:
			for c: int in view["seen"][p]:
				held.append(key[c])
				gone[c] = true
		fixed.append(held)
		need.append(0 if p == me else int(view["counts"][p]) - held.size())
		wanted += need[p]
	var pool: Array = []
	for c in Rules.DECK:
		if not gone.has(c):
			pool.append(c)
	if pool.size() != wanted:
		return base
	var out := 0
	for p: int in view["out"]:
		out |= 1 << p
	var passed := 0
	for p: int in view["passed"]:
		passed |= 1 << p
	var phase: int = ["attack", "defend", "offer"].find(str(view["phase"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([rng_seed, view["hand"], view["table"], view["counts"], (view["discard"] as Array).size()])
	var budget := [steps]
	var lost: Array = []
	lost.resize(tried.size())
	lost.fill(0)
	var rounds := 0
	while rounds < MAX_ROUNDS and (rounds < MIN_ROUNDS or budget[0] > 0):
		rounds += 1
		for i in range(pool.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var held: int = pool[i]
			pool[i] = pool[j]
			pool[j] = held
		var at := 0
		var hands: Array = []
		for p in n:
			var hand: Array = (fixed[p] as Array).duplicate()
			for k in int(need[p]):
				hand.append(key[pool[at]])
				at += 1
			hand.sort()
			hands.append(hand)
		var talon: Array = []
		if deck > 0:
			talon.append(int(view["trump_card"]))
			talon.append_array(pool.slice(at))
		for i in tried.size():
			var copy: Array = []
			for hand: Array in hands:
				copy.append(hand.duplicate())
			var fool := _playout(n, view["opts"]["transfer"], view["opts"]["neighbours_only"], copy, talon.duplicate(),
					att.duplicate(), dfn.duplicate(), view["lead"], view["defender"], view["taking"], passed, view["limit"],
					phase, me, out, tried[i][1], key, budget)
			if fool == me:
				lost[i] += 1
	# The steady move is tried[0].
	var pick := 0
	for i in range(1, tried.size()):
		if int(lost[i]) < int(lost[pick]):
			pick = i
	if pick != 0 and int(lost[0]) - int(lost[pick]) < ceili(MARGIN * rounds):
		pick = 0
	return tried[pick][0]


## [[move, [kind, key, on]], ...]: the steady move first, then taking, passing and passing on, then the cards
## from the cheapest up, MAX_MOVES at most.
static func _candidates(moves: Array, base: Dictionary, key: Array) -> Array:
	var rest: Array = []
	var tried: Array = []
	for move: Dictionary in moves:
		var kind: int = ["attack", "defend", "transfer", "take", "pass"].find(str(move["t"]))
		var card: int = move.get("c", -1)
		var entry := [move, [kind, key[card] if card >= 0 else -1, int(move.get("on", -1))]]
		if Rules.same_move(move, base):
			tried.append(entry)
		else:
			rest.append(entry)
	if tried.is_empty():
		return []
	rest.sort_custom(func(a: Array, b: Array) -> bool:
		var ka: int = (a[1][1] if int(a[1][0]) < TAKE else -1) * 8 + int(a[1][0])
		var kb: int = (b[1][1] if int(b[1][0]) < TAKE else -1) * 8 + int(b[1][0])
		return ka < kb)
	tried.append_array(rest.slice(0, MAX_MOVES - 1))
	return tried


static func _next(seat: int, n: int, out: int) -> int:
	for k in range(1, n):
		var other := (seat + k) % n
		if (out >> other) & 1 == 0:
			return other
	return seat


## Plays the hand to its end from this moment: `forced` first, then everybody plays the plain way (the cheapest
## card that does the job). Returns the fool's seat, or -2 for a draw. The rules are those of rules.gd after the
## first bout; hands are sorted arrays of keys and are changed.
static func _playout(n: int, transfer: bool, near_only: bool, hands: Array, talon: Array, att: Array, dfn: Array,
		lead: int, defender: int, taking: bool, passed: int, limit: int, phase: int, turn: int, out: int,
		forced: Array, key: Array, budget: Array) -> int:
	var steps := 0
	while steps < 600:
		steps += 1
		var kind := PASS
		var card := -1
		var on := -1
		var seat := turn
		var hand: Array = hands[seat]
		if not forced.is_empty():
			kind = forced[0]
			card = forced[1]
			on = forced[2]
			forced = []
		elif phase == 0:
			kind = ATT
			card = hand[0]
		elif phase == 1:
			# The hardest unbeaten card first, each time the cheapest card that beats it.
			var open: Array = []
			for i in att.size():
				if int(dfn[i]) < 0:
					open.append(int(att[i]) * 8 + i)
			open.sort()
			var used := 0
			var cost := 0
			var can := true
			for j in range(open.size() - 1, -1, -1):
				var target: int = int(open[j]) >> 3
				var target_suit: int = (target & 63) / 9
				var found := -1
				for h in hand.size():
					if (used >> h) & 1 == 1:
						continue
					var k: int = hand[h]
					if (k > target and (k & 63) / 9 == target_suit) or (k >= TRUMP_KEY and target < TRUMP_KEY):
						found = h
						break
				if found < 0:
					can = false
					break
				used |= 1 << found
				if int(hand[found]) > cost:
					cost = hand[found]
				if card < 0:
					card = hand[found]
					on = int(open[j]) & 7
			var pass_card := -1
			if transfer and open.size() == att.size() and att.size() < 6:
				var target_seat := _next(seat, n, out)
				if target_seat != seat and (hands[target_seat] as Array).size() > att.size():
					var rank: int = (int(att[0]) & 63) % 9
					for k: int in hand:
						if (k & 63) % 9 == rank:
							pass_card = k
							break
			if not can:
				kind = TR if pass_card >= 0 else TAKE
			elif pass_card >= 0 and (pass_card >> 6) < maxi(cost >> 6, 9):
				kind = TR
			elif att.size() == 1 and int(att[0]) < TRUMP_KEY and (cost >> 6) >= 15 and talon.size() >= 2:
				kind = TAKE
			else:
				kind = DEF
			if kind == TR:
				card = pass_card
		else:
			var ranks := 0
			for k: int in att:
				ranks |= 1 << ((k & 63) % 9)
			for k: int in dfn:
				if k >= 0:
					ranks |= 1 << ((k & 63) % 9)
			for k: int in hand:
				if (ranks >> ((k & 63) % 9)) & 1 == 1:
					var give: bool
					if k >= TRUMP_KEY:
						give = talon.is_empty() and hand.size() <= 2
					elif talon.is_empty():
						give = true
					else:
						give = (k >> 6) <= (4 if taking else 5)
					if give:
						kind = ATT
						card = k
					break
		var ends := false
		match kind:
			ATT:
				hand.erase(card)
				att.append(card)
				dfn.append(-1)
				passed = 0
				if talon.is_empty() and hand.is_empty():
					out |= 1 << seat
				if taking:
					ends = true
				else:
					phase = 1
					turn = defender
			DEF:
				hand.erase(card)
				dfn[on] = card
				if not dfn.has(-1):
					passed = 0
					ends = true
			TR:
				var target_seat := _next(seat, n, out)
				hand.erase(card)
				att.append(card)
				dfn.append(-1)
				lead = seat
				defender = target_seat
				limit = mini(6, (hands[target_seat] as Array).size())
				passed = 0
				turn = target_seat
				phase = 1
				if talon.is_empty() and hand.is_empty():
					out |= 1 << seat
			TAKE:
				taking = true
				passed = 0
				ends = true
			_:
				passed |= 1 << seat
				ends = true
		if not ends:
			continue
		var theirs: Array = hands[defender]
		if att.size() < limit and dfn.count(-1) < theirs.size():
			# Who is asked next: the leading attacker, then clockwise from the defender's left.
			var near_a := -1
			var near_b := -1
			if near_only:
				for k in range(1, n):
					if near_a < 0 and not (hands[(defender + k) % n] as Array).is_empty():
						near_a = (defender + k) % n
					if near_b < 0 and not (hands[(defender - k + n) % n] as Array).is_empty():
						near_b = (defender - k + n) % n
			var asked := -1
			for k in n:
				var other := lead if k == 0 else (defender + k) % n
				if (k > 0 and other == lead) or other == defender or (passed >> other) & 1 == 1:
					continue
				if (hands[other] as Array).is_empty() or (near_only and other != near_a and other != near_b):
					continue
				asked = other
				break
			if asked >= 0:
				phase = 2
				turn = asked
				continue
		# The bout ends.
		if taking:
			for k: int in att:
				theirs.append(k)
			for k: int in dfn:
				if k >= 0:
					theirs.append(k)
			theirs.sort()
		var taken := taking
		att = []
		dfn = []
		taking = false
		passed = 0
		if not talon.is_empty():
			for k in n + 1:
				var other := defender if k == n else (lead + k) % n
				if k < n and other == defender:
					continue
				var drawn: Array = hands[other]
				if drawn.size() < 6:
					while drawn.size() < 6 and not talon.is_empty():
						drawn.append(key[talon.pop_back()])
					drawn.sort()
		var left := 0
		var last := -2
		for other in n:
			if talon.is_empty() and (hands[other] as Array).is_empty():
				out |= 1 << other
			if (out >> other) & 1 == 0:
				left += 1
				last = other
		if left < 2:
			budget[0] -= steps
			return last if left == 1 else -2
		lead = _next(defender, n, out) if taken or (out >> defender) & 1 == 1 else defender
		defender = _next(lead, n, out)
		limit = mini(6, (hands[defender] as Array).size())
		phase = 0
		turn = lead
	budget[0] -= steps
	return -2
