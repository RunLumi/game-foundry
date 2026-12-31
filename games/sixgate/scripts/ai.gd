extends RefCounted
## The computer players and the hint. They see only the board and the rolled die, never a
## die that has not been rolled yet, and they never touch the dice. See DESIGN.md › The computer.

const R = preload("res://scripts/rules.gd")

const LEVELS := ["easy", "steady", "sharp"]


## The token `level` moves with the rolled die, or -1 when none can move.
static func choose(st: Dictionary, level: String, rng: RandomNumberGenerator) -> int:
	var options := R.choices(st)
	if options.is_empty():
		return -1
	match level:
		"easy":
			return options[rng.randi_range(0, options.size() - 1)]
		"steady":
			return _by_priority(st, options)
	return _best(st, options)


## Steady: capture, then leave the yard, then reach a safe place, then the token furthest on.
static func _by_priority(st: Dictionary, options: Array) -> int:
	var rank := {"home": 5, "capture": 4, "enter": 3, "safe": 2, "block": 2, "move": 1}
	var best: int = options[0]
	var best_key := -1
	for t in options:
		var pv := R.preview(st, t)
		var key: int = rank[pv["kind"]] * 100 + int(pv["to"])
		if key > best_key:
			best_key = key
			best = t
	return best


## How many tokens of other sides could land on this token's square with one die.
static func danger(st: Dictionary, side: int, progress: int) -> int:
	var square := R.square_of(side, progress)
	if square < 0 or R.is_safe(square):
		return 0
	if st["blocks"] and R.count_on(st, side, square) >= 2:
		return 0
	var n := 0
	for other in R.SIDES:
		if other == side:
			continue
		for t in st["pos"][other].size():
			var p: int = st["pos"][other][t]
			var from := R.square_of(other, p)
			if from < 0:
				continue
			var gap := (square - from + R.TRACK) % R.TRACK
			# can_move also knows a block on the way stops it.
			if gap >= 1 and gap <= 6 and p + gap <= R.LAST and R.can_move(st, other, t, gap):
				n += 1
	return n


## The game as it would stand after the move, to judge the square it lands on.
static func score(st: Dictionary, token: int) -> float:
	var pv := R.preview(st, token)
	if pv.is_empty():
		return -INF
	var side: int = st["turn"]
	var after := R.move(st, token)
	var from: int = pv["from"]
	var to: int = pv["to"]
	var s := 0.0
	match pv["kind"]:
		"home":
			s += 30.0
		"capture":
			for c in pv["captured"]:
				s += 22.0 + float(st["pos"][c[0]][c[1]]) * 0.6
		"enter":
			s += 16.0
		"safe":
			s += 7.0
		"block":
			s += 6.0
	s += float(to - maxi(from, 0)) * 0.3 + float(to) * 0.05
	# What the token stands to lose where it lands, and what it leaves behind where it stood.
	s -= float(danger(after, side, to)) * (7.0 + float(to) * 0.45)
	if from >= 0:
		s += float(danger(st, side, from)) * (6.0 + float(from) * 0.4)
	return s


static func _best(st: Dictionary, options: Array) -> int:
	var best: int = options[0]
	var best_score := -INF
	for t in options:
		var sc := score(st, t)
		if sc > best_score + 0.0001:
			best_score = sc
			best = t
	return best


## The hint: a move and the one fact behind it. Usually the sharp player's move; when that
## is a plain move, the choice that lands least in reach instead, so that its reason is true.
## kind: "home", "capture", "escape", "enter", "safe", "block", "only" or "advance".
static func hint(st: Dictionary) -> Dictionary:
	var options := R.choices(st)
	if options.is_empty():
		return {"token": -1, "kind": ""}
	var side: int = st["turn"]
	var t := _best(st, options)
	var pv := R.preview(st, t)
	var kind: String = pv["kind"]
	if R.legal(st).size() == 1:
		return {"token": t, "kind": "only"}
	if kind in ["home", "capture"]:
		return {"token": t, "kind": kind}
	var after := danger(R.move(st, t), side, pv["to"])
	if int(pv["from"]) >= 0 and danger(st, side, pv["from"]) > 0 and after == 0:
		return {"token": t, "kind": "escape"}
	if kind == "safe" and after == 0:
		return {"token": t, "kind": "safe"}
	if kind in ["enter", "block"]:
		return {"token": t, "kind": kind}
	# A plain move: the one that lands least in reach, the sharp player's own if it is one of them.
	var least := after
	for o in options:
		var d := danger(R.move(st, o), side, R.preview(st, o)["to"])
		if d < least:
			least = d
			t = o
	kind = R.preview(st, t)["kind"]
	return {"token": t, "kind": "advance" if kind == "move" else kind}
