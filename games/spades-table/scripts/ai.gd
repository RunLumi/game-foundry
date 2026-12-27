extends RefCounted
## Spades Table computer players: bidding and card play from what a seated player
## can see (own hand, bids, cards played, who showed out of a suit). Every choice
## comes with a reason code (hand_log.gd has the words), which the Hint uses too. Pure.
##
## Context dictionary for play: hand, seat, trick (cards in play order), leader,
## bids[4], tricks[4], broken, seen (every card played this hand, current trick too),
## voids (Array of 4 Arrays of suits each seat has shown out of).

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
# The other team counts as at risk when its unmade tricks are at most this many
# more than the tricks left in the hand.
const SET_SLACK := 1
# Added to the estimate before rounding to a bid; hands under 3 tricks get BID_BIAS_LOW. Tuned for
# points, not for the average: a missed bid costs far more than a bag, so a bid that matched the
# average hand (0.4 and 0.5) lost 4 points a hand to version 1.0.2 (DESIGN.md, The computer players).
const BID_BIAS := 0.1
const BID_BIAS_LOW := 0.3
# A lead of a six or lower can slip under the cards of a Nil bidder.
const PROBE_RANK := 4
const LOW_LEAD := 6  # an eight or lower counts as a low lead


# ── bidding ─────────────────────────────────────────────────────────────────
static func _ranks_in(hand: Array, s: int) -> Array:
	var out: Array = []
	for c in hand:
		if R.suit(c) == s:
			out.append(R.rank(c))
	out.sort()
	out.reverse()
	return out


## Expected tricks for a hand, with the cards that earn them.
static func estimate(hand: Array) -> Dictionary:
	var est := 0.0
	var sure: Array = []
	for s in 3:
		var rs := _ranks_in(hand, s)
		var n := rs.size()
		if 12 in rs:
			est += 1.0 if n <= 6 else 0.8
			sure.append(s * 13 + 12)
		if 11 in rs:
			if n == 1:
				est += 0.2
			elif n <= 5:
				est += 0.9 if 12 in rs else 0.6
				sure.append(s * 13 + 11)
			else:
				est += 0.4
		if 10 in rs and n >= 3 and n <= 5 and (12 in rs or 11 in rs):
			est += 0.4
	var sp := _ranks_in(hand, R.SPADE)
	var ns := sp.size()
	var honours := 0
	for pair in [[12, 1.0, 1], [11, 0.9, 2], [10, 0.7, 3], [9, 0.4, 4]]:
		if pair[0] in sp and ns >= pair[2]:
			est += pair[1]
			honours += 1
			if pair[1] >= 0.7:
				sure.append(R.SPADE * 13 + int(pair[0]))
	var long := maxi(0, ns - maxi(3, honours))
	est += long * 0.85
	var spare := maxi(0, ns - honours - long)
	for s in 3:
		var n := R.count_suit(hand, s)
		if spare <= 0:
			break
		if n == 0:
			est += minf(spare, 2) * 0.55
			spare -= 2
		elif n == 1:
			est += 0.45
			spare -= 1
	return {"tricks": est, "sure": sure, "long_spades": long}


## True when a hand is a fair Nil: no ace, no high spade, few spades, no long high suit.
static func nil_ok(hand: Array) -> bool:
	var sp := _ranks_in(hand, R.SPADE)
	if sp.size() > 3 or (not sp.is_empty() and sp[0] >= 9):
		return false
	for s in 3:
		var rs := _ranks_in(hand, s)
		if 12 in rs or (11 in rs and rs.size() <= 3):
			return false
		# A suit with no low card (below 7) is hard to duck.
		if not rs.is_empty() and rs[rs.size() - 1] >= 5:
			return false
	return estimate(hand)["tricks"] < 1.0


## The computer's bid. `partner_bid` is -1 when the partner has not bid yet.
static func choose_bid(hand: Array, partner_bid: int) -> int:
	if partner_bid != R.NIL and nil_ok(hand):
		return R.NIL
	var e: float = estimate(hand)["tricks"]
	var bias := BID_BIAS_LOW if e < 3.0 else BID_BIAS
	return clampi(int(roundf(e + bias)), 1, 13)


