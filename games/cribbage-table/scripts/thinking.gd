extends RefCounted
## How the computer throws and pegs, and what the hint tells you. Pure and deterministic: the
## same cards give the same answer. It is handed only what a player at the table can see.
##
## A throw is worth the average of the four cards kept over every starter that can still be cut,
## plus or minus what the two cards are worth in the crib, depending on whose crib it is. A card
## in the pegging is worth its points less the answer the other player probably has.

const R = preload("res://scripts/rules.gd")

## The average crib by the two ranks thrown (ace first): your own crib, and the other player's.
## Made by tools/crib_table.py.
const CRIB_OWN := [
	[5.1, 4.0, 4.2, 5.2, 5.4, 3.7, 3.7, 3.7, 3.3, 3.3, 3.5, 3.2, 3.2],
	[4.0, 5.5, 6.7, 4.3, 5.3, 3.8, 3.7, 3.5, 3.5, 3.4, 3.6, 3.4, 3.4],
	[4.2, 6.7, 5.6, 4.6, 5.9, 3.6, 3.6, 3.8, 3.5, 3.4, 3.7, 3.4, 3.4],
	[5.2, 4.3, 4.6, 5.5, 6.3, 3.7, 3.6, 3.8, 3.6, 3.5, 3.7, 3.5, 3.4],
	[5.4, 5.3, 5.9, 6.3, 8.5, 6.5, 5.9, 5.4, 5.3, 6.4, 6.7, 6.4, 6.4],
	[3.7, 3.8, 3.6, 3.7, 6.5, 5.6, 4.7, 4.5, 4.9, 3.0, 3.3, 3.0, 3.0],
	[3.7, 3.7, 3.6, 3.6, 5.9, 4.7, 5.7, 6.4, 3.9, 3.0, 3.4, 3.1, 3.1],
	[3.7, 3.5, 3.8, 3.8, 5.4, 4.5, 6.4, 5.3, 4.6, 3.7, 3.3, 3.1, 3.1],
	[3.3, 3.5, 3.5, 3.6, 5.3, 4.9, 3.9, 4.6, 4.9, 4.0, 3.8, 2.9, 2.9],
	[3.3, 3.4, 3.4, 3.5, 6.4, 3.0, 3.0, 3.7, 4.0, 4.5, 4.3, 3.2, 2.7],
	[3.5, 3.6, 3.7, 3.7, 6.7, 3.3, 3.4, 3.3, 3.8, 4.3, 5.1, 4.5, 3.8],
	[3.2, 3.4, 3.4, 3.5, 6.4, 3.0, 3.1, 3.1, 2.9, 3.2, 4.5, 4.5, 3.2],
	[3.2, 3.4, 3.4, 3.4, 6.4, 3.0, 3.1, 3.1, 2.9, 2.7, 3.8, 3.2, 4.4],
]
const CRIB_OTHER := [
	[5.9, 4.8, 4.8, 5.7, 5.9, 4.6, 4.6, 4.6, 4.5, 4.3, 4.6, 4.3, 4.2],
	[4.8, 6.1, 7.1, 5.1, 6.1, 4.8, 4.7, 4.8, 4.6, 4.5, 4.8, 4.4, 4.3],
	[4.8, 7.1, 6.4, 5.7, 6.7, 4.5, 4.8, 4.8, 4.5, 4.5, 4.8, 4.4, 4.3],
	[5.7, 5.1, 5.7, 6.3, 7.0, 5.1, 4.6, 4.7, 4.5, 4.4, 4.6, 4.3, 4.2],
	[5.9, 6.1, 6.7, 7.0, 9.1, 7.3, 6.7, 6.1, 6.0, 7.2, 7.5, 7.1, 7.0],
	[4.6, 4.8, 4.5, 5.1, 7.3, 6.6, 5.9, 5.4, 5.9, 4.1, 4.4, 4.1, 4.0],
	[4.6, 4.7, 4.8, 4.6, 6.7, 5.9, 6.6, 7.1, 4.8, 4.1, 4.5, 4.2, 4.1],
	[4.6, 4.8, 4.8, 4.7, 6.1, 5.4, 7.1, 6.1, 5.3, 4.7, 4.5, 4.2, 4.1],
	[4.5, 4.6, 4.5, 4.5, 6.0, 5.9, 4.8, 5.3, 6.0, 5.2, 4.8, 4.0, 3.9],
	[4.3, 4.5, 4.5, 4.4, 7.2, 4.1, 4.1, 4.7, 5.2, 5.8, 5.3, 4.5, 3.7],
	[4.6, 4.8, 4.8, 4.6, 7.5, 4.4, 4.5, 4.5, 4.8, 5.3, 6.3, 5.3, 4.6],
	[4.3, 4.4, 4.4, 4.3, 7.1, 4.1, 4.2, 4.2, 4.0, 4.5, 5.3, 5.6, 4.3],
	[4.2, 4.3, 4.3, 4.2, 7.0, 4.0, 4.1, 4.1, 3.9, 3.7, 4.6, 4.3, 5.4],
]

