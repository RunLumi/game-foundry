extends RefCounted
## One hand's count as named lines with the cards each line uses, so that the table can light
## them one line at a time and the last-hand sheet can print them again. The points come from
## rules.gd; the lines always add up to its total.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")


## [{label, pts, cards}] for four cards and the starter; one line with 0 points when nothing scores.
static func lines(hand: Array, starter: int, crib: bool = false) -> Array:
	if hand.size() != 4 or starter < 0:
		return [{"label": I18n.t("No points"), "pts": 0, "cards": []}]
	var info: Dictionary = R.hand_points(hand, starter, crib)
	var all: Array = hand + [starter]
	var out: Array = []
	if info["fifteen"] > 0:
		var n := int(info["fifteen"]) / 2
		out.append(_line(I18n.t("Fifteen") if n == 1 else I18n.t("Fifteen, %d times") % n, info["fifteen"], _fifteen_cards(all)))
	if info["pairs"] > 0:
		out.append(_line(_pair_label(all), info["pairs"], _pair_cards(all)))
	if info["runs"] > 0:
		var run := _run(all)
		var n: int = run["times"]
		out.append(_line(I18n.t("Run of %d") % run["length"] if n == 1 else I18n.t("Run of %d, %d times") % [run["length"], n], info["runs"], run["cards"]))
	if info["flush"] > 0:
		out.append(_line(I18n.t("Flush"), info["flush"], all if info["flush"] == 5 else hand.duplicate()))
	if info["nobs"] > 0:
		var jack: Array = hand.filter(func(c: int) -> bool: return R.rank(c) == 11 and R.suit(c) == R.suit(starter))
		out.append(_line(I18n.t("Jack of the starter's suit"), info["nobs"], jack + [starter]))
	return out if not out.is_empty() else [_line(I18n.t("No points"), 0, [])]


static func _line(label: String, pts: int, cards: Array) -> Dictionary:
	return {"label": label, "pts": pts, "cards": cards}


## Every group of the five cards, as lists of cards.
static func _groups(all: Array) -> Array:
	var out: Array = []
	for mask in range(1, 32):
		var g: Array = []
		for i in 5:
			if mask & (1 << i):
				g.append(all[i])
		out.append(g)
	return out


static func _join(groups: Array) -> Array:
	var out: Array = []
	for g in groups:
		for c in g:
			if not c in out:
				out.append(c)
	return out


static func _fifteen_cards(all: Array) -> Array:
	return _join(_groups(all).filter(func(g: Array) -> bool:
		return g.reduce(func(sum: int, c: int) -> int: return sum + R.value(c), 0) == 15))


static func _pair_cards(all: Array) -> Array:
	return all.filter(func(c: int) -> bool:
		return all.any(func(d: int) -> bool: return d != c and R.rank(d) == R.rank(c)))


static func _pair_label(all: Array) -> String:
	var cards := _pair_cards(all)
	var ranks := {}
	for c in cards:
		ranks[R.rank(c)] = true
	if ranks.size() > 1:
		return I18n.t("Two pairs") if cards.size() == 4 else I18n.t("Three of a kind and a pair")
	return I18n.t(["Pair", "Three of a kind", "Four of a kind"][cards.size() - 2])


## The longest runs: {length, times, cards}.
static func _run(all: Array) -> Dictionary:
	var best: Array = []
	for g in _groups(all):
		if g.size() < 3 or (not best.is_empty() and g.size() < best[0].size()):
			continue
		var ranks: Array = g.map(func(c: int) -> int: return R.rank(c))
		ranks.sort()
		var steps := range(1, ranks.size()).all(func(i: int) -> bool: return ranks[i] == ranks[i - 1] + 1)
		if not steps:
			continue
		if not best.is_empty() and g.size() > best[0].size():
			best = []
		best.append(g)
	return {"length": best[0].size(), "times": best.size(), "cards": _join(best)}
