extends RefCounted
## Night Train Durak: the other players and the hint. Static, pure and synchronous. Everything here is handed
## Rules.view(state, seat) and nothing else: its own hand, the counts, the table, the discard pile, the trump card,
## the size of the deck and the cards everybody saw somebody pick up.
##
## Gentle plays the lowest card that is legal. Steady values its cards. Sharp is steady plus counting: in a
## two-player hand with at most the trump card left in the deck it knows the other hand and searches the endgame;
## where that search gives nothing, and always with three or four players, it plays the hand out in its head
## once the deck is gone (rollout.gd) and keeps the steady move unless another did clearly better.

const Rules = preload("res://scripts/rules.gd")
const Rollout = preload("res://scripts/rollout.gd")

const GENTLE := 0
const STEADY := 1
const SHARP := 2

## Positions the sharp endgame search may look at before it gives up and plays like steady.
const BUDGET := 6000
## The search is tried only when this many cards or fewer are still in play (both hands, table, last deck card).
const SEARCH_CARDS := 14
const MAX_DEPTH := 160
const ABORT := 99
## While the deck lasts, steady throws in nothing above this rank (jack) and gives a taker nothing above the ten.
const THROW_RANK := 5
const GIVE_RANK := 4
## Steady takes a one-card bout instead of beating it with the queen of trumps or higher, while the deck has this many.
const HIGH_TRUMP := 15
const TAKE_DECK := 2
## Sharp leads a card the defender is known not to beat when it is worth at most this much more than its lowest.
const COUNTED_REACH := 3
## Sharp plays the hand out in its head (rollout.gd) with this many players or more, once the deck is this small.
const ROLL_PLAYERS := 2
const ROLL_DECK := 0
## Passing keeps a card of this rank (jack) or higher: "Better to keep what you hold."
const KEEP_RANK := 5
## Every reason the hint can give; why_holds() checks the whole sentence of each (Words.WHY) against the view.
const CHECKABLE := ["why_lowest_beats", "why_none_higher", "why_cheapest_rank", "why_must_take", "why_pass_nothing_fits",
	"why_transfer", "why_low_lead", "why_low_trump", "why_pair", "why_cannot_beat", "why_take_not_all", "why_take_cheap",
	"why_keep_trumps", "why_pass_keep", "why_sharp"]
## The reasons tried for each kind of move, in this order ("add" is an attack card thrown in).
const REASONS := {
	"attack": ["why_low_lead", "why_none_higher", "why_cannot_beat", "why_pair", "why_low_trump"],
	"add": ["why_cheapest_rank", "why_none_higher", "why_cannot_beat"],
	"defend": ["why_lowest_beats"],
	"transfer": ["why_transfer"],
	"take": ["why_must_take", "why_take_not_all", "why_take_cheap"],
	"pass": ["why_pass_nothing_fits", "why_keep_trumps", "why_pass_keep"],
}

# Places in the search context array.
const X_LEFT := 0
const X_N := 1
const X_MEMO := 2
const X_BEAT := 3
const X_SAME := 4
const X_TRANSFER := 5
const X_ROOT := 6


static func choose(view: Dictionary, level: int, rng_seed: int) -> Dictionary:
	var moves := Rules.legal_in_view(view)
	if moves.is_empty():
		return {}
	if moves.size() == 1:
		return moves[0]
	var pick: Dictionary
	if level <= GENTLE:
		pick = _gentle(view, moves, rng_seed)
	elif level == STEADY:
		pick = _steady(view, moves, rng_seed)
	else:
		pick = _sharp(view, moves, rng_seed)
	for move: Dictionary in moves:
		if Rules.same_move(move, pick):
			return move
	return moves[0]


## What a card is worth keeping: its rank, and nine more for a trump.
static func worth(card: int, trump: int) -> int:
	return Rules.rank_of(card) + (9 if Rules.suit_of(card) == trump else 0)


# ---------------------------------------------------------------- gentle

static func _gentle(view: Dictionary, moves: Array, rng_seed: int) -> Dictionary:
	var trump: int = view["trump"]
	var best: Dictionary = moves.back()
	var best_key := 1 << 30
	for move: Dictionary in moves:
		if not move.has("c"):
			continue
		var card: int = move["c"]
		var suit := Rules.suit_of(card)
		var key := Rules.rank_of(card) * 64 + (32 if suit == trump else 0) + (16 if move["t"] == "transfer" else 0)
		key += (suit + rng_seed) & 3
		if key < best_key:
			best_key = key
			best = move
	return best


