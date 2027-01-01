extends RefCounted
## The rules of a board of carrom: whose turn it is, whose the pieces are, the queen and her cover, fouls and points.
## sim.gd moves the discs. See ../DESIGN.md › Rules as built.

const Sim = preload("res://scripts/sim.gd")

enum { ON_BOARD, UNCOVERED, COVERED }

var sim := Sim.new()
var solo := false  # one person clears the whole board, all pieces are theirs
var breaker := 0  # the side that begins has the cream pieces
var turn := 0
var queen := ON_BOARD
var queen_by := -1  # who pocketed her
var strokes := 0
var over := false
var winner := -1
var points := 0
## What the last stroke did: {"side", "own", "other", "queen": "" | "up" | "covered" | "back" | "early", "foul", "paid": a piece came back for it, "kept": the last piece came back, "again"}
var last: Dictionary = {}


func start(first: int, alone: bool = false) -> void:
	solo = alone
	breaker = 0 if alone else first
	turn = breaker
	queen = ON_BOARD
	queen_by = -1
	strokes = 0
	over = false
	winner = -1
	points = 0
	last = {}
	sim.rack()


func is_cream(side: int) -> bool:
	return side == breaker


func owns(side: int, i: int) -> bool:
	if i < 1 or i >= Sim.QUEEN:
		return false
	return solo or (i < Sim.FIRST_BLACK) == is_cream(side)


func left(side: int) -> int:
	var n := 0
	for i in range(1, Sim.QUEEN):
		if sim.on[i] == 1 and owns(side, i):
			n += 1
	return n


## Pieces this side has pocketed and may lose again.
func down(side: int) -> Array:
	return range(1, Sim.QUEEN).filter(func(i: int) -> bool: return sim.on[i] == 0 and owns(side, i))


func base(side: int) -> float:
	return Sim.BASE if side == 0 else Sim.SIZE - Sim.BASE


## May this side pocket the queen and keep her?
func may_take_queen(side: int) -> bool:
	return queen == ON_BOARD and not down(side).is_empty()


## The nearest place on the line to `x` where the striker touches nothing.
func clamp_place(side: int, x: float) -> float:
	var want := clampf(x, Sim.LEFT, Sim.RIGHT)
	var y := base(side)
	if sim.is_free(Vector2(want, y), Sim.STRIKER):
		return want
	for k in range(1, 440):
		for way in [1.0, -1.0]:
			var there: float = want + way * k * 0.1
			if there >= Sim.LEFT and there <= Sim.RIGHT and sim.is_free(Vector2(there, y), Sim.STRIKER):
				return there
	return want


## The striker leaves. Run sim.step() until nothing moves (or sim.finish()), then settle().
func strike(x: float, angle: float, power: float) -> void:
	strokes += 1
	sim.strike(Vector2(clamp_place(turn, x), base(turn)), angle + (0.0 if turn == 0 else PI), power)


## Everything lies still: who keeps what, and whose turn is it?
func settle() -> void:
	var me := turn
	var own := sim.fell.filter(func(i: int) -> bool: return owns(me, i))
	var other := sim.fell.filter(func(i: int) -> bool: return i > 0 and i < Sim.QUEEN and not owns(me, i))
	var took_queen := Sim.QUEEN in sim.fell
	var foul := 0 in sim.fell
	var before := down(me).size() - own.size()
	sim.on[0] = 0
	last = {"side": me, "own": own.size(), "other": other.size(), "queen": "", "foul": foul, "paid": false, "kept": false, "again": false}
	if foul:
		_foul(own, before, took_queen)
	else:
		_queen(own.size(), before, took_queen)
		_keep_last(me, own)
		# Only one's own last piece coming back ends a turn that would go on.
		last["again"] = not last["kept"] and (last["own"] > 0 or last["queen"] == "up")
	_keep_last(1 - me, other)
	if queen == COVERED:
		if left(me) == 0:
			_win(me)
		elif not solo and left(1 - me) == 0:
			_win(1 - me)
	if not over and not last["again"] and not solo:
		turn = 1 - me