## Suggested bid and the reason, for the player's Hint.
static func bid_hint(hand: Array, partner_bid: int) -> Dictionary:
	var b := choose_bid(hand, partner_bid)
	if b == R.NIL:
		return {"bid": b, "reason": I18n.t("No aces or high spades and a low card in every suit: Nil could earn 100.")}
	var info := estimate(hand)
	var names: Array = []
	for c in info["sure"]:
		names.append(R.name_card(c))
	var long_n: int = info["long_spades"]
	var long_text := ""
	if long_n > 0:
		long_text = I18n.t("%d long spade") % long_n if long_n == 1 else I18n.t("%d long spades") % long_n
	var why := ""
	if not names.is_empty() and long_n > 0:
		why = I18n.t("About %d tricks: %s and %s.") % [b, ", ".join(names), long_text]
	elif not names.is_empty():
		why = I18n.t("About %d tricks: %s.") % [b, ", ".join(names)]
	elif long_n > 0:
		why = I18n.t("About %d tricks: %s.") % [b, long_text]
	else:
		why = I18n.t("About %d tricks.") % b
	return {"bid": b, "reason": why}


# ── play helpers ────────────────────────────────────────────────────────────
## Cards of the same suit, higher than c, that no one has played and are not in `hand`.
static func higher_out(c: int, hand: Array, seen: Array) -> int:
	var n := 0
	for r in range(R.rank(c) + 1, 13):
		var other := R.suit(c) * 13 + r
		if not other in hand and not other in seen:
			n += 1
	return n


static func is_master(c: int, hand: Array, seen: Array) -> bool:
	return higher_out(c, hand, seen) == 0


static func lowest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) < R.rank(best) or (R.rank(c) == R.rank(best) and R.suit(best) == R.SPADE):
			best = c
	return best


static func highest(cards: Array) -> int:
	var best: int = cards[0]
	for c in cards:
		if R.rank(c) > R.rank(best):
			best = c
	return best


static func _plain(cards: Array) -> Array:
	return cards.filter(func(c: int) -> bool: return R.suit(c) != R.SPADE)


## Tricks the seat's team still needs for its contract (0 or less when made).
static func team_need(ctx: Dictionary) -> int:
	var t := R.team(int(ctx["seat"]))
	return R.contract(ctx["bids"], t) - R.counted_tricks(ctx["bids"], ctx["tricks"], t)


static func _is_nil(ctx: Dictionary, seat: int) -> bool:
	return int(ctx["bids"][seat]) == R.NIL


## A Nil that can still be made: no trick taken yet.
static func _live_nil(ctx: Dictionary, seat: int) -> bool:
	return _is_nil(ctx, seat) and int(ctx["tricks"][seat]) == 0


## Opponents of the seat, by seat number.
static func _opponents(seat: int) -> Array:
	return [R.next_seat(seat), (seat + 3) % 4]


## Lowest card from the shortest plain suit (to make a suit void), else lowest spade.
static func _discard(hand: Array, legal: Array) -> int:
	var plain := _plain(legal)
	if plain.is_empty():
		return lowest(legal)
	var best := -1
	for c in plain:
		if best < 0:
			best = c
			continue
		var nc := R.count_suit(hand, R.suit(c))
		var nb := R.count_suit(hand, R.suit(best))
		if nc < nb or (nc == nb and R.rank(c) < R.rank(best)):
			best = c
	return best


static func _pick(card: int, code: String) -> Dictionary:
	return {"card": card, "code": code}