# ---------------------------------------------------------------- steady

static func _steady(view: Dictionary, moves: Array, rng_seed: int) -> Dictionary:
	match str(view["phase"]):
		"attack":
			return _lead(view, rng_seed)
		"defend":
			return _answer(view, moves)
	return _throw(view, moves)


## Lead the card worth least; a card with a partner of its rank goes a little earlier, so the partner can follow.
static func _lead(view: Dictionary, rng_seed: int) -> Dictionary:
	var hand: Array = view["hand"]
	var trump: int = view["trump"]
	var best := -1
	var best_key := 1 << 30
	for card: int in hand:
		var key := worth(card, trump) * 10
		if Rules.suit_of(card) != trump and _partners(hand, card, trump) > 0:
			key -= 12
		key = key * 4 + ((Rules.suit_of(card) + rng_seed) & 3)
		if key < best_key:
			best_key = key
			best = card
	return {"t": "attack", "c": best}


static func _partners(hand: Array, card: int, trump: int) -> int:
	var count := 0
	for other: int in hand:
		if other != card and Rules.rank_of(other) == Rules.rank_of(card) and Rules.suit_of(other) != trump:
			count += 1
	return count


static func _answer(view: Dictionary, moves: Array) -> Dictionary:
	var trump: int = view["trump"]
	var table: Array = view["table"]
	var plan := _plan(view["hand"], table, trump)
	var pass_on := _best_transfer(moves, trump)
	if plan.is_empty():
		return pass_on if not pass_on.is_empty() else {"t": "take"}
	var cost := 0
	for step: Array in plan:
		cost = maxi(cost, worth(step[1], trump))
	if not pass_on.is_empty() and worth(pass_on["c"], trump) < maxi(cost, 9):
		return pass_on
	var cheap: bool = table.size() == 1 and Rules.suit_of(table[0][0]) != trump
	if cheap and cost >= HIGH_TRUMP and int(view["talon_count"]) >= TAKE_DECK:
		return {"t": "take"}
	return {"t": "defend", "c": plan[0][1], "on": plan[0][0]}


## One card for every unbeaten card, the hardest first, each time the cheapest that beats it: [[on, card], ...].
## When that greedy choice runs out of cards, any full defence there is; [] when the table cannot be beaten.
static func _plan(hand: Array, table: Array, trump: int) -> Array:
	var open: Array = []
	for i in table.size():
		if int(table[i][1]) < 0:
			open.append(i)
	open.sort_custom(func(a: int, b: int) -> bool: return worth(table[a][0], trump) > worth(table[b][0], trump))
	var used: Array = []
	var plan: Array = []
	for on: int in open:
		var card := _cheapest_beater(hand, table[on][0], trump, used)
		if card < 0:
			plan = []
			break
		used.append(card)
		plan.append([on, card])
	if plan.is_empty() and not open.is_empty():
		var targets: Array = []
		for on: int in open:
			targets.append(int(table[on][0]))
		var cards := _matched(hand, targets, trump)
		for i in cards.size():
			plan.append([open[i], cards[i]])
	return plan


static func _cheapest_beater(hand: Array, target: int, trump: int, used: Array) -> int:
	var best := -1
	for card: int in hand:
		if used.has(card) or not Rules.beats(card, target, trump):
			continue
		if best < 0 or worth(card, trump) < worth(best, trump):
			best = card
	return best


static func _best_transfer(moves: Array, trump: int) -> Dictionary:
	var best: Dictionary = {}
	for move: Dictionary in moves:
		if move["t"] == "transfer" and (best.is_empty() or worth(move["c"], trump) < worth(best["c"], trump)):
			best = move
	return best


## Throwing in: the cheapest card that fits, unless it is worth keeping.
static func _throw(view: Dictionary, moves: Array) -> Dictionary:
	var trump: int = view["trump"]
	var hand: Array = view["hand"]
	var card := -1
	for move: Dictionary in moves:
		if move["t"] == "attack" and (card < 0 or worth(move["c"], trump) < worth(card, trump)):
			card = move["c"]
	if card < 0:
		return {"t": "pass"}
	var deck_gone: bool = int(view["talon_count"]) == 0
	var give: bool
	if Rules.suit_of(card) == trump:
		give = deck_gone and hand.size() <= 2
	elif deck_gone:
		give = true
	else:
		give = Rules.rank_of(card) <= (GIVE_RANK if view["taking"] else THROW_RANK)
	return {"t": "attack", "c": card} if give else {"t": "pass"}