## The striker went down: what was pocketed with it comes back, and one piece more.
func _foul(own: Array, before: int, took_queen: bool) -> void:
	for i in own:
		sim.bring_back(i)
	if before > 0:
		sim.bring_back(down(turn)[-1])
	last["paid"] = before > 0 or not own.is_empty()
	if took_queen or queen == UNCOVERED:
		_queen_back("back")
	last["own"] = 0


func _queen(own: int, before: int, took_queen: bool) -> void:
	if queen == UNCOVERED:
		if own > 0:
			queen = COVERED
			last["queen"] = "covered"
		else:
			_queen_back("back")
	elif took_queen:
		if own > 0:
			queen = COVERED
			queen_by = turn
			last["queen"] = "covered"
		elif before > 0:
			queen = UNCOVERED
			queen_by = turn
			last["queen"] = "up"
		else:
			_queen_back("early")


func _queen_back(why: String) -> void:
	sim.bring_back(Sim.QUEEN)
	queen = ON_BOARD
	queen_by = -1
	last["queen"] = why


## Nobody's last piece stays down before the queen is covered.
func _keep_last(side: int, just: Array) -> void:
	if queen == COVERED or just.is_empty() or left(side) > 0 or (solo and side != turn):
		return
	sim.bring_back(just[-1])
	last["kept"] = true


func _win(side: int) -> void:
	over = true
	winner = side
	last["again"] = false
	points = 0 if solo else maxi(1, left(1 - side) + (3 if queen_by == side else 0))  # never nothing: both last pieces can go down together


# ── saving ──────────────────────────────────────────────────────────────────
func to_dict() -> Dictionary:
	var at := []
	for i in range(1, Sim.COUNT):
		at.append([sim.pos[i].x, sim.pos[i].y] if sim.on[i] == 1 else [])
	return {"at": at, "solo": solo, "breaker": breaker, "turn": turn, "queen": queen, "queen_by": queen_by, "strokes": strokes,
		"over": over, "winner": winner, "points": points}


static func _int(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v)) and float(v) >= lo and float(v) <= hi


## A board from its saved form, or null when it is not one that could have been played.
static func from_dict(raw: Variant) -> Object:
	if not raw is Dictionary or not raw.get("at") is Array or raw["at"].size() != Sim.COUNT - 1:
		return null
	for row in [["breaker", 0, 1], ["turn", 0, 1], ["queen", 0, 2], ["queen_by", -1, 1], ["strokes", 0, 99999], ["winner", -1, 1], ["points", 0, 12]]:
		if not _int(raw.get(row[0]), row[1], row[2]):
			return null
	if not raw.get("solo") is bool or not raw.get("over") is bool:
		return null
	var t = new()
	t.solo = raw["solo"]
	for k in ["breaker", "turn", "queen", "queen_by", "strokes", "winner", "points"]:
		t.set(k, int(raw[k]))
	t.over = raw["over"]
	t.sim.on.fill(0)
	for i in range(1, Sim.COUNT):
		var p: Variant = raw["at"][i - 1]
		if not p is Array or not p.size() in [0, 2]:
			return null
		if p.is_empty():
			continue
		for v in p:
			if not (v is int or v is float) or not is_finite(float(v)) or float(v) < Sim.COIN - 0.01 or float(v) > Sim.SIZE - Sim.COIN + 0.01:
				return null
		t.sim.pos[i] = Vector2(p[0], p[1])
		t.sim.on[i] = 1
	return t if t._makes_sense() else null


func _makes_sense() -> bool:
	if (sim.on[Sim.QUEEN] == 1) != (queen == ON_BOARD) or (queen == ON_BOARD) != (queen_by < 0) or (solo and (breaker != 0 or turn != 0 or queen_by > 0)):
		return false
	if queen == UNCOVERED and queen_by != turn:
		return false
	if over:
		return queen == COVERED and winner >= 0 and left(winner) == 0
	return winner < 0 and points == 0 and left(0) > 0 and left(1) > 0
