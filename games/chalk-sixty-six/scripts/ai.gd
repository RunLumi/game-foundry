extends RefCounted
## The computer player. It is given the view of its own seat and nothing else: its own
## cards, what lies face up, what has been played and shown, and counts.
##
## AI.choose(view, level, rng_seed) -> action        view must be of the seat to move
##   level 1  plays by the simple rules half the time and a random legal card otherwise; never closes
##   level 2  simple rules throughout: keeps trumps and marriages, takes tens and aces, leads sure
##            winners once suit must be followed; never closes
##   level 3  level 2 while the talon is open, plus: closes when a count over possible opponent
##            hands says it wins; plays the last open trick by trying every card that can still be
##            face down; once the talon is used up the other hand is known and it searches the rest
##            of the hand to the end (scripts/endgame.gd); after a close it searches a sample of the
##            hands the opponent can still hold
##   Every level shows its marriages, swaps the trump jack, and goes out only when it has 66.
## The same view, level and rng_seed always give the same action.

const Endgame = preload("res://scripts/endgame.gd")

const P: Array[int] = [2, 3, 4, 10, 11]
const FULL := 0xFFFFF
const CLOSE_WORLDS := 20        ## opponent hands tried before closing
const CLOSE_WIN_SHARE := 0.85   ## share of them that must be won
const SAMPLE_WORLDS := 24       ## opponent hands tried per move after a close
const NODE_BUDGET := 30000      ## search positions per move at which sampling stops early


static func choose(view: Dictionary, level: int, rng_seed: int) -> Dictionary:
	var legal: Array = view["legal"]
	if legal.is_empty():
		return {}
	var me: int = view["seat"]
	if int(view["points"][me]) >= 66:
		for a: Dictionary in legal:
			if a["type"] == "claim":
				return a.duplicate()
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var k := know(view)
	var pick: Dictionary
	if level <= 1:
		pick = _easy(view, k, rng)
	elif level == 2:
		pick = _medium(view, k)
	else:
		pick = _hard(view, k, rng)
	return _sealed(view, k, pick)


## What the view says, in the form the search wants. Also used by hint.gd.
static func know(view: Dictionary) -> Dictionary:
	var me: int = view["seat"]
	var opp := 1 - me
	var hm := Endgame.mask_of(view["hand"])
	var played := Endgame.mask_of(view["won"][0]) | Endgame.mask_of(view["won"][1])
	var lead: int = view["lead_card"]
	if lead >= 0:
		played |= 1 << lead
	var up: int = view["trump_card"]
	var unseen := FULL & ~hm & ~played
	if up >= 0:
		unseen &= ~(1 << up)
	return {
		"me": me, "opp": opp, "hand": view["hand"], "hm": hm, "trump": int(view["trump_suit"]),
		"lead": lead, "on_lead": view["phase"] == "lead", "strict": bool(view["strict"]),
		"left": int(view["talon_count"]), "up": up,
		"my_p": int(view["trick_points"][me]), "my_q": int(view["marriage_points"][me]), "my_t": int(view["tricks"][me]),
		"opp_p": int(view["trick_points"][opp]), "opp_q": int(view["marriage_points"][opp]), "opp_t": int(view["tricks"][opp]),
		"played": played, "unseen": unseen, "opp_known": Endgame.mask_of(view["opp_shown"]) & unseen,
		"opp_n": int(view["opp_count"]),
	}


static func _has(view: Dictionary, kind: String) -> bool:
	for a: Dictionary in view["legal"]:
		if a["type"] == kind:
			return true
	return false


static func count(mask: int) -> int:
	var n := 0
	while mask != 0:
		mask &= mask - 1
		n += 1
	return n


## Leading `c`: as a marriage when the partner is in hand.
static func _lead_action(k: Dictionary, c: int) -> Dictionary:
	var r := c % 5
	if r == 1 or r == 2:
		var partner := c + 1 if r == 1 else c - 1
		if int(k["hm"]) & (1 << partner) != 0:
			return {"type": "marriage", "suit": c / 5, "card": c}
	return {"type": "play", "card": c}


