extends RefCounted
## The hand that was just counted, kept for the "last hand" sheet and saved with the game: the
## four cards each side kept, the crib (your two cards first), the starter, who dealt, and how
## many of the three counts took place before the match ended. Made only once a hand is over.

const Thinking = preload("res://scripts/thinking.gd")


static func make(kept: Array, crib: Array, starter: int, dealer: int, counts: int) -> Dictionary:
	return {"kept": kept.duplicate(true), "crib": crib.duplicate(), "starter": starter, "dealer": dealer, "counts": counts}


## A saved record, or {} when anything about it is wrong.
static func valid(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	var kept: Variant = v.get("kept")
	if not (kept is Array) or kept.size() != 2:
		return {}
	var a := _cards(kept[0])
	var b := _cards(kept[1])
	var crib := _cards(v.get("crib"))
	var starter := _whole(v.get("starter"), 0, 51)
	var dealer := _whole(v.get("dealer"), 0, 1)
	var counts := _whole(v.get("counts"), 1, 3)
	if a.size() != 4 or b.size() != 4 or crib.size() != 4 or mini(starter, mini(dealer, counts)) < 0:
		return {}
	var seen := {}
	for c in a + b + crib + [starter]:
		seen[c] = true
	return make([a, b], crib, starter, dealer, counts) if seen.size() == 13 else {}


## Your throw among the fifteen possible ones: {place, options}, options best first (see
## thinking.gd). Throws of equal worth share the better place.
static func throw_report(h: Dictionary) -> Dictionary:
	var mine: Array = h["crib"].slice(0, 2)
	var six: Array = h["kept"][0] + mine
	six.sort()
	var options: Array = Thinking.throws(six, h["dealer"] == 0)
	var net := 0.0
	var at := 0
	for i in options.size():
		var t: Array = options[i]["throw"]
		if mine[0] in t and mine[1] in t:
			net = options[i]["net"]
			at = i
	var place := 1
	for o in options:
		if o["net"] > net + 0.05:  # less than the sheet can show is no difference
			place += 1
	return {"place": place, "at": at, "options": options}


static func _cards(v: Variant) -> Array:
	if not (v is Array):
		return []
	var out: Array = []
	for x in v:
		var c := _whole(x, 0, 51)
		if c < 0:
			return []
		out.append(c)
	return out


## A whole number in lo..hi, or -1.
static func _whole(v: Variant, lo: int, hi: int) -> int:
	if not (v is int or v is float) or float(v) != floorf(float(v)) or v < lo or v > hi:
		return -1
	return int(v)