# ---------------------------------------------------------------- sharp

static func _sharp(view: Dictionary, moves: Array, rng_seed: int) -> Dictionary:
	var found := _search(view)
	if not found.is_empty():
		return found
	var plain := {}
	if view["phase"] == "attack":
		var counted := _counted_lead(view)
		if counted >= 0:
			plain = {"t": "attack", "c": counted}
	if plain.is_empty():
		plain = _steady(view, moves, rng_seed)
	if int(view["players"]) >= ROLL_PLAYERS and int(view["talon_count"]) <= ROLL_DECK:
		return Rollout.best(view, moves, plain, rng_seed)
	return plain


## Every card this seat has not seen: not in its hand, not on the table, not in the discard pile, and not the
## trump card under the deck. They are in the other hands or in the deck.
static func unseen(view: Dictionary) -> Array:
	var gone: Dictionary = {}
	for card: int in view["hand"]:
		gone[card] = true
	for card: int in view["discard"]:
		gone[card] = true
	for pair: Array in view["table"]:
		gone[int(pair[0])] = true
		gone[int(pair[1])] = true
	gone[int(view["trump_card"])] = true
	var rest: Array = []
	for card in Rules.DECK:
		if not gone.has(card):
			rest.append(card)
	return rest


## A lead the defender cannot beat, when counting shows one worth playing: -1 otherwise. The defender's cards are
## known when everybody saw all of them picked up; with the deck gone they are at least among the unseen cards.
static func _counted_lead(view: Dictionary) -> int:
	var hand: Array = view["hand"]
	var trump: int = view["trump"]
	var defender: int = view["defender"]
	var known: Array = view["seen"][defender]
	var exact: bool = known.size() == int(view["counts"][defender])
	if not exact and int(view["talon_count"]) > 0:
		return -1
	var against: Array = known if exact else unseen(view)
	var safe := -1
	var safe_count := 0
	var lowest := 99
	for card: int in hand:
		lowest = mini(lowest, worth(card, trump))
		if _cheapest_beater(against, card, trump, []) < 0:
			safe_count += 1
			if safe < 0 or worth(card, trump) < worth(safe, trump):
				safe = card
	if safe < 0:
		return -1
	if int(view["talon_count"]) == 0 and hand.size() - safe_count <= 1:
		return safe
	if exact and Rules.suit_of(safe) != trump and worth(safe, trump) <= lowest + COUNTED_REACH:
		return safe
	return -1


## The cards the only other player must hold, when that can be counted: two players and at most the trump card
## (which everybody sees) left in the deck. [] when it cannot be known.
static func known_hand(view: Dictionary) -> Array:
	if int(view["players"]) != 2 or int(view["talon_count"]) > 1:
		return []
	var gone: Dictionary = {}
	for card: int in view["hand"]:
		gone[card] = true
	for card: int in view["discard"]:
		gone[card] = true
	for pair: Array in view["table"]:
		gone[int(pair[0])] = true
		gone[int(pair[1])] = true
	if int(view["talon_count"]) == 1:
		gone[int(view["trump_card"])] = true
	var rest: Array = []
	for card in Rules.DECK:
		if not gone.has(card):
			rest.append(card)
	var other: int = 1 - int(view["seat"])
	return rest if rest.size() == int(view["counts"][other]) else []


## The endgame search. {} when it does not apply, runs out of budget without a proven win, or finds only losses.
static func _search(view: Dictionary) -> Dictionary:
	var theirs := known_hand(view)
	if theirs.is_empty() or int(view["bout"]) == 0:
		return {}
	var mine: Array = view["hand"]
	var table: Array = view["table"]
	var trump: int = view["trump"]
	var cards: Array = mine + theirs
	for pair: Array in table:
		cards.append(pair[0])
		if int(pair[1]) >= 0:
			cards.append(pair[1])
	if int(view["talon_count"]) == 1:
		cards.append(view["trump_card"])
	if cards.size() > SEARCH_CARDS:
		return {}
	cards.sort_custom(func(a: int, b: int) -> bool: return worth(a, trump) * 64 + a < worth(b, trump) * 64 + b)
	var x := _context(cards, trump, view["opts"]["transfer"])
	var leading: bool = int(view["lead"]) == int(view["seat"])
	var open := 0
	var lying := 0
	for pair: Array in table:
		lying |= 1 << cards.find(pair[0])
		if int(pair[1]) >= 0:
			lying |= 1 << cards.find(pair[1])
		else:
			open |= 1 << cards.find(pair[0])
	var my_mask := _mask(cards, mine)
	var their_mask := _mask(cards, theirs)
	var last := cards.find(view["trump_card"]) if int(view["talon_count"]) == 1 else -1
	var value := _ab(x, my_mask if leading else their_mask, their_mask if leading else my_mask, lying, open,
			1 if view["taking"] else 0, table.size(), view["limit"], last, -2, 2, 0)
	return _root_move(x[X_ROOT], cards, table, 1 if leading else -1, value == ABORT)


