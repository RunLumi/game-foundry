extends RefCounted
## What happened in one hand: the deal, every call and every trick, with the reason the computer
## had for each choice. Shown only when the hand is over, because a reason can give away cards.
## Plain data, saved inside the hand snapshot; anything malformed loads as "no log".

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

## Reason codes from ai.gd, in words that fit any seat.
const WHY := {
	"only": "It was the only card allowed.",
	"pull": "The highest trump left, led to draw out the other trumps.",
	"cash": "Nothing left in this suit could beat it.",
	"help": "The caller's partner leads trump to help.",
	"top": "The highest trump left.",
	"short": "A lead from the shortest suit, keeping the trumps.",
	"low": "Only trumps left, so the lowest one leads.",
	"partner": "The partner was winning, so a low card is enough.",
	"cant": "This trick could not be won, so the good cards stay in hand.",
	"cheap": "The lowest card that takes the lead.",
	"sure": "No card left could beat it.",
	"ruff": "No card of the suit led, so a low trump takes it.",
}


static func fresh(hands: Array, kitty: Array, dealer: int) -> Dictionary:
	return {"hands": hands.duplicate(true), "kitty": kitty.duplicate(), "dealer": dealer, "calls": [], "tricks": [], "why": []}


static func add_call(log: Dictionary, seat: int, suit: int, alone: bool) -> void:
	if not log.is_empty():
		log["calls"].append([seat, suit, 1 if alone else 0])


## `code` is a key of WHY, or "" for the player's own card.
static func add_card(log: Dictionary, code: String) -> void:
	if not log.is_empty():
		log["why"].append(code)


static func add_trick(log: Dictionary, cards: Array, seats: Array, winner: int) -> void:
	if log.is_empty():
		return
	log["tricks"].append({"cards": cards.duplicate(), "seats": seats.duplicate(), "winner": winner, "why": log["why"].duplicate()})
	log["why"] = []


static func why_text(code: String) -> String:
	return I18n.t(WHY[code]) if WHY.has(code) else ""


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


## A saved log, checked: a full deck in four hands of five and the kitty, and tricks of real cards.
static func valid(v: Variant) -> Dictionary:
	if not (v is Dictionary) or v.is_empty() or not (v.get("hands") is Array) or v["hands"].size() != 4:
		return {}
	var hands: Array = []
	var all := {}
	for h in v["hands"]:
		var cards: Variant = _ints(h, 0, R.DECK_SIZE - 1, R.HAND_SIZE, R.HAND_SIZE)
		if cards == null:
			return {}
		hands.append(cards)
	var kitty: Variant = _ints(v.get("kitty"), 0, R.DECK_SIZE - 1, 4, 4)
	var dealer: Variant = _ints([v.get("dealer")], 0, 3, 1, 1)
	var why: Variant = _codes(v.get("why"), 4)
	if kitty == null or dealer == null or why == null or not (v.get("calls") is Array) or not (v.get("tricks") is Array):
		return {}
	for h in hands + [kitty]:
		for c in h:
			all[c] = true
	if all.size() != R.DECK_SIZE or v["calls"].size() > 8 or v["tricks"].size() > R.HAND_SIZE:
		return {}
	var calls: Array = []
	for c in v["calls"]:
		var one: Variant = _ints(c, -1, 3, 3, 3)
		if one == null or one[0] < 0:
			return {}
		calls.append(one)
	var tricks: Array = []
	for t in v["tricks"]:
		if not (t is Dictionary):
			return {}
		var cards: Variant = _ints(t.get("cards"), 0, R.DECK_SIZE - 1, 3, 4)
		var seats: Variant = _ints(t.get("seats"), 0, 3, 3, 4)
		var winner: Variant = _ints([t.get("winner")], 0, 3, 1, 1)
		var codes: Variant = _codes(t.get("why"), 4)
		if cards == null or seats == null or winner == null or codes == null or cards.size() != seats.size() or codes.size() != cards.size() or not winner[0] in seats:
			return {}
		tricks.append({"cards": cards, "seats": seats, "winner": winner[0], "why": codes})
	return {"hands": hands, "kitty": kitty, "dealer": dealer[0], "calls": calls, "tricks": tricks, "why": why}
