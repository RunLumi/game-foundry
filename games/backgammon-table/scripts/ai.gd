extends RefCounted
## The computer. Every level looks at every full way to play its roll and asks the judge
## (judge.gd) how good each one leaves it. The levels differ only in how clearly they see:
## each estimate is blurred by a fixed amount, from a lot (Beginner) to nothing (Hard).
## It plays from the visible position only and never reads the dice before they are thrown.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Judge = preload("res://scripts/judge.gd")

const LEVELS := ["Beginner", "Easy", "Medium", "Hard"]
## Spread of the blur, in chances of winning. Measured in tests/test_levels.gd.
const BLUR := [0.32, 0.13, 0.05, 0.0]


## Every distinct way to play the roll, best first for the side to move:
## [{steps, st, v}], where v is that side's chance to win afterwards.
static func ranked(st: Dictionary) -> Array:
	var side: int = st["turn"]
	var out: Array = []
	for p in R.plays(st):
		var b: Array = p["st"]["b"]
		out.append({"steps": p["steps"], "st": p["st"], "v": Judge.value(b[side], b[1 - side])})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["v"] > y["v"])
	return out


## The steps to play for the side to move, in order. `list` is ranked(st) when already known.
static func choose(st: Dictionary, level: int, list: Array = []) -> Array:
	var plays := list if not list.is_empty() else ranked(st)
	if plays.is_empty():
		return []
	var blur: float = BLUR[clampi(level, 0, BLUR.size() - 1)]
	if blur == 0.0 or plays.size() == 1:
		return plays[0]["steps"]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([int(st["seed"]), int(st["rolls"]), int(st["turn"]), 77])
	var best: Dictionary = plays[0]
	var best_v := -INF
	for p in plays:
		var v: float = float(p["v"]) + rng.randfn(0.0, blur)
		if v > best_v:
			best_v = v
			best = p
	return best["steps"]


# ── hint ────────────────────────────────────────────────────────────────────
## The first step of the strongest play the judge finds, with a one-sentence reason.
static func hint(st: Dictionary) -> Dictionary:
	var steps := choose(st, LEVELS.size() - 1)
	if steps.is_empty():
		return {}
	return named(st, steps[0])


static func named(st: Dictionary, s: Dictionary) -> Dictionary:
	return {"from": s["from"], "to": s["to"], "die": s["die"], "why": explain(st, s)}


## How many of the 36 throws let the other side hit my lone checker on point p. Checked against
## a walk through the real rules in tests/test_hint_audit.gd.
static func shots(me: Array, opp: Array, p: int) -> int:
	var n := 0
	for a in range(1, 7):
		for b in range(1, 7):
			var orders: Array = [[a, b], [b, a]] if a != b else [[a, a, a, a]]
			if orders.any(func(o: Array) -> bool: return _order_hits(me, opp, 25 - p, o)):
				n += 1
	return n


## Can the other side hit on its point `target` playing its dice in this order? Every checker on
## the bar enters first; then one checker walks on, and none of its stops may be blocked.
static func _order_hits(me: Array, opp: Array, target: int, order: Array) -> bool:
	var o := opp.duplicate()
	var used := 0
	while int(o[25]) > 0:
		if used == order.size():
			return false
		var enter: int = 25 - int(order[used])
		if int(me[25 - enter]) >= 2:
			return false
		if enter == target:
			return true
		o[25] -= 1
		o[enter] += 1
		used += 1
	var reach := 0
	for k in range(used, order.size()):
		reach += int(order[k])
		var at := target + reach
		if at > 24 or int(o[at]) == 0:
			continue
		var open := true
		for j in range(used, k):
			at -= int(order[j])
			open = open and int(me[25 - at]) < 2
		if open:
			return true
	return false


## One true sentence about this step.
static func explain(st: Dictionary, s: Dictionary) -> String:
	var side: int = st["turn"]
	var me: Array = st["b"][side]
	var opp: Array = st["b"][1 - side]
	var to: int = s["to"]
	var from: int = s["from"]
	if s["hit"]:
		return I18n.t("It hits the computer's lone checker and sends it to the bar.")
	if to == 0:
		return I18n.t("It bears a checker off. That one is safe for good.")
	if from == R.BAR:
		return I18n.t("It brings your checker back in from the bar.")
	if int(me[to]) == 1:
		return I18n.t("It makes a point: two checkers together cannot be hit.")
	if int(me[to]) >= 2:
		return I18n.t("It joins a point you already hold, where it is safe.")
	if int(me[from]) == 1 and shots(me, opp, from) > _shots_after(me, opp, from, to):
		return I18n.t("It moves a lone checker to where fewer throws can hit it.")
	if to <= 6 and from > 6:
		return I18n.t("It brings a checker into your home board.")
	if from >= 19 and from == Judge.rear(me):
		return I18n.t("It starts your last checker on its way home.")
	if _shots_after(me, opp, from, to) == 0:
		return I18n.t("It moves forward to where no throw can hit it.")
	return I18n.t("It takes a small risk now for a better place later.")


static func _shots_after(me: Array, opp: Array, from: int, to: int) -> int:
	var after := me.duplicate()
	after[from] -= 1
	after[to] += 1
	return shots(after, opp, to)
