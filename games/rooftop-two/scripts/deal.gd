extends RefCounted
## One hand of Big Two, rules only: thirteen cards each, the holder of the lowest card begins and must play it, then
## in turn everybody beats the last play with as many cards or passes. When nobody else wants to, whoever played
## last starts a new round. The first without cards ends the hand. Everything follows from the seed, the chair and
## the list of plays, so a hand can be saved, taken back and looked at again.

const Combo = preload("res://scripts/combo.gd")

var rules := "hk"
var locks := false  # who has passed stays out for the rest of the round
var seed_value := 0
var chair := 0  # 0: as dealt; otherwise the player and this seat have changed cards
var dealt: Array = []
var plays: Array = []  # [seat, cards]; no cards: passed
var turn := 0
var round_from := 0  # index in plays where this round began
var top: Array = []  # what has to be beaten, see Combo.read(); [] to lead
var top_seat := -1
var winner := -1
var _left: Array = []
var _out: Array = [false, false, false, false]  # has passed in this round


static func deal(seed_: int, rules_: String = "hk", locks_: bool = false, chair_: int = 0) -> Object:
	var g = new()
	g.rules = rules_
	g.locks = locks_
	g.seed_value = seed_
	g.chair = chair_
	g.dealt = hands_of(seed_)
	if chair_ > 0:
		var mine: Array = g.dealt[0]
		g.dealt[0] = g.dealt[chair_]
		g.dealt[chair_] = mine
	g._left = g.dealt.map(func(h: Array) -> Array: return h.duplicate())
	for s in 4:
		if 0 in g.dealt[s]:
			g.turn = s
	return g


## Fisher-Yates, so that every order of the pack is equally likely. Nobody's cards are looked at.
static func hands_of(seed_: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pack := range(52)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = pack[i]
		pack[i] = pack[j]
		pack[j] = t
	var out: Array = []
	for s in 4:
		var h: Array = pack.slice(s * 13, s * 13 + 13)
		h.sort()
		out.append(h)
	return out


func hand(seat: int) -> Array:
	return _left[seat]


func is_over() -> bool:
	return winner >= 0


## The very first play must hold the lowest card.
func is_first() -> bool:
	return plays.is_empty()


func has_passed(seat: int) -> bool:
	return _out[seat]


func can_pass() -> bool:
	return not is_over() and not top.is_empty()


## "" when these cards may be played now, or why not: "none", "size", "low", "first".
func refusal(cards: Array) -> String:
	var r := Combo.read(cards, rules)
	if r.is_empty():
		return "none"
	if is_first() and not 0 in cards:
		return "first"
	if not top.is_empty():
		if r[1] != top[1]:
			return "size"
		if r[2] <= top[2]:
			return "low"
	return ""


func play(cards: Array) -> bool:
	if is_over() or not cards.all(func(c: Variant) -> bool: return c in _left[turn]) or refusal(cards) != "":
		return false
	if top.is_empty():
		round_from = plays.size()
	var laid := Combo.laid(cards, rules)
	plays.append([turn, laid])
	top = Combo.read(cards, rules)
	top_seat = turn
	for c in cards:
		_left[turn].erase(c)
	if not locks:
		_out = [false, false, false, false]
	if _left[turn].is_empty():
		winner = turn
		return true
	_next()
	return true


func pass_by() -> bool:
	if not can_pass():
		return false
	plays.append([turn, []])
	_out[turn] = true
	_next()
	return true


func _next() -> void:
	for k in range(1, 4):
		var s := (turn + k) % 4
		if s == top_seat:
			break  # everybody after the last play has passed
		if not _out[s]:
			turn = s
			return
	turn = top_seat
	top = []
	_out = [false, false, false, false]


## What may be played now, weakest first.
func options() -> Array:
	var all := Combo.options(_left[turn], top, rules)
	return all.filter(func(o: Array) -> bool: return 0 in o) if is_first() else all


## The plays of this round, or of the last one until somebody leads again: [[seat, cards], ...] without the passes.
func storeys() -> Array:
	return plays.slice(round_from).filter(func(p: Array) -> bool: return not p[1].is_empty())


## Points against each seat: one for every card left, double from ten, triple for all thirteen.
func points() -> Array:
	return _left.map(func(h: Array) -> int: return price(h.size()) if is_over() else 0)


static func price(n: int) -> int:
	return n * (3 if n == 13 else 2 if n >= 10 else 1)


func played() -> Array:
	var out: Array = []
	for p in plays:
		out.append_array(p[1])
	return out


func to_dict() -> Dictionary:
	return {"rules": rules, "locks": locks, "seed": str(seed_value), "chair": chair, "plays": plays.duplicate(true)}


## Plays a saved hand again, move by move; null when anything in it is not allowed.
static func from_dict(d: Variant) -> Object:
	if not d is Dictionary or not d.get("rules") is String or not Combo.ORDER.has(d["rules"]) or not d.get("locks") is bool:
		return null
	if not d.get("seed") is String or not (d["seed"] as String).is_valid_int() or (d["seed"] as String).length() > 19:
		return null
	var chair_ := _small(d.get("chair"), 3)
	if chair_ < 0 or not d.get("plays") is Array or d["plays"].size() > 300:
		return null
	var g = deal((d["seed"] as String).to_int(), d["rules"], d["locks"], chair_)
	for p in d["plays"]:
		if not p is Array or p.size() != 2 or _small(p[0], 3) != g.turn or not p[1] is Array or p[1].size() > 5:
			return null
		var cards: Array = p[1].map(func(c: Variant) -> int: return _small(c, 51))
		if not (g.pass_by() if cards.is_empty() else g.play(cards)):
			return null
	return g


static func _small(v: Variant, most: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)) or float(v) < 0.0 or float(v) > most:
		return -1
	return int(v)


## The hand as it was before this seat's last move; null when it has not moved.
func before_last_of(seat: int) -> Object:
	for i in range(plays.size() - 1, -1, -1):
		if plays[i][0] == seat:
			var d := to_dict()
			d["plays"] = plays.slice(0, i)
			return from_dict(d)
	return null