## Fifteens, pairs and runs of five ranks, by the sorted ranks. The same few hundred hands come
## back all the time.
static var _known: Dictionary = {}


## Points of five ranks (1 to 13) without suits.
static func rank_points(ranks: Array) -> int:
	var a := ranks.duplicate()
	a.sort()
	var key := 0
	for r in a:
		key = key * 16 + int(r)
	if _known.has(key):
		return _known[key]
	var cards := a.map(func(r: int) -> int: return r - 1)
	var info: Dictionary = R.hand_points(cards.slice(0, 4), cards[4])
	var pts := int(info["fifteen"]) + int(info["pairs"]) + int(info["runs"])
	_known[key] = pts
	return pts


## The average count of four cards over every starter that is not among the six dealt.
static func average_hand(keep: Array, six: Array) -> float:
	var left: Array = []
	left.resize(14)
	left.fill(4)
	var suits := [13, 13, 13, 13]
	for c in six:
		left[R.rank(c)] -= 1
		suits[R.suit(c)] -= 1
	var ranks := keep.map(func(c: int) -> int: return R.rank(c))
	var sum := 0.0
	for r in range(1, 14):
		if left[r] > 0:
			sum += left[r] * rank_points(ranks + [r])
	for c in keep:
		if R.rank(c) == 11:
			sum += suits[R.suit(c)]  # his nobs
	var s0 := R.suit(keep[0])
	if keep.all(func(c: int) -> bool: return R.suit(c) == s0):
		sum += 4.0 * 46.0 + suits[s0]  # a flush, and one more when the starter matches
	return sum / 46.0


static func crib_worth(a: int, b: int, own: bool) -> float:
	var table: Array = CRIB_OWN if own else CRIB_OTHER
	return table[R.rank(a) - 1][R.rank(b) - 1]


## The fifteen throws from six cards, best first: {throw, hand, crib, net}. `own` when the crib
## is this player's.
static func throws(six: Array, own: bool) -> Array:
	var out: Array = []
	for i in six.size():
		for j in range(i + 1, six.size()):
			var keep := six.duplicate()
			keep.remove_at(j)
			keep.remove_at(i)
			var hand := average_hand(keep, six)
			var crib := crib_worth(six[i], six[j], own)
			out.append({"throw": [six[i], six[j]], "hand": hand, "crib": crib,
				"net": hand + crib if own else hand - crib, "at": out.size()})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return x["net"] > y["net"] if not is_equal_approx(x["net"], y["net"]) else x["at"] < y["at"])
	return out


static func discards(six: Array, own: bool) -> Array:
	return throws(six, own)[0]["throw"]


## The card to peg: {card, pts, code}; card -1 when none fits. `seen` holds every card this
## player has seen (dealt, starter, played), `others` how many cards the other player still holds.
static func choose(hand: Array, seq: Array, total: int, seen: Array, others: int) -> Dictionary:
	var legal: Array = R.legal(hand, total)
	if legal.is_empty():
		return {"card": -1, "pts": 0, "code": ""}
	var left: Array = []
	left.resize(14)
	left.fill(4)
	for c in seen:
		left[R.rank(c)] -= 1
	var best := -1
	var best_value := -99.0
	for c in legal:
		var value := R.peg_points(seq, c, total) - answer(seq + [c], total + R.value(c), left, others)
		# Between equals: a low card to lead with, and the high one gone first after that.
		value += (-0.03 if seq.is_empty() else 0.03) * R.value(c)
		if value > best_value + 0.0001:
			best = c
			best_value = value
	return {"card": best, "pts": R.peg_points(seq, best, total), "code": _code(legal, seq, best, total)}


## The points the other player's best answer brings on average, less the point for Go when
## there is no answer.
static func answer(seq: Array, total: int, left: Array, others: int) -> float:
	if others <= 0 or total == 31:
		return 0.0
	var unseen := 0
	for r in range(1, 14):
		unseen += maxi(0, left[r])
	if unseen <= 0:
		return 0.0
	var by_points: Array = []
	for r in range(1, 14):
		if left[r] > 0 and total + mini(10, r) <= 31:
			by_points.append([R.peg_points(seq, r - 1, total), 1.0 - pow(1.0 - float(left[r]) / unseen, others)])
	by_points.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var sum := 0.0
	var none := 1.0  # the chance that no better answer is held
	for a in by_points:
		sum += none * a[1] * a[0]
		none *= 1.0 - a[1]
	return sum - none


## Why this card, in the words of reason_text(). Each one is true of the cards on the table.
static func _code(legal: Array, seq: Array, c: int, total: int) -> String:
	var t := total + R.value(c)
	if legal.size() == 1:
		return "only"
	if R.peg_points(seq, c, total) > 0:
		return "points"
	if seq.is_empty() and R.value(c) < 5:
		return "low_lead"
	if t != 5 and t != 21:
		return "off"
	return "least"
