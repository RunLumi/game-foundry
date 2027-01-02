extends RefCounted
## The tally: what each seat was dealt in its first five cards, counted since install. Plain counts.
## Pure: the screens keep the dictionary in the save file and call add_hand once per dealt hand.
##
## Tally.empty() -> {"v": 1, "hands": [0, 0], "trump_aces": [0, 0], "marriages": [0, 0],
##                   "royal_marriages": [0, 0], "points": [0, 0]}      every list is [seat 0, seat 1]
##   trump_aces       hands in which that seat's first five held the ace of trumps
##   marriages        king-and-queen pairs in the first five, every suit, the trump suit included
##   royal_marriages  of those, the pairs in the trump suit
##   points           sum of the card points of the first five (mean = Tally.mean_points)
## Tally.add_hand(tally, pack, dealer) -> new tally      Tally.mean_points(tally, seat) -> float
## Tally.first_five(pack, dealer) -> [Array, Array]      Tally.facts(five, trump_suit) -> Dictionary

const Deal = preload("res://scripts/deal.gd")
const _POINTS: Array[int] = [2, 3, 4, 10, 11]


static func empty() -> Dictionary:
	return {"v": 1, "hands": [0, 0], "trump_aces": [0, 0], "marriages": [0, 0],
		"royal_marriages": [0, 0], "points": [0, 0]}


static func first_five(pack: Array, dealer: int) -> Array:
	return Deal.layout(pack, dealer)["hands"]


static func facts(five: Array, trump_suit: int) -> Dictionary:
	var f := {"trump_ace": 0, "marriages": 0, "royal_marriages": 0, "points": 0}
	for c: int in five:
		f["points"] += _POINTS[c % 5]
	if five.has(trump_suit * 5 + 4):
		f["trump_ace"] = 1
	for s in 4:
		if five.has(s * 5 + 1) and five.has(s * 5 + 2):
			f["marriages"] += 1
			if s == trump_suit:
				f["royal_marriages"] += 1
	return f


static func add_hand(tally: Dictionary, pack: Array, dealer: int) -> Dictionary:
	var out: Dictionary = tally.duplicate(true)
	var fives: Array = first_five(pack, dealer)
	var trump_suit: int = int(pack[6]) / 5
	for seat in 2:
		var f := facts(fives[seat], trump_suit)
		out["hands"][seat] = int(out["hands"][seat]) + 1
		out["trump_aces"][seat] = int(out["trump_aces"][seat]) + int(f["trump_ace"])
		out["marriages"][seat] = int(out["marriages"][seat]) + int(f["marriages"])
		out["royal_marriages"][seat] = int(out["royal_marriages"][seat]) + int(f["royal_marriages"])
		out["points"][seat] = int(out["points"][seat]) + int(f["points"])
	return out


static func mean_points(tally: Dictionary, seat: int) -> float:
	var n := int(tally["hands"][seat])
	return 0.0 if n == 0 else float(tally["points"][seat]) / float(n)
