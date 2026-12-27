extends RefCounted
## What happened in one hand: the deal, the bids and every trick, with the reason behind each
## computer card. Shown only when the hand is over, because a reason can give away cards.
## Plain data, saved inside the hand snapshot; anything malformed loads as "no log".

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

## Reason codes from ai.gd, in words that fit any seat: the hint and the review share them.
const WHY := {
	"only": "The only card allowed.",
	"nil_lead": "A low lead, to stay out of tricks for a Nil.",
	"shield": "A high card leads, to cover a partner's Nil.",
	"boss": "No higher card of this suit is left.",
	"low": "A low lead from the longest suit keeps the winners back.",
	"soft": "A low lead is less likely to win the trick.",
	"rest": "The least risky lead left.",
	"probe": "A low lead, so that the Nil bidder may have to win.",
	"under": "It stays under the winning card, to keep a Nil.",
	"below": "The highest card that stays under the winning one.",
	"over": "Every card wins here, so the highest goes.",
	"cover": "It takes the trick away from a partner's Nil.",
	"high": "It plays high, so that the Nil partner can stay under it.",
	"leave": "It stays low, so that the Nil bidder keeps this trick.",
	"duck": "The bid is made, so this card avoids a bag.",
	"cheap": "Every card wins here, so the lowest goes.",
	"safe": "It makes a partner's trick safe: no higher card is left.",
	"partner": "A partner is winning this trick already.",
	"lost": "No card here can win, so a low one goes.",
	"win": "It wins the trick as cheaply as possible.",
	"trump": "No card of the suit led, so a spade takes the trick.",
	"third": "Third to play goes high, to force out higher cards.",
	"second": "Second to play goes low and waits.",
	"set": "The other team can still miss its bid, so this takes the trick.",
}


static func fresh(hands: Array, dealer: int) -> Dictionary:
	return {"hands": hands.duplicate(true), "bids": [], "dealer": dealer, "tricks": [], "why": []}


static func set_bids(log: Dictionary, bids: Array) -> void:
	if not log.is_empty():
		log["bids"] = bids.duplicate(true)


## `code` is a key of WHY, or "" for the player's own card.
static func add_card(log: Dictionary, code: String) -> void:
	if not log.is_empty():
		log["why"].append(code)


static func add_trick(log: Dictionary, cards: Array, leader: int, winner: int) -> void:
	if log.is_empty():
		return
	log["tricks"].append({"cards": cards.duplicate(), "leader": leader, "winner": winner, "why": log["why"].duplicate()})
	log["why"] = []


static func why_text(code: String) -> String:
	return I18n.t(WHY[code]) if WHY.has(code) else ""


## Whole numbers from `v` in lo..hi, between size_lo and size_hi items long, or null.
static func _ints(v: Variant, lo: int, hi: int, size_lo: int, size_hi: int) -> Variant:
	if not (v is Array) or v.size() < size_lo or v.size() > size_hi:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or float(x) != floorf(float(x)) or x < lo or x > hi:
			return null
		out.append(int(x))
	return out


static func _codes(v: Variant, size_hi: int) -> Variant:
	if not (v is Array) or v.size() > size_hi:
		return null
	for x in v:
		if not (x is String) or (x != "" and not WHY.has(x)):
			return null
	return v.duplicate()


## Four hands of `n` cards each, all different, or null.
static func _four(v: Variant, n: int) -> Variant:
	if not (v is Array) or v.size() != 4:
		return null
	var out: Array = []
	var all := {}
	for h in v:
		var cards: Variant = _ints(h, 0, 51, n, n)
		if cards == null:
			return null
		out.append(cards)
		for c in cards:
			all[c] = true
	return out if all.size() == n * 4 else null


## A saved log, checked: a full deck dealt in four hands of 13, bids made, and tricks of real
## cards, each held by the seat that played it. Returns a fresh copy, or {} when anything is off.
static func valid(v: Variant) -> Dictionary:
	if not (v is Dictionary) or v.is_empty():
		return {}
	var hands: Variant = _four(v.get("hands"), 13)
	var bids: Variant = _bids(v.get("bids"))
	var dealer: Variant = _ints([v.get("dealer")], 0, 3, 1, 1)
	var why: Variant = _codes(v.get("why"), 4)
	if hands == null or bids == null or dealer == null or why == null:
		return {}
	if not (v.get("tricks") is Array) or v["tricks"].size() > 13:
		return {}
	var tricks: Array = []
	var seen := {}
	for t in v["tricks"]:
		var trick: Variant = _trick(t, hands, seen)
		if trick == null:
			return {}
		tricks.append(trick)
	if seen.size() != tricks.size() * 4:
		return {}
	return {"hands": hands, "bids": bids, "dealer": dealer[0], "tricks": tricks, "why": why}


## Empty while bids are still open, otherwise four whole numbers from 0 to 13.
static func _bids(v: Variant) -> Variant:
	if not (v is Array):
		return null
	if v.is_empty():
		return []
	return _ints(v, 0, 13, 4, 4)


## One checked trick, with its cards recorded in `seen`; null when it does not hold together.
static func _trick(t: Variant, hands: Array, seen: Dictionary) -> Variant:
	if not (t is Dictionary):
		return null
	var cards: Variant = _ints(t.get("cards"), 0, 51, 4, 4)
	var leader: Variant = _ints([t.get("leader")], 0, 3, 1, 1)
	var winner: Variant = _ints([t.get("winner")], 0, 3, 1, 1)
	var codes: Variant = _codes(t.get("why"), 4)
	if cards == null or leader == null or winner == null or codes == null or codes.size() != 4:
		return null
	if winner[0] != R.seat_of(leader[0], R.winning_index(cards)):
		return null
	var distinct := {}
	for i in 4:
		var seat: int = R.seat_of(leader[0], i)
		if not cards[i] in hands[seat]:
			return null
		distinct[cards[i]] = true
	if distinct.size() != 4:
		return null
	for c in cards:
		seen[c] = true
	return {"cards": cards, "leader": leader[0], "winner": winner[0], "why": codes}
