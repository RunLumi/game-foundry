extends RefCounted
## What happened in one hand: the deal, the cards passed and every trick, with the reason behind
## each computer card. Shown only when the hand is over, because a reason can give away cards.
## Plain data, saved inside the hand snapshot; anything malformed loads as "no log".

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")

## Reason codes from ai.gd, in words that fit any seat: the hint and the review share them.
const WHY := {
	"only": "The only card allowed.",
	"flush": "A spade below the queen may force the queen of spades out.",
	"low": "A low lead is less likely to win the trick.",
	"least": "The least risky lead left.",
	"drop": "The queen of spades goes under a higher spade.",
	"free": "Last to play and no points here, so the biggest safe card goes.",
	"under": "The highest card that stays under the winning one.",
	"must": "Any card here wins the trick, so the biggest safe one goes.",
	"cheap": "Every card wins for now, so the lowest safe one goes.",
	"queen": "No card of the suit led, so the queen of spades goes.",
	"shed": "This high spade goes before the queen of spades can land on it.",
	"heart": "No card of the suit led, so the highest heart goes.",
	"spare": "No card of the suit led, so a spare card goes.",
	"stop": "Taken on purpose: these points stop a moon shot.",
	"keep": "Points stay in hand: one player has every point so far.",
	"give": "Points for another player here stop the moon shot.",
}


static func fresh(hands: Array, dir: int) -> Dictionary:
	return {"hands": hands.duplicate(true), "dir": dir, "passed": [], "tricks": [], "why": []}


static func set_passes(log: Dictionary, passes: Array) -> void:
	if not log.is_empty():
		log["passed"] = passes.duplicate(true)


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


## Four lists of `n` different cards, or null.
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


## A saved log, checked: a full deck, three passed cards from each hand, tricks of real cards.
static func valid(v: Variant) -> Dictionary:
	if not (v is Dictionary) or v.is_empty():
		return {}
	var hands: Variant = _four(v.get("hands"), 13)
	var dir: Variant = _ints([v.get("dir")], 0, 3, 1, 1)
	var why: Variant = _codes(v.get("why"), 4)
	if hands == null or dir == null or why == null or not (v.get("tricks") is Array) or v["tricks"].size() > 13:
		return {}
	var passed: Variant = v.get("passed")
	if not (passed is Array):
		return {}
	if not passed.is_empty():
		passed = _four(v.get("passed"), R.PASS_COUNT)
		if passed == null:
			return {}
		for s in 4:
			for c in passed[s]:
				if not c in hands[s]:
					return {}
	var tricks: Array = []
	var seen := {}
	for t in v["tricks"]:
		if not (t is Dictionary):
			return {}
		var cards: Variant = _ints(t.get("cards"), 0, 51, 4, 4)
		var leader: Variant = _ints([t.get("leader")], 0, 3, 1, 1)
		var winner: Variant = _ints([t.get("winner")], 0, 3, 1, 1)
		var codes: Variant = _codes(t.get("why"), 4)
		if cards == null or leader == null or winner == null or codes == null or codes.size() != 4:
			return {}
		if winner[0] != R.seat_of(leader[0], R.winning_index(cards)):
			return {}
		for c in cards:
			seen[c] = true
		tricks.append({"cards": cards, "leader": leader[0], "winner": winner[0], "why": codes})
	if seen.size() != tricks.size() * 4:
		return {}
	return {"hands": hands, "dir": dir[0], "passed": passed, "tricks": tricks, "why": why}