static func _context(cards: Array, trump: int, transfer: bool) -> Array:
	var beat: Array = []
	var same: Array = []
	for i in cards.size():
		var beaters := 0
		var alike := 0
		for k in cards.size():
			if Rules.beats(cards[k], cards[i], trump):
				beaters |= 1 << k
			if Rules.rank_of(cards[k]) == Rules.rank_of(cards[i]):
				alike |= 1 << k
		beat.append(beaters)
		same.append(alike)
	return [BUDGET, cards.size(), {}, beat, same, 1 if transfer else 0, []]


static func _mask(cards: Array, held: Array) -> int:
	var mask := 0
	for card: int in held:
		mask |= 1 << cards.find(card)
	return mask


## The first root move with the best value for the mover. A search that ran out of budget is believed only when it
## proved a win; a lost position is left to the steady player.
static func _root_move(root: Array, cards: Array, table: Array, sign: int, aborted: bool) -> Dictionary:
	var best: Array = []
	for entry: Array in root:
		if best.is_empty() or int(entry[2]) * sign > int(best[2]) * sign:
			best = entry
	if best.is_empty() or int(best[2]) * sign < (1 if aborted else 0):
		return {}
	var card: int = cards[best[1]]
	match int(best[0]):
		0:
			return {"t": "attack", "c": card}
		1:
			for i in table.size():
				if int(table[i][0]) == int(cards[best[3]]):
					return {"t": "defend", "c": card, "on": i}
		2:
			return {"t": "transfer", "c": card}
		3:
			return {"t": "take"}
	return {"t": "pass"}


static func _bits(mask: int) -> int:
	var count := 0
	while mask != 0:
		mask &= mask - 1
		count += 1
	return count


## Two-player endgame, cards as bits. hl and hd are the hands of the leading attacker and the defender, tab every
## card on the table, unb the unbeaten attack cards, tal the last deck card or -1. The value is for the leading
## attacker: 1 the defender ends as the fool, 0 a draw, -1 the leader is the fool. ABORT when the budget is spent.
static func _ab(x: Array, hl: int, hd: int, tab: int, unb: int, taking: int, natt: int, limit: int, tal: int,
		alpha: int, beta: int, depth: int) -> int:
	var left: int = x[X_LEFT]
	if left <= 0 or depth > MAX_DEPTH:
		return ABORT
	x[X_LEFT] = left - 1
	var key := hl | (hd << 14) | (tab << 28) | (unb << 42) | (taking << 56) | ((tal + 1) << 57)
	var memo: Dictionary = x[X_MEMO]
	var met: int = memo.get(key, ABORT)
	if depth > 0 and met != ABORT:
		return met
	var value: int
	if tab == 0:
		value = _node_lead(x, hl, hd, limit, tal, alpha, beta, depth)
	elif unb != 0 and taking == 0:
		value = _node_defend(x, hl, hd, tab, unb, natt, limit, tal, alpha, beta, depth)
	else:
		value = _node_offer(x, hl, hd, tab, unb, taking, natt, limit, tal, alpha, beta, depth)
	if value != ABORT and (value != 0 or (alpha < 0 and beta > 0)):
		memo[key] = value
	return value


static func _node_lead(x: Array, hl: int, hd: int, limit: int, tal: int, alpha: int, beta: int, depth: int) -> int:
	var best := -2
	for i in int(x[X_N]):
		var bit := 1 << i
		if (hl & bit) == 0:
			continue
		var r := _ab(x, hl ^ bit, hd, bit, bit, 0, 1, limit, tal, alpha, beta, depth + 1)
		if r == ABORT:
			return ABORT
		if depth == 0:
			(x[X_ROOT] as Array).append([0, i, r, 0])
		if r > best:
			best = r
			if best >= 1 or best >= beta:
				return best
			alpha = maxi(alpha, best)
	return best


