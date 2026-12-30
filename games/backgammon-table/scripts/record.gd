extends RefCounted
## What decided a game. After every turn the judge's estimate of your chance to win moves, and
## the move splits exactly in two: what the dice did (the best this roll allowed, against the
## estimate before it was thrown) and what the player gave away (the best this roll allowed,
## against what was played). Added up over a game:
##     50 + dice + your moves + the computer's moves = 100 if you won, 0 if you lost.
## Pure functions; a record is a Dictionary that is saved with the game.

const R = preload("res://scripts/rules.gd")
## A turn is worth going back to from this loss on (chances to win).
const WORTH := 0.03


static func fresh() -> Dictionary:
	return {"p": 0.5, "turns": 0, "dice": 0.0, "mine": 0.0, "theirs": 0.0, "worst": {}}


## Adds a finished turn. `before` is the state right after the roll, `best` and `played` the
## mover's chances after the strongest play and after the play made, `steps` the strongest play.
static func add(rec: Dictionary, side: int, best: float, played: float, before: Dictionary, steps: Array) -> Dictionary:
	var n := rec.duplicate(true)
	n["turns"] = int(n["turns"]) + 1
	best = maxf(best, played)
	var pre: float = n["p"] if side == 0 else 1.0 - float(n["p"])
	var dir := 1.0 if side == 0 else -1.0
	n["dice"] += dir * (best - pre)
	var loss := best - played
	if side == 0:
		n["mine"] -= loss
		if loss >= WORTH and loss > float((n["worst"] as Dictionary).get("loss", 0.0)):
			n["worst"] = {"loss": loss, "turn": n["turns"], "state": R.copy(before), "steps": steps.duplicate(true)}
	else:
		n["theirs"] += loss
	n["p"] = played if side == 0 else 1.0 - played
	return n


## [dice, your moves, computer's moves] in whole chances out of 100 that add up to the result:
## +50 for a win, -50 for a loss. The rounding rest goes to the dice.
static func shares(rec: Dictionary) -> Array:
	var mine := roundi(float(rec["mine"]) * 100.0)
	var theirs := roundi(float(rec["theirs"]) * 100.0)
	var end := roundi(float(rec["p"]) * 100.0) - 50
	return [end - mine - theirs, mine, theirs]


static func _num(v: Variant) -> bool:
	return (v is float or v is int) and is_finite(float(v))


## A saved record, or {} when it is missing or damaged (then no breakdown is shown).
static func parse(v: Variant) -> Dictionary:
	if not (v is Dictionary):
		return {}
	for k in ["p", "turns", "dice", "mine", "theirs"]:
		if not _num(v.get(k)):
			return {}
	if absf(0.5 + float(v["dice"]) + float(v["mine"]) + float(v["theirs"]) - float(v["p"])) > 0.01:
		return {}
	var out := {"p": clampf(v["p"], 0.0, 1.0), "turns": maxi(0, int(v["turns"])), "dice": float(v["dice"]),
		"mine": float(v["mine"]), "theirs": float(v["theirs"]), "worst": {}}
	var w: Variant = v.get("worst")
	if w is Dictionary and _num(w.get("loss")) and _num(w.get("turn")) and R.valid(w.get("state")) and w.get("steps") is Array:
		var state := R.normalised(w["state"])
		var steps: Array = []
		var at := state
		for s in w["steps"]:
			if not (s is Dictionary and _num(s.get("from")) and _num(s.get("to")) and _num(s.get("die"))):
				return out
			var step := {"from": int(s["from"]), "to": int(s["to"]), "die": int(s["die"]), "hit": s.get("hit") == true}
			if not R.is_legal(at, step):
				return out
			steps.append(step)
			at = R.apply_step(at, step)
		if not steps.is_empty() and state["turn"] == 0:
			out["worst"] = {"loss": float(w["loss"]), "turn": int(w["turn"]), "state": state, "steps": steps}
	return out


# ── the count of all dice ───────────────────────────────────────────────────
static func no_dice() -> Array:
	return [[0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0]]


## Adds one throw. Each side's row holds the six faces, then throws, then doubles.
static func count_throw(tally: Array, side: int, dice: Array) -> Array:
	var n := tally.duplicate(true)
	for d in dice:
		n[side][int(d) - 1] += 1
	n[side][6] += 1
	if dice[0] == dice[1]:
		n[side][7] += 1
	return n


static func parse_dice(v: Variant) -> Array:
	var out := no_dice()
	if not (v is Array and v.size() == 2):
		return out
	for s in 2:
		if not (v[s] is Array and v[s].size() == 8):
			return no_dice()
		for i in 8:
			if not _num(v[s][i]) or v[s][i] < 0:
				return no_dice()
			out[s][i] = int(v[s][i])
	return out
