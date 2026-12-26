extends RefCounted
## The computers at the Mexican Train table, the longest-train plan and the hints. A computer
## reads its own hand, the trains, the flags and nothing else: never a hidden tile.

const T = preload("res://scripts/train_rules.gd")
## The search for the longest train stops after this many steps; long hands get a good train
## instead of the best one, and a phone never waits.
const STEPS := 4000


## The longest train the hand can make from number `from` (the heavier of two equally long):
## tile ids in playing order. A double must be followed by its cover, or end the train.
static func longest(hand: Array, from: int) -> Array:
	var best := {"run": [], "pips": -1, "steps": 0}
	var tiles: Array = hand.duplicate()
	tiles.sort_custom(func(a: int, b: int) -> bool: return T.pips(a) > T.pips(b) or (T.pips(a) == T.pips(b) and a < b))
	_grow(tiles, from, [], 0, best)
	return best["run"]


static func _grow(left: Array, from: int, run: Array, weight: int, best: Dictionary) -> void:
	best["steps"] += 1
	if run.size() > (best["run"] as Array).size() or (run.size() == (best["run"] as Array).size() and weight > int(best["pips"])):
		best["run"] = run.duplicate()
		best["pips"] = weight
	for t in left:
		if best["steps"] > STEPS:
			return
		if T.has(t, from):
			var rest := left.duplicate()
			rest.erase(t)
			_grow(rest, T.other(t, from), run + [t], weight + T.pips(t), best)


## The best play {"tile", "train", "plan"} or {}. "relaxed" lays its heaviest tile; "sharp"
## keeps its longest train for itself and sends the other tiles to the trains of others.
static func choose(st: Dictionary, who: int, level: String = "relaxed") -> Dictionary:
	var plays := T.legal_plays(st, who)
	if plays.is_empty():
		return {}
	var hand: Array = st["hands"][who]
	var plan: Array = longest(hand, T.end_of(st, who)) if level == "sharp" else []
	var best: Dictionary = {}
	var best_score := -100000.0
	for p in plays:
		var s := _sharp(st, who, p, plan) if level == "sharp" else _relaxed(st, who, p)
		if s > best_score:
			best_score = s
			best = p
	return {"tile": best["tile"], "train": best["train"], "plan": plan}


static func _relaxed(st: Dictionary, who: int, p: Dictionary) -> float:
	var s := 10.0 * T.pips(p["tile"])
	if p["train"] == who:
		s += 30.0 if st["open"][who] else 5.0
	return s


static func _sharp(st: Dictionary, who: int, p: Dictionary, plan: Array) -> float:
	var t: int = p["tile"]
	var hand: Array = st["hands"][who]
	var s := 2.0 * T.pips(t)
	if hand.size() == 1:
		return 10000.0
	var after: Array = hand.duplicate()
	after.erase(t)
	if T.is_double(t):
		# A double it can cover at once is a free turn; one it cannot cover costs a draw and
		# opens its train, so it waits while there is something else to do.
		s += 40.0 if after.any(func(o: int) -> bool: return T.has(o, T.low(t))) else -25.0
	if p["train"] == who:
		if plan.is_empty() or t != plan[0]:
			s -= 30.0  # it would break up the longest train
		if st["open"][who]:
			s += 35.0  # closes its train
		return s
	if t in plan:
		return s - 45.0
	return s + 30.0


## One turn's worth of thinking for a hint: what to do and one plain sentence why.
static func hint(st: Dictionary, who: int) -> Dictionary:
	if T.can_draw(st, who):
		return {"kind": "draw", "why": _t("None of your tiles fits a train you may use. Draw one tile.")}
	var p := choose(st, who, "sharp")
	if p.is_empty():
		return {"kind": "pass", "why": _t("Nothing fits. Pass: your train opens to everyone until you play on it again.")}
	var tile := T.name_of(p["tile"])
	var why := _t("Play the %s here: your longest train does not need it.") % tile
	if (st["hands"][who] as Array).size() == 1:
		why = _t("Play the %s: it is your last tile.") % tile
	elif int(st["must"]) >= 0:
		why = _t("Cover the double with the %s. Nothing else may be played before that.") % tile
	elif p["train"] == who and st["open"][who]:
		why = _t("Play the %s on your train: that closes it to the others.") % tile
	elif p["train"] == who and not (p["plan"] as Array).is_empty() and p["plan"][0] == p["tile"]:
		why = _t("Play the %s on your train: it starts the longest run you can make.") % tile
	elif p["train"] == who or p["tile"] in p["plan"]:
		why = _t("Play the %s: the best tile that fits now.") % tile
	return {"kind": "play", "tile": p["tile"], "train": p["train"], "why": why}


static func _t(text: String) -> String:
	return String(TranslationServer.translate(text))
