extends RefCounted
## The others at the table. Each is given its own dice, how many dice everybody has and what has been said, and
## nothing else: `view()` is all they ever get. What differs is how much they want to be right, how much they
## believe the others, and how often they make a fish bigger than it was.

const Odds = preload("res://scripts/odds.gd")

const WHO := ["maud", "olaf", "rita"]
const NAMES := {"maud": "Maud", "olaf": "Olaf", "rita": "Rita"}
## sure: how likely a claim of their own must be; trust: how much a claim of somebody else counts;
## nerve: how likely an old claim must be before they let it pass; tale: how often they make something up.
const TEMPER := {
	"maud": {"sure": 0.62, "trust": 0.16, "nerve": 0.42, "tale": 0.0},
	"olaf": {"sure": 0.52, "trust": 0.05, "nerve": 0.55, "tale": 0.10},
	"rita": {"sure": 0.42, "trust": 0.10, "nerve": 0.40, "tale": 0.38},
}


## What one seat knows. `claims` are [seat, count, face].
static func view(r) -> Dictionary:
	return {"seat": r.turn, "dice": r.dice(r.turn), "counts": r.rolled.duplicate(), "claims": r.claims.duplicate(true), "wild": r.wild, "spot": r.spot, "roll": r.roll}


## The chances of the dice this seat cannot see: somebody who has claimed a number probably has some of it.
static func _hidden(v: Dictionary, face: int, trust: float) -> Array:
	var said := {}
	for c in v["claims"]:
		if c[0] != v["seat"] and c[2] == face:
			said[c[0]] = true
	var out: Array = []
	for s in v["counts"].size():
		if s != v["seat"]:
			for _k in int(v["counts"][s]):
				# `trust` is given for wild dice (one in three); without them there is less to believe in.
				out.append(Odds.per_die(face, v["wild"]) * (1.0 + (3.0 * trust if said.has(s) else 0.0)))
	return out


## {"do": "claim", "count", "face"}, {"do": "doubt"} or {"do": "spot"}. The same view, player and `dream` (the
## chance of that moment, 0 to 1) give the same answer.
static func choose(who: String, v: Dictionary, dream: float) -> Dictionary:
	var t: Dictionary = TEMPER[who]
	var total: int = v["counts"].reduce(func(a: int, b: int) -> int: return a + b, 0)
	var now: Array = [] if v["claims"].is_empty() else [v["claims"][-1][1], v["claims"][-1][2]]
	var could: Array = _raises(v, now, total, t["trust"])
	if now.is_empty():
		return _open(could, t, dream)
	var s := Odds.spread(_hidden(v, now[1], t["trust"]))
	var need: int = now[0] - Odds.own(v["dice"], now[1], v["wild"])
	var holds := Odds.at_least(s, need)
	var exact := Odds.exactly(s, need)
	var best: Dictionary = {} if could.is_empty() else could.reduce(func(a: Dictionary, b: Dictionary) -> Dictionary: return b if b["p"] > a["p"] else a)
	if v["spot"] and exact > 0.34 and exact > 1.0 - holds and (best.is_empty() or best["p"] < 0.5):
		return {"do": "spot"}
	if best.is_empty():
		return {"do": "doubt"}
	if dream < t["tale"]:
		var tale := _tale(could, dream / float(t["tale"]))
		if not tale.is_empty() and holds > 0.25:
			return tale
	if holds < t["nerve"] and 1.0 - holds > best["p"] * 0.9:
		return {"do": "doubt"}
	return _as_claim(best) if best["p"] >= 0.22 or holds > 0.75 else {"do": "doubt"}


## The chance that a claim is right, for somebody with this view who believes the others a little, as Maud does.
static func chance(v: Dictionary, count: int, face: int) -> float:
	return Odds.at_least(Odds.spread(_hidden(v, face, TEMPER["maud"]["trust"])), count - Odds.own(v["dice"], face, v["wild"]))


## For the hint: the move that is right most often, with that chance as "p". For a doubt, "p" is the chance of the claim.
static func advise(v: Dictionary) -> Dictionary:
	if v["claims"].is_empty():
		var first := choose("maud", v, 1.0)
		return first.merged({"p": chance(v, first["count"], first["face"])})
	var total: int = v["counts"].reduce(func(a: int, b: int) -> int: return a + b, 0)
	var now: Array = [v["claims"][-1][1], v["claims"][-1][2]]
	var trust: float = TEMPER["maud"]["trust"]
	var holds := chance(v, now[0], now[1])
	var exact := Odds.exactly(Odds.spread(_hidden(v, now[1], trust)), now[0] - Odds.own(v["dice"], now[1], v["wild"])) if v["spot"] else 0.0
	var best := {"p": 0.0}
	for c in _raises(v, now, total, trust):
		if c["p"] > best["p"]:
			best = c
	if exact > 0.34 and exact > 1.0 - holds and exact > best["p"]:
		return {"do": "spot", "p": exact}
	return _as_claim(best).merged({"p": best["p"]}) if best["p"] > 1.0 - holds else {"do": "doubt", "p": holds}


## Every claim one or two dice over the smallest allowed one, with its chance.
static func _raises(v: Dictionary, now: Array, total: int, trust: float) -> Array:
	var out: Array = []
	for face in range(2 if v["wild"] else 1, 7):
		var from: int = 1 if now.is_empty() else now[0] if face > now[1] else now[0] + 1
		var s := Odds.spread(_hidden(v, face, trust))
		var mine := Odds.own(v["dice"], face, v["wild"])
		for n in range(from, mini(total, (total if now.is_empty() else from + 1)) + 1):
			out.append({"count": n, "face": face, "own": mine, "p": Odds.at_least(s, n - mine)})
	return out


static func _as_claim(c: Dictionary) -> Dictionary:
	return {"do": "claim", "count": c["count"], "face": c["face"]}


## The first claim: as big as this player dares, of the number they hold most of. A tale is about another number.
static func _open(could: Array, t: Dictionary, dream: float) -> Dictionary:
	var tale: bool = dream < t["tale"]
	var best: Dictionary = could[0]
	for c in could:
		var score: float = (-c["own"] if tale else c["own"]) * 10.0 + c["count"]
		var old: float = (-best["own"] if tale else best["own"]) * 10.0 + best["count"]
		if c["p"] >= t["sure"] and score > old:
			best = c
	return _as_claim(best)


## Something made up, that could still be true: a number this player has little of.
static func _tale(could: Array, at: float) -> Dictionary:
	var fits := could.filter(func(c: Dictionary) -> bool: return c["own"] <= 1 and c["p"] > 0.18)
	return {} if fits.is_empty() else _as_claim(fits[mini(int(at * fits.size()), fits.size() - 1)])