## The defender answers the lowest unbeaten card (every assignment is still reached), passes the attack on, or takes.
static func _node_defend(x: Array, hl: int, hd: int, tab: int, unb: int, natt: int, limit: int, tal: int,
		alpha: int, beta: int, depth: int) -> int:
	var u := 0
	while ((unb >> u) & 1) == 0:
		u += 1
	var beaters: int = hd & int(x[X_BEAT][u])
	var best := 2
	for i in int(x[X_N]):
		var bit := 1 << i
		if (beaters & bit) == 0:
			continue
		var r := _ab(x, hl, hd ^ bit, tab | bit, unb ^ (1 << u), 0, natt, limit, tal, alpha, beta, depth + 1)
		if r == ABORT:
			return ABORT
		if depth == 0:
			(x[X_ROOT] as Array).append([1, i, r, u])
		if r < best:
			best = r
			if best <= -1 or best <= alpha:
				return best
			beta = mini(beta, best)
	var passed_on := _node_transfer(x, hl, hd, tab, unb, natt, tal, alpha, beta, depth, u)
	if passed_on == ABORT:
		return ABORT
	best = mini(best, passed_on)
	if best <= -1 or best <= alpha:
		return best
	beta = mini(beta, best)
	var taken := _ab(x, hl, hd, tab, unb, 1, natt, limit, tal, alpha, beta, depth + 1)
	if taken == ABORT:
		return ABORT
	if depth == 0:
		(x[X_ROOT] as Array).append([3, 0, taken, 0])
	return mini(best, taken)


## The best transfer for the defender (2 when there is none). After it the defender leads, so the value turns round.
static func _node_transfer(x: Array, hl: int, hd: int, tab: int, unb: int, natt: int, tal: int,
		alpha: int, beta: int, depth: int, u: int) -> int:
	var best := 2
	var leader_cards := _bits(hl)
	var alike: int = hd & int(x[X_SAME][u])
	if int(x[X_TRANSFER]) == 0 or tab != unb or natt >= 6 or alike == 0 or leader_cards < natt + 1:
		return best
	for i in int(x[X_N]):
		var bit := 1 << i
		if (alike & bit) == 0:
			continue
		var r := _ab(x, hd ^ bit, hl, tab | bit, unb | bit, 0, natt + 1, mini(6, leader_cards), tal, -beta, -alpha, depth + 1)
		if r == ABORT:
			return ABORT
		r = -r
		if depth == 0:
			(x[X_ROOT] as Array).append([2, i, r, 0])
		if r < best:
			best = r
			if best <= -1 or best <= alpha:
				return best
			beta = mini(beta, best)
	return best


static func _node_offer(x: Array, hl: int, hd: int, tab: int, unb: int, taking: int, natt: int, limit: int, tal: int,
		alpha: int, beta: int, depth: int) -> int:
	var best := -2
	if natt < limit and (taking == 1 or hd != 0):
		var same: Array = x[X_SAME]
		for i in int(x[X_N]):
			var bit := 1 << i
			if (hl & bit) == 0 or (int(same[i]) & tab) == 0:
				continue
			var r := _ab(x, hl ^ bit, hd, tab | bit, unb | bit, taking, natt + 1, limit, tal, alpha, beta, depth + 1)
			if r == ABORT:
				return ABORT
			if depth == 0:
				(x[X_ROOT] as Array).append([0, i, r, 0])
			if r > best:
				best = r
				if best >= 1 or best >= beta:
					return best
				alpha = maxi(alpha, best)
	var ended := _bout_end(x, hl, hd, tab, taking, tal, alpha, beta, depth)
	if ended == ABORT:
		return ABORT
	if depth == 0:
		(x[X_ROOT] as Array).append([4, 0, ended, 0])
	return maxi(best, ended)