## Make the pick one of the legal actions, and add "claim" to a marriage exactly when this seat
## must say it itself and the marriage takes it to 66 with a trick in hand.
static func _sealed(view: Dictionary, k: Dictionary, pick: Dictionary) -> Dictionary:
	var legal: Array = view["legal"]
	var found := false
	for a: Dictionary in legal:
		if a["type"] == pick.get("type") and a.get("card", -1) == pick.get("card", -1) and a.get("suit", -1) == pick.get("suit", -1):
			found = true
			break
	if not found:
		for a: Dictionary in legal:
			if a["type"] == "play":
				return a.duplicate()
		return legal[0].duplicate()
	var out := {"type": pick["type"]}
	if pick.has("card"):
		out["card"] = pick["card"]
	if pick.has("suit"):
		out["suit"] = pick["suit"]
	if out["type"] == "marriage" and not bool(view["options"]["auto_claim"][int(k["me"])]) and int(k["my_t"]) > 0:
		var value := 40 if int(out["suit"]) == int(k["trump"]) else 20
		if int(k["my_p"]) + int(k["my_q"]) + value >= 66:
			out["claim"] = true
	return out


# ---------------------------------------------------------------- level 1

static func _easy(view: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if rng.randi() % 2 == 0:
		return _medium(view, k)
	var plays: Array = []
	for a: Dictionary in view["legal"]:
		if a["type"] == "marriage":
			return a
		if a["type"] == "play":
			plays.append(a)
	return plays[rng.randi() % plays.size()]


# ---------------------------------------------------------------- level 2

static func _medium(view: Dictionary, k: Dictionary) -> Dictionary:
	if k["on_lead"]:
		if _has(view, "exchange"):
			return {"type": "exchange"}
		return _lead_strict(k) if k["strict"] else _lead_open(k)
	return _follow_strict(view, k) if k["strict"] else _follow_open(k)


## How much this seat wants to keep card c (higher = keep).
static func keep_cost(k: Dictionary, c: int) -> int:
	var r := c % 5
	var cost: int = P[r] * 2
	if c / 5 == int(k["trump"]):
		cost += 30
	if r == 1 or r == 2:
		var partner := c + 1 if r == 1 else c - 1
		if int(k["hm"]) & (1 << partner) != 0:
			cost += 14
		elif int(k["left"]) > 0 and not bool(k["strict"]) and (int(k["played"]) | int(k["opp_known"])) & (1 << partner) == 0:
			cost += 5
	return cost


static func _cheapest(k: Dictionary, cards: Array) -> int:
	var best := -1
	var best_cost := 1 << 30
	for c: int in cards:
		var cost := keep_cost(k, c)
		if cost < best_cost:
			best_cost = cost
			best = c
	return best


static func _marriage_lead(k: Dictionary) -> int:
	var hm: int = k["hm"]
	var trump: int = k["trump"]
	if hm & (1 << (trump * 5 + 1)) != 0 and hm & (1 << (trump * 5 + 2)) != 0:
		return trump * 5 + 1
	for s in 4:
		if hm & (1 << (s * 5 + 1)) != 0 and hm & (1 << (s * 5 + 2)) != 0:
			return s * 5 + 1
	return -1


static func _lead_open(k: Dictionary) -> Dictionary:
	var m := _marriage_lead(k)
	if m >= 0:
		return _lead_action(k, m)
	return {"type": "play", "card": _cheapest(k, k["hand"])}


## Can a card the opponent may hold take the trick from c, led under follow-and-beat?
static func is_master(k: Dictionary, c: int) -> bool:
	var unseen: int = k["unseen"]
	var suit_mask := 31 << ((c / 5) * 5)
	if unseen & suit_mask & ~((2 << c) - 1) != 0:
		return false
	return c / 5 == int(k["trump"]) or unseen & (31 << (int(k["trump"]) * 5)) == 0


static func _lead_strict(k: Dictionary) -> Dictionary:
	var m := _marriage_lead(k)
	if m >= 0:
		return _lead_action(k, m)
	var best := -1
	var best_score := -1
	for c: int in k["hand"]:
		if is_master(k, c):
			var sc: int = P[c % 5] + (20 if c / 5 == int(k["trump"]) else 0)
			if sc > best_score:
				best_score = sc
				best = c
	if best >= 0:
		return {"type": "play", "card": best}
	return {"type": "play", "card": _cheapest(k, k["hand"])}


static func wins(lead: int, reply: int, trump: int) -> bool:
	if reply / 5 == lead / 5:
		return reply > lead
	return reply / 5 == trump


static func _follow_open(k: Dictionary) -> Dictionary:
	var lead: int = k["lead"]
	var trump: int = k["trump"]
	var hand: Array = k["hand"]
	var hm: int = k["hm"]
	var have: int = int(k["my_p"]) + int(k["my_q"]) + P[lead % 5]
	var out_card := -1
	for c: int in hand:  # a card that takes the trick and the hand
		if wins(lead, c, trump) and have + P[c % 5] >= 66 and (out_card < 0 or P[c % 5] > P[out_card % 5]):
			out_card = c
	if out_card >= 0:
		return {"type": "play", "card": out_card}
	if lead / 5 != trump:
		for r in [3, 4]:  # ten or ace of the suit over a lower card
			var c: int = (lead / 5) * 5 + r
			if c > lead and hm & (1 << c) != 0:
				return {"type": "play", "card": c}
		if P[lead % 5] >= 10:  # a ten or an ace is worth a small trump
			var pair: bool = hm & (1 << (trump * 5 + 1)) != 0 and hm & (1 << (trump * 5 + 2)) != 0
			for r in 5:
				var c: int = trump * 5 + r
				if hm & (1 << c) != 0 and not (pair and (r == 1 or r == 2)):
					return {"type": "play", "card": c}
	elif P[lead % 5] >= 10:
		for r in range(lead % 5 + 1, 5):
			var c: int = trump * 5 + r
			if hm & (1 << c) != 0:
				return {"type": "play", "card": c}
	return {"type": "play", "card": _cheapest(k, hand)}


static func _follow_strict(view: Dictionary, k: Dictionary) -> Dictionary:
	var lead: int = k["lead"]
	var trump: int = k["trump"]
	var allowed: Array = []
	for a: Dictionary in view["legal"]:
		if a["type"] == "play":
			allowed.append(int(a["card"]))
	var best := -1
	for c: int in allowed:  # the lowest card that takes the trick
		if wins(lead, c, trump) and (best < 0 or P[c % 5] < P[best % 5]):
			best = c
	if best >= 0:
		return {"type": "play", "card": best}
	for c: int in allowed:  # else give the fewest points
		if best < 0 or P[c % 5] < P[best % 5]:
			best = c
	return {"type": "play", "card": best}


# ---------------------------------------------------------------- level 3

static func _solver(view: Dictionary, k: Dictionary) -> Endgame:
	var e := Endgame.new()
	e.trump = k["trump"]
	e.tournament = bool(view["options"]["tournament_close"])
	e.snap_points = int(view["close_points"])
	e.snap_tricks = int(view["close_tricks"])
	return e


## Values of my moves if the opponent holds exactly `opp`. {card: game points for me}
static func solve_world(e: Endgame, view: Dictionary, k: Dictionary, opp: int, narrow: bool) -> Dictionary:
	var cl := 0
	if bool(view["closed"]):
		cl = 1 if int(view["closer"]) == int(k["me"]) else 2
	var mb := manual_bits(view, int(k["me"]))
	if k["on_lead"]:
		return e.root_lead(k["hm"], opp, k["my_p"], k["opp_p"], k["my_t"], k["opp_t"], k["my_q"], k["opp_q"], cl, narrow, mb)
	return e.root_follow(k["hm"], opp, k["my_p"], k["opp_p"], k["my_t"], k["opp_t"], k["my_q"], k["opp_q"], cl, k["lead"], narrow, mb)


## Who must call 66 itself, as the search wants it: bit 0 this seat, bit 1 the other.
static func manual_bits(view: Dictionary, me: int) -> int:
	var auto: Array = view["options"]["auto_claim"]
	return (0 if bool(auto[me]) else 1) | (0 if bool(auto[1 - me]) else 2)


static func best_of(values: Dictionary) -> int:
	var best := -1
	for c: int in values:
		if best < 0 or values[c] > values[best] or (values[c] == values[best] and c > best):
			best = c
	return best


## Cards the opponent has shown it cannot hold: under follow-and-beat, a reply that did not follow
## suit, did not beat, or did not trump tells what was missing.
static func ruled_out(view: Dictionary, k: Dictionary) -> int:
	var out := 0
	var trump: int = k["trump"]
	for t: Dictionary in view["log"]:
		if not bool(t["strict"]) or int(t["leader"]) != int(k["me"]):
			continue
		var l: int = t["lead"]
		var r: int = t["reply"]
		var suit_mask := 31 << ((l / 5) * 5)
		if r / 5 != l / 5:
			out |= suit_mask
			if r / 5 != trump:
				out |= 31 << (trump * 5)
		elif r < l:
			out |= suit_mask & ~((2 << l) - 1)
	return out


## Hands the opponent can hold: every one if there are at most `cap`, else `cap` drawn at random.
static func worlds(k: Dictionary, excluded: int, cap: int, rng: RandomNumberGenerator) -> Array:
	var must: int = k["opp_known"]
	var pool: int = int(k["unseen"]) & ~must & ~excluded
	var need: int = int(k["opp_n"]) - count(must)
	if need < 0 or count(pool) < need:
		pool = int(k["unseen"]) & ~must
		need = maxi(0, mini(need, count(pool)))
	var cards := Endgame.cards_of(pool)
	var n := cards.size()
	var total := 1
	for i in need:
		total = total * (n - i) / (i + 1)
	var out: Array = []
	if total <= cap:
		_combos(cards, need, 0, must, out)
		return out
	for w in cap:
		var m := must
		var left := need
		for i in n:  # selection sampling: each subset equally likely
			if int(rng.randi() % (n - i)) < left:
				m |= 1 << int(cards[i])
				left -= 1
		out.append(m)
	return out


static func _combos(cards: Array, need: int, from: int, acc: int, out: Array) -> void:
	if need == 0:
		out.append(acc)
		return
	for i in range(from, cards.size() - need + 1):
		_combos(cards, need - 1, i + 1, acc | (1 << int(cards[i])), out)


static func _hard(view: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if k["on_lead"] and _has(view, "exchange"):
		return {"type": "exchange"}
	if k["strict"]:
		var e := _solver(view, k)
		if count(k["unseen"]) == int(k["opp_n"]):  # the other hand is known: exact
			var c := best_of(solve_world(e, view, k, k["unseen"], true))
			return _lead_action(k, c) if k["on_lead"] else {"type": "play", "card": c}
		var sums := {}
		for w: int in worlds(k, ruled_out(view, k), SAMPLE_WORLDS, rng):
			var vals := solve_world(e, view, k, w, false)
			for c: int in vals:
				sums[c] = int(sums.get(c, 0)) + int(vals[c])
			if e.nodes > NODE_BUDGET:
				break
		var pick := best_of(sums)
		return _lead_action(k, pick) if k["on_lead"] else {"type": "play", "card": pick}
	if k["on_lead"] and _has(view, "close") and _should_close(view, k, rng):
		return {"type": "close"}
	if int(k["left"]) == 2:
		var c2 := _last_open_trick(view, k)
		if c2 >= 0:
			return _lead_action(k, c2) if k["on_lead"] else {"type": "play", "card": c2}
	return _lead_open(k) if k["on_lead"] else _follow_open(k)


static func _should_close(view: Dictionary, k: Dictionary, rng: RandomNumberGenerator) -> bool:
	var hm: int = k["hm"]
	var trump: int = k["trump"]
	var reach: int = int(k["my_p"]) + int(k["my_q"])
	for c: int in k["hand"]:
		reach += P[c % 5]
	for s in 4:
		if hm & (1 << (s * 5 + 1)) != 0 and hm & (1 << (s * 5 + 2)) != 0:
			reach += 40 if s == trump else 20
	if reach + 12 < 66 or hm & (31 << (trump * 5)) == 0:
		return false
	var e := Endgame.new()
	e.trump = trump
	e.tournament = bool(view["options"]["tournament_close"])
	e.snap_points = int(view["points"][int(k["opp"])])
	e.snap_tricks = int(k["opp_t"])
	# Only "does this lead win the hand against that opponent hand" is asked (a search with the
	# narrowest window). The first four hands pick the lead; the others only test it.
	var mb := manual_bits(view, int(k["me"]))
	var all: Array = worlds(k, 0, CLOSE_WORLDS, rng)
	var allowed := int(floor((1.0 - CLOSE_WIN_SHARE) * all.size() + 0.0001))
	var won := {}
	var first := mini(4, all.size())
	for i in first:
		for c: int in k["hand"]:
			if e.after_lead(hm, all[i], k["my_p"], k["opp_p"], k["my_t"], k["opp_t"], k["my_q"], k["opp_q"], 1, c, 0, 1, mb) > 0:
				won[c] = int(won.get(c, 0)) + 1
	var best := best_of(won)
	if best < 0:
		return false
	var lost: int = first - int(won[best])
	for i in range(first, all.size()):
		if lost > allowed:
			return false
		if e.after_lead(hm, all[i], k["my_p"], k["opp_p"], k["my_t"], k["opp_t"], k["my_q"], k["opp_q"], 1, best, 0, 1, mb) <= 0:
			lost += 1
	return lost <= allowed


## One face-down card is left. Try each card it can be: the opponent then holds all the others.
## Returns the card with the best mean result, the opponent answering as well as it can in each case.
static func _last_open_trick(view: Dictionary, k: Dictionary) -> int:
	var unseen: int = k["unseen"]
	var hm: int = k["hm"]
	var trump: int = k["trump"]
	var up: int = k["up"]
	if up < 0 or count(unseen) != int(k["opp_n"]) + 1:
		return -1
	var downs: Array = []  # the cards that can be the face-down one
	for d in 20:
		if unseen & (1 << d) != 0 and int(k["opp_known"]) & (1 << d) == 0:
			downs.append(d)
	if downs.is_empty():
		return -1
	var e := Endgame.new()
	e.trump = trump
	var mb := manual_bits(view, int(k["me"]))
	var opp_counted: int = int(k["opp_p"]) + (int(k["opp_q"]) if int(k["opp_t"]) > 0 else 0)
	var most := 3 if int(k["opp_t"]) == 0 else (2 if opp_counted < 33 else 1)  # the most this hand can still bring
	# the card the simple rules would play goes first and is kept unless another is strictly better
	var plain: int = (_lead_open(k) if k["on_lead"] else _follow_open(k))["card"]
	var order: Array = [plain]
	for c: int in k["hand"]:
		if c != plain:
			order.append(c)
	var best := -1
	var best_sum := -1000
	for c: int in order:
		var q: int = k["my_q"]
		var went_out := false
		if k["on_lead"] and (c % 5 == 1 or c % 5 == 2):
			var partner := c + 1 if c % 5 == 1 else c - 1
			if hm & (1 << partner) != 0:
				q += 40 if c / 5 == trump else 20
				went_out = int(k["my_t"]) > 0 and int(k["my_p"]) + q >= 66
		var sum := 0
		var left := downs.size()
		var dead := false
		for d: int in downs:
			if sum + most * left <= best_sum:
				dead = true
				break
			var opp := unseen & ~(1 << d)
			var value := 0
			if went_out:
				value = e._gp(0, opp_counted, k["opp_t"])
			elif k["on_lead"]:
				var needed := best_sum - sum - most * (left - 1)  # at or under this the card is out anyway
				value = 4
				for r in 20:
					if opp & (1 << r) == 0:
						continue
					var v := _after_open(e, hm & ~(1 << c), opp & ~(1 << r), k["my_p"], k["opp_p"], k["my_t"], k["opp_t"],
						q, k["opp_q"], c, r, d, up, true, value, mb)
					if v < value:
						value = v
						if value <= needed:
							break
			else:
				value = _after_open(e, hm & ~(1 << c), opp, k["my_p"], k["opp_p"], k["my_t"], k["opp_t"],
					k["my_q"], k["opp_q"], k["lead"], c, d, up, false, 4, mb)
			sum += value
			left -= 1
		if not dead and sum > best_sum:
			best_sum = sum
			best = c
	return best


## The last open trick is lead `c`, reply `r`; the winner draws `d`, the loser the face-up card.
## Hands come without c and r. i_led: I played c. Returns game points for me with best play after
## (exact when under `cap`; at or over `cap` it only says "not under").
static func _after_open(e: Endgame, mine: int, theirs: int, my_p: int, opp_p: int, my_t: int, opp_t: int,
		my_q: int, opp_q: int, c: int, r: int, d: int, up: int, i_led: bool, cap: int, mb: int = 0) -> int:
	var pts: int = P[c % 5] + P[r % 5]
	var follower_wins := wins(c, r, e.trump)
	var i_win := follower_wins != i_led
	if i_win:
		my_p += pts
		my_t += 1
		if my_p + my_q >= 66:
			return e._gp(0, opp_p + (opp_q if opp_t > 0 else 0), opp_t)
		return e.lead(mine | (1 << d), theirs | (1 << up), my_p, opp_p, my_t, opp_t, my_q, opp_q, 0, -4, cap, mb)
	opp_p += pts
	opp_t += 1
	if opp_p + opp_q >= 66:
		return -e._gp(0, my_p + (my_q if my_t > 0 else 0), my_t)
	return -e.lead(theirs | (1 << d), mine | (1 << up), opp_p, my_p, opp_t, my_t, opp_q, my_q, 0, -cap, 4, ((mb & 1) << 1) | (mb >> 1))