# ── play ────────────────────────────────────────────────────────────────────
## {card, code} for the seat to play.
static func choose(ctx: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var legal := R.legal(hand, ctx["trick"], ctx["broken"])
	if legal.size() == 1:
		return _pick(legal[0], "only")
	if (ctx["trick"] as Array).is_empty():
		return _lead(ctx, legal)
	return _follow(ctx, legal)


static func _lead(ctx: Dictionary, legal: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var seen: Array = ctx["seen"]
	var seat: int = ctx["seat"]
	if _is_nil(ctx, seat):  # broken or not: a Nil bidder's tricks never help the contract
		var plain := _plain(legal)
		var low := lowest(plain if not plain.is_empty() else legal)
		return _pick(low, "nil_lead" if _live_nil(ctx, seat) and R.rank(low) <= LOW_LEAD else _low_code(low))
	var masters: Array = legal.filter(func(c: int) -> bool: return is_master(c, hand, seen))
	var opp_voids := _opp_voids(ctx)
	var safe_masters: Array = masters.filter(func(c: int) -> bool:
		return R.suit(c) == R.SPADE or not R.suit(c) in opp_voids)
	if _live_nil(ctx, R.partner(seat)) and not safe_masters.is_empty():
		return _pick(highest(safe_masters), "shield")
	# A Nil is tested early, while its bidder still holds high cards, and before winners are cashed.
	var nil_seat := _live_opp_nil(ctx)
	var probe := _probe_card(ctx, legal, nil_seat) if nil_seat >= 0 else -1
	if probe >= 0 and R.rank(probe) <= PROBE_RANK:
		return _pick(probe, "probe")
	if (team_need(ctx) > 0 or _opp_at_risk(ctx)) and not safe_masters.is_empty():
		var plain_m := _plain(safe_masters)
		return _pick(highest(plain_m if not plain_m.is_empty() else safe_masters), "boss")
	if probe >= 0 and R.rank(probe) <= LOW_LEAD:
		return _pick(probe, "probe")
	return _low_lead(ctx, legal, opp_voids)


static func _opp_voids(ctx: Dictionary) -> Array:
	var out: Array = []
	for s in _opponents(int(ctx["seat"])):
		out.append_array(ctx["voids"][s])
	return out


## The opponent with a Nil still alive (no tricks yet), or -1.
static func _live_opp_nil(ctx: Dictionary) -> int:
	for o in _opponents(int(ctx["seat"])):
		if _live_nil(ctx, o):
			return o
	return -1


## Lowest plain card in a suit the live Nil bidder has not shown out of, or -1.
static func _probe_card(ctx: Dictionary, legal: Array, nil_seat: int) -> int:
	var voids: Array = ctx["voids"][nil_seat]
	var ok := _plain(legal).filter(func(c: int) -> bool: return not R.suit(c) in voids)
	return lowest(ok) if not ok.is_empty() else -1


## Lowest card of the longest plain suit the opponents can follow. Each reason is claimed only
## when it is true: "low" for the longest suit, "soft" for another low card, "rest" for what is left.
static func _low_lead(ctx: Dictionary, legal: Array, opp_voids: Array) -> Dictionary:
	var hand: Array = ctx["hand"]
	var plain := _plain(legal)
	var pool: Array = plain.filter(func(c: int) -> bool: return not R.suit(c) in opp_voids)
	if pool.is_empty():
		pool = plain if not plain.is_empty() else legal
	var best: int = pool[0]
	for c in pool:
		var nc := R.count_suit(hand, R.suit(c))
		var nb := R.count_suit(hand, R.suit(best))
		if nc > nb or (nc == nb and R.rank(c) < R.rank(best)):
			best = c
	if R.suit(best) == R.SPADE:
		best = lowest(pool)
	if _is_low_of_longest(hand, best):
		return _pick(best, "low")
	if R.rank(best) > LOW_LEAD:
		best = lowest(pool)
	return _pick(best, _low_code(best))


static func _low_code(c: int) -> String:
	return "soft" if R.rank(c) <= LOW_LEAD else "rest"


## True when c is the lowest card of its suit in hand and no other plain suit in hand is longer.
static func _is_low_of_longest(hand: Array, c: int) -> bool:
	var s := R.suit(c)
	if s == R.SPADE or R.rank(c) > LOW_LEAD:
		return false
	var n := R.count_suit(hand, s)
	return hand.all(func(h: int) -> bool:
		return (R.suit(h) == R.SPADE or R.count_suit(hand, R.suit(h)) <= n) and (R.suit(h) != s or R.rank(h) >= R.rank(c)))


## Facts about the trick in progress, so each rule can test its claim directly.
static func _view(ctx: Dictionary, legal: Array) -> Dictionary:
	var trick: Array = ctx["trick"]
	var hand: Array = ctx["hand"]
	var led := R.suit(trick[0])
	var wi := R.winning_index(trick)
	var win_card: int = trick[wi]
	var win_seat := R.seat_of(int(ctx["leader"]), wi)
	var winners: Array = legal.filter(func(c: int) -> bool: return R.beats(c, win_card, led))
	var losers: Array = legal.filter(func(c: int) -> bool: return not R.beats(c, win_card, led))
	return {"legal": legal, "trick": trick, "led": led, "win_card": win_card, "win_seat": win_seat,
		"partner_wins": R.team(win_seat) == R.team(int(ctx["seat"])),
		"last": trick.size() == 3, "is_void": R.count_suit(hand, led) == 0,
		"winners": winners, "losers": losers}


static func _follow(ctx: Dictionary, legal: Array) -> Dictionary:
	var seat: int = ctx["seat"]
	var v := _view(ctx, legal)
	if _live_nil(ctx, seat):
		return _nil_follow(legal, v)
	if _is_nil(ctx, seat):
		return _broken_nil_follow(ctx, v)
	var p := R.partner(seat)
	if _live_nil(ctx, p):
		var r := _partner_nil(ctx, v)
		if not r.is_empty():
			return r
	var ws: int = v["win_seat"]
	if _live_nil(ctx, ws) and R.team(ws) != R.team(seat) and not v["losers"].is_empty():
		return _pick(lowest(v["losers"]), "leave")
	if team_need(ctx) <= 0:
		return _made_follow(ctx, v)
	if v["partner_wins"]:
		var h := _help_partner(ctx, v)
		if not h.is_empty():
			return h
	return _chase(ctx, v)


## Own Nil: stay under the winning card, or spend the highest card when every card wins.
static func _nil_follow(legal: Array, v: Dictionary) -> Dictionary:
	if not v["losers"].is_empty():
		var plain_l := _plain(v["losers"])
		return _pick(highest(plain_l if not plain_l.is_empty() else v["losers"]), "under")
	return _pick(highest(legal), "over")


## The Nil is lost, and more tricks would only be bags: take one to set the other team, else duck.
static func _broken_nil_follow(ctx: Dictionary, v: Dictionary) -> Dictionary:
	if not v["partner_wins"] and not v["winners"].is_empty() and _opp_at_risk(ctx):
		return _pick(lowest(v["winners"]), "set")
	if not v["losers"].is_empty():
		return _pick(highest(v["losers"]), "below")
	return _pick(lowest(v["winners"]), "cheap")


## Partner bid Nil and has no trick yet: take the trick from them, or play high before they do.
static func _partner_nil(ctx: Dictionary, v: Dictionary) -> Dictionary:
	var p := R.partner(int(ctx["seat"]))
	var partner_played: bool = v["trick"].size() > (p - int(ctx["leader"]) + 4) % 4
	var winners: Array = v["winners"]
	if winners.is_empty():
		return {}
	if partner_played and int(v["win_seat"]) == p:
		return _pick(lowest(winners), "cover")
	if not partner_played:
		return _pick(highest(winners), "high")
	return {}


## Team has its bid: set the other team when it can still miss, else duck the trick.
static func _made_follow(ctx: Dictionary, v: Dictionary) -> Dictionary:
	var winners: Array = v["winners"]
	if not v["partner_wins"] and not winners.is_empty() and _opp_at_risk(ctx):
		return _pick(lowest(winners), "set")
	if not v["losers"].is_empty():
		return _pick(highest(v["losers"]), "duck")
	return _pick(lowest(winners), "cheap")


## True when the other team still needs tricks, can still make them, and the tricks left are few.
static func _opp_at_risk(ctx: Dictionary) -> bool:
	var seat: int = ctx["seat"]
	var t := (R.team(seat) + 1) % 2
	var need := R.contract(ctx["bids"], t) - R.counted_tricks(ctx["bids"], ctx["tricks"], t)
	var left := 13
	for n in ctx["tricks"]:
		left -= int(n)
	return need > 0 and need <= left and left - need <= SET_SLACK


## Partner is winning and the team still needs tricks: keep the partner's trick, or make it safe.
static func _help_partner(ctx: Dictionary, v: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var seen: Array = ctx["seen"]
	var win_card: int = v["win_card"]
	var led: int = v["led"]
	var safe: bool = v["last"] or is_master(win_card, hand, seen) \
		or (R.suit(win_card) == R.SPADE and not v["is_void"])
	var winners: Array = v["winners"]
	var losers: Array = v["losers"]
	var sure_over: Array = winners.filter(func(c: int) -> bool:
		return is_master(c, hand, seen) and R.suit(c) == led)
	if not safe and not sure_over.is_empty() and not _may_be_trumped(ctx, v):
		return _pick(lowest(sure_over), "safe")
	if not losers.is_empty():
		return _pick(_discard(hand, losers) if v["is_void"] else lowest(losers), "partner")
	return {}


## True when an opponent still to play has shown out of the suit led.
static func _may_be_trumped(ctx: Dictionary, v: Dictionary) -> bool:
	for i in range((v["trick"] as Array).size() + 1, 4):
		var s := R.seat_of(int(ctx["leader"]), i)
		if R.team(s) != R.team(int(ctx["seat"])) and int(v["led"]) in ctx["voids"][s]:
			return true
	return false


## Team needs tricks and the partner is not winning: take the trick as cheaply as it can be done.
static func _chase(ctx: Dictionary, v: Dictionary) -> Dictionary:
	var hand: Array = ctx["hand"]
	var seen: Array = ctx["seen"]
	var winners: Array = v["winners"]
	var losers: Array = v["losers"]
	if winners.is_empty():
		return _pick(lowest(v["legal"]), "lost")
	if v["is_void"]:
		return _pick(lowest(winners), "trump")
	if v["last"]:
		return _pick(lowest(winners), "win")
	var sure: Array = winners.filter(func(c: int) -> bool: return is_master(c, hand, seen))
	if not sure.is_empty():
		return _pick(lowest(sure), "boss")
	if v["trick"].size() == 2:
		return _pick(highest(winners), "third")
	if losers.is_empty():
		return _pick(lowest(winners), "cheap")
	return _pick(lowest(losers), "second")