## The bout is over: the defender picks up or the cards are gone, the last deck card is drawn (leader first), and
## either the hand is decided or the next bout begins (the defender leads it after beating everything).
static func _bout_end(x: Array, hl: int, hd: int, tab: int, taking: int, tal: int, alpha: int, beta: int, depth: int) -> int:
	if taking == 1:
		hd |= tab
	if tal >= 0:
		if _bits(hl) < 6:
			hl |= 1 << tal
			tal = -1
		elif _bits(hd) < 6:
			hd |= 1 << tal
			tal = -1
	if tal < 0:
		if hl == 0:
			return 0 if hd == 0 else 1
		if hd == 0:
			return -1
	if taking == 1:
		return _ab(x, hl, hd, 0, 0, 0, 0, mini(6, _bits(hd)), tal, alpha, beta, depth + 1)
	var r := _ab(x, hd, hl, 0, 0, 0, 0, mini(6, _bits(hl)), tal, -beta, -alpha, depth + 1)
	return ABORT if r == ABORT else -r


# ---------------------------------------------------------------- the hint

## The sharp player's move and one sentence about it. The first reason in REASONS for that kind of move that is
## true for the view is given; when none is, the plain one that is always true ("why_sharp").
static func hint(view: Dictionary) -> Dictionary:
	var moves := Rules.legal_in_view(view)
	if moves.is_empty():
		return {"move": {}, "why": "", "args": []}
	var move := choose(view, SHARP, 0)
	var kind: String = move["t"]
	if kind == "attack" and view["phase"] == "offer":
		kind = "add"
	for why: String in REASONS[kind]:
		var given := {"move": move, "why": why, "args": _args(view, move, why)}
		if _true(view, moves, given):
			return given
	return {"move": move, "why": "why_sharp", "args": []}


static func checkable(why: String) -> bool:
	return CHECKABLE.has(why)


## True when the move is legal and the whole sentence of the reason (i18n, Words.WHY) is true for what this seat
## has seen.
static func why_holds(view: Dictionary, given: Dictionary) -> bool:
	var why := str(given.get("why", ""))
	var move: Dictionary = given.get("move", {})
	var moves := Rules.legal_in_view(view)
	if not checkable(why) or not _listed(moves, move) or typeof(given.get("args")) != TYPE_ARRAY:
		return false
	if why == "why_sharp":
		return Rules.same_move(choose(view, SHARP, 0), move) and (given["args"] as Array).is_empty()
	return given["args"] == _args(view, move, why) and _true(view, moves, given)


## The cards or the suit a sentence is about.
static func _args(view: Dictionary, move: Dictionary, why: String) -> Array:
	var card: int = move.get("c", -1)
	match why:
		"why_lowest_beats":
			var on: int = move.get("on", -1)
			var table: Array = view["table"]
			return [card, int(table[on][0]) if on >= 0 and on < table.size() else -1]
		"why_none_higher":
			return [Rules.SUITS[Rules.suit_of(card)]] if card >= 0 and card < Rules.DECK else []
		"why_cheapest_rank", "why_low_lead", "why_low_trump", "why_pair", "why_cannot_beat", "why_transfer":
			return [card]
	return []


static func _true(view: Dictionary, moves: Array, given: Dictionary) -> bool:
	var move: Dictionary = given["move"]
	var kind: String = move["t"]
	var card: int = move.get("c", -1)
	var trump: int = view["trump"]
	var hand: Array = view["hand"]
	var table: Array = view["table"]
	var leading: bool = view["phase"] == "attack" and kind == "attack"
	match str(given["why"]):
		"why_lowest_beats":
			return kind == "defend" and _is_cheapest(moves, "defend", card, trump, move["on"])
		"why_low_lead":
			if not leading or Rules.suit_of(card) == trump:
				return false
			for other: int in hand:
				if Rules.suit_of(other) != trump and Rules.rank_of(other) < Rules.rank_of(card):
					return false
			return true
		"why_low_trump":
			if not leading or Rules.suit_of(card) != trump:
				return false
			for other: int in hand:
				if Rules.suit_of(other) == trump and other < card:
					return false
			return true
		"why_pair":
			if not leading:
				return false
			for other: int in hand:
				if other != card and Rules.rank_of(other) == Rules.rank_of(card):
					return true
			return false
		"why_cheapest_rank":
			return view["phase"] == "offer" and kind == "attack" and Rules._fits(card, table) \
				and _is_cheapest(moves, "attack", card, trump, -1)
		"why_none_higher":
			return kind == "attack" and none_higher(view, card)
		"why_cannot_beat":
			if kind != "attack" or view["taking"]:
				return false
			var defender: int = view["defender"]
			var known: Array = view["seen"][defender]
			return known.size() == int(view["counts"][defender]) and _cheapest_beater(known, card, trump, []) < 0
		"why_transfer":
			return kind == "transfer" and not table.is_empty() and Rules.rank_of(card) == Rules.rank_of(table[0][0])
		"why_must_take":
			return kind == "take" and _beaters(hand, table, trump, 99) == 0
		"why_take_not_all":
			return kind == "take" and _beaters(hand, table, trump, 99) > 0 and not _can_beat_all(hand, table, trump, 99)
		"why_take_cheap":
			return kind == "take" and _can_beat_all(hand, table, trump, 99) and not _can_beat_all(hand, table, trump, HIGH_TRUMP)
		"why_pass_nothing_fits":
			return kind == "pass" and _fitting(hand, table).is_empty()
		"why_keep_trumps":
			var fits := _fitting(hand, table)
			if kind != "pass" or fits.is_empty():
				return false
			for other: int in fits:
				if Rules.suit_of(other) != trump:
					return false
			return true
		"why_pass_keep":
			var fits := _fitting(hand, table)
			if kind != "pass" or fits.is_empty():
				return false
			for other: int in fits:
				if Rules.suit_of(other) != trump and Rules.rank_of(other) < KEEP_RANK:
					return false
			return true
	return false


