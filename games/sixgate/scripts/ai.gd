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


## What a token of progress p is worth to its side: the yard is worth a little less than the
## start square (a six is still needed), home a little more than the last square.
const YARD_VALUE := -15.0
const HOME_VALUE := 60.0


static func worth(progress: int) -> float:
	if progress == R.YARD:
		return YARD_VALUE
	if progress == R.HOME:
		return HOME_VALUE
	return float(progress)


## The whole position after `token` moves with the rolled die, for the side that moves: the
## progress of its tokens, less what each stands to lose on a square where another side may
## land, plus what the move takes from the others. A token taken loses all it has gained.
static func position_value(st: Dictionary, token: int) -> float:
	var pv := R.preview(st, token)
	if pv.is_empty():
		return -INF
	var side: int = st["turn"]
	var after := R.move(st, token)
	var v := 0.0
	for p in after["pos"][side]:
		v += worth(int(p))
		var square := R.square_of(side, int(p))
		if square >= 0 and not R.is_safe(square):
			v -= hit_chance(after, side, square) * (worth(int(p)) - YARD_VALUE)
	for c in pv["captured"]:
		v += _lead_weight(st, c[0]) * (worth(int(st["pos"][c[0]][c[1]])) - YARD_VALUE)
	return v


## A side that is further on is worth more to take: 1 at the average, up to 1.5 or down to 0.75.
static func _lead_weight(st: Dictionary, other: int) -> float:
	var mine := 0.0
	var sum := 0.0
	var n := 0
	for s in R.SIDES:
		if not st["active"][s]:
			continue
		var total := 0.0
		for p in st["pos"][s]:
			total += worth(int(p))
		if s == other:
			mine = total
		else:
			sum += total
			n += 1
	if n == 0:
		return 1.0
	return clampf(1.0 + (mine - sum / n) / 104.0, 0.75, 1.5)


## The chance that one roll of another side lands on `square`: a face that moves one of its
## tokens onto it, or a six (roll again) and then the face that does. A yard token enters on
## a six, so it counts only as the second step, from its start square.
static func hit_chance(st: Dictionary, side: int, square: int) -> float:
	var miss := 1.0
	for other in R.SIDES:
		if other == side or not st["active"][other]:
			continue
		var direct := {}
		var after_six := {}
		for t in st["pos"][other].size():
			var p: int = st["pos"][other][t]
			if p == R.HOME:
				continue
			if p == R.YARD:
				var from_start: int = (square - R.STARTS[other] + R.TRACK) % R.TRACK
				if from_start >= 1 and from_start <= 6:
					after_six[from_start] = true
				continue
			var gap := (square - R.square_of(other, p) + R.TRACK) % R.TRACK
			if gap >= 1 and gap <= 6 and p + gap <= R.LAST and R.can_move(st, other, t, gap):
				direct[gap] = true
			elif gap >= 7 and gap <= 12 and p + gap <= R.LAST:
				after_six[gap - 6] = true
		var p_side := float(direct.size()) / 6.0
		if not direct.has(6):
			var faces := direct.duplicate()
			faces.merge(after_six)
			p_side += float(faces.size()) / 36.0
		miss *= 1.0 - p_side
	return 1.0 - miss


static func _best(st: Dictionary, options: Array) -> int:
	var best: int = options[0]
	var best_score := -INF
	for t in options:
		var sc := position_value(st, t)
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