static func _listed(moves: Array, move: Dictionary) -> bool:
	for candidate: Dictionary in moves:
		if Rules.same_move(candidate, move):
			return true
	return false


## No other legal move of this kind (and, for a defence, on the same card) uses a card worth less.
static func _is_cheapest(moves: Array, kind: String, card: int, trump: int, on: int) -> bool:
	for move: Dictionary in moves:
		if move["t"] != kind or (on >= 0 and int(move["on"]) != on):
			continue
		if worth(move["c"], trump) < worth(card, trump):
			return false
	return true


static func _fitting(hand: Array, table: Array) -> Array:
	var fits: Array = []
	for card: int in hand:
		if Rules._fits(card, table):
			fits.append(card)
	return fits


## How many (card, unbeaten card) pairs there are in which the card beats, using only cards worth less than `below`.
static func _beaters(hand: Array, table: Array, trump: int, below: int) -> int:
	var count := 0
	for pair: Array in table:
		if int(pair[1]) >= 0:
			continue
		for card: int in hand:
			if worth(card, trump) < below and Rules.beats(card, pair[0], trump):
				count += 1
	return count


## Every unbeaten card can be beaten at once, each by a card of its own worth less than `below`.
static func _can_beat_all(hand: Array, table: Array, trump: int, below: int) -> bool:
	var open: Array = []
	for pair: Array in table:
		if int(pair[1]) < 0:
			open.append(int(pair[0]))
	var cheap: Array = []
	for card: int in hand:
		if worth(card, trump) < below:
			cheap.append(card)
	return _matched(cheap, open, trump).size() == open.size()


## One card for each target, no card twice (augmenting paths): the card for target i at place i, or fewer places
## than targets when it cannot be done.
static func _matched(hand: Array, targets: Array, trump: int) -> Array:
	var owner: Dictionary = {}     # card -> target index
	for i in targets.size():
		if not _augment(i, hand, targets, trump, owner, {}):
			return []
	var by_target: Array = []
	by_target.resize(targets.size())
	for card: int in owner:
		by_target[owner[card]] = card
	return by_target


static func _augment(i: int, hand: Array, targets: Array, trump: int, owner: Dictionary, tried: Dictionary) -> bool:
	for card: int in hand:
		if tried.has(card) or not Rules.beats(card, targets[i], trump):
			continue
		tried[card] = true
		if not owner.has(card) or _augment(owner[card], hand, targets, trump, owner, tried):
			owner[card] = i
			return true
	return false


## No card that beats this one is left anywhere this seat cannot see: every higher card of its suit, and for a
## plain card every trump, is in the player's own hand, on the table or in the discard pile.
static func none_higher(view: Dictionary, card: int) -> bool:
	if card < 0 or card >= Rules.DECK:
		return false
	var gone: Dictionary = {}
	for held: int in view["hand"]:
		gone[held] = true
	for beaten: int in view["discard"]:
		gone[beaten] = true
	for pair: Array in view["table"]:
		gone[int(pair[0])] = true
		gone[int(pair[1])] = true
	for other in Rules.DECK:
		if Rules.beats(other, card, view["trump"]) and not gone.has(other):
			return false
	return true
