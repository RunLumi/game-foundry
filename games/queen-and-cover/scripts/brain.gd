extends RefCounted
## Somebody at the board who looks for a stroke: first by geometry (which piece, which corner, from where), then by
## playing the most promising ones through on a board of their own. Used by the regulars and by the hint. The regulars
## see what you see. What separates them is how many strokes they try and how steady their hand is, in numbers below.

const Sim = preload("res://scripts/sim.gd")
const Table = preload("res://scripts/table.gd")

## tries: strokes played through in mind. hand: how far the aim strays, in degrees (one standard deviation).
## touch: the same for the strength, as a share.
const WHO := {
	"nilu": {"tries": 1, "hand": 3.0, "touch": 0.14},
	"homi": {"tries": 6, "hand": 1.2, "touch": 0.06},
	"tara": {"tries": 22, "hand": 0.35, "touch": 0.03},
}
const HINT := {"tries": 34, "hand": 0.0, "touch": 0.0}
const PLACES := 15

var wants: Array = []  # [promise, x, angle, power, piece, corner, off the rail]
var tried := 0
var opening := false  # the circle is still whole
var best_value := -INF
var best := []  # [x, angle, power, piece, corner, off the rail]
var best_does := {}  # what it does on the board in mind
var best_goal := []  # [the piece that goes down in it, its corner on the board]
var _table
var _mind
var _who: Dictionary
var _rng := RandomNumberGenerator.new()
var _seat := Sim.new()  # the board as seen from this side


func begin(table, who: Dictionary, seed_value: int) -> void:
	_table = table
	_who = who
	_rng.seed = seed_value
	wants.clear()
	tried = 0
	opening = false
	best_value = -INF
	best = []
	best_does = {}
	best_goal = []
	_mind = Table.from_dict(table.to_dict())
	_seat.copy_from(table.sim)
	if table.turn == 1:
		for i in Sim.COUNT:
			_seat.pos[i] = Vector2(Sim.SIZE, Sim.SIZE) - _seat.pos[i]
	_look()
	if table.turn == 1:  # back from this side's view to the board's own left and right
		for w in wants:
			w[1] = Sim.SIZE - w[1]


func is_done() -> bool:
	return tried >= mini(int(_who["tries"]), wants.size())


## Plays one stroke through in mind.
func step() -> void:
	if is_done():
		return
	var w: Array = wants[tried]
	tried += 1
	_mind.sim.copy_from(_table.sim)
	for k in ["turn", "queen", "queen_by", "strokes"]:
		_mind.set(k, _table.get(k))
	_mind.over = false
	_mind.winner = -1
	_mind.strike(w[1], w[2], w[3])
	_mind.sim.finish()
	var goal := _goes_down()
	_mind.settle()
	var v: float = _worth(_mind) * (0.55 + 0.45 * clampf(w[0] * 40.0, 0.0, 1.0)) + w[0]
	if v > best_value:
		best_value = v
		best = w.slice(1)
		best_does = _mind.last.duplicate()
		best_goal = goal
		best_does["won"] = _mind.over and _mind.winner == _table.turn


## The first own piece that goes down in mind and its corner, or the queen when only she does.
func _goes_down() -> Array:
	var out: Array = []
	for i in _mind.sim.fell:
		if _table.owns(_table.turn, i) or i == Sim.QUEEN and out.is_empty():
			if out.is_empty() or out[0] == Sim.QUEEN:
				out = [i, range(4).filter(func(c: int) -> bool: return Sim.pockets()[c].distance_to(_mind.sim.pos[i]) < 0.1)[0]]
	return out


## The stroke as this hand plays it: [x, angle, power].
func stroke() -> Array:
	var b: Array = best if not best.is_empty() else [37.0, 0.0, 0.6]
	return [b[0], b[1] + deg_to_rad(_rng.randfn(0.0, 1.0) * float(_who["hand"])), clampf(b[2] * (1.0 + _rng.randfn(0.0, 1.0) * float(_who["touch"])), 0.02, 1.0)]


func _worth(t) -> float:
	var d: Dictionary = t.last
	if t.over:
		return 100.0 if t.winner == _table.turn else -100.0
	var v: float = d["own"] * 10.0 - d["other"] * 9.0
	match d["queen"]:
		"covered":
			v += 24.0
		"up":
			v += 11.0
		"back":
			v -= 6.0
	if d["foul"]:
		v -= 22.0
	if d["kept"]:
		v -= 14.0 if d["own"] > 0 and not d["again"] else 2.0
	return v


# ── looking ─────────────────────────────────────────────────────────────────
func _look() -> void:
	var side: int = _table.turn
	# Nothing has moved yet, or the opening was taken back.
	if _table.sim.on.count(1) == Sim.COUNT - 1 and _seat.pos[Sim.QUEEN] == Vector2(Sim.SIZE, Sim.SIZE) / 2.0 and _seat.pos[1].distance_to(_seat.pos[Sim.QUEEN]) < 4.3 and _seat.pos[Sim.FIRST_BLACK].distance_to(_seat.pos[Sim.QUEEN]) < 4.3:
		opening = true
		for row in [[37.0, 0.0, 1.0], [34.0, 0.02, 0.95], [41.0, -0.05, 0.95], [30.0, 0.27, 1.0], [44.0, -0.27, 1.0]]:
			wants.append([0.01, row[0], row[1], row[2], -1, -1, false])
		return
	var targets: Array = range(1, Sim.QUEEN).filter(func(i: int) -> bool: return _seat.on[i] == 1 and _table.owns(side, i))
	if _table.may_take_queen(side):
		targets.append(Sim.QUEEN)
	var spots: Array = []
	for k in PLACES:
		var x := lerpf(Sim.LEFT, Sim.RIGHT, float(k) / (PLACES - 1))
		if _seat.is_free(Vector2(x, Sim.BASE), Sim.STRIKER):
			spots.append(x)
	if targets.size() == 2 and Sim.QUEEN in targets:
		targets = [Sim.QUEEN]  # the last piece would only come back
	for i in targets:
		for c in 4:
			_line_up(i, c, spots)
	for i in targets:
		_nudge(i, spots)
	if wants.is_empty():  # everything is in the way: straight at something
		for i in targets:
			var x: float = spots[0] if spots.size() > 0 else 37.0
			wants.append([0.0, x, (_seat.pos[i] - Vector2(x, Sim.BASE)).angle() + PI / 2.0, 0.55, i, -1, false])
	# The queen needs a second piece to cover her, so she must not be left to the end.
	var hurry: float = 1.4 if targets.size() > 5 else 4.0
	for w in wants:
		if w[4] == Sim.QUEEN:
			w[0] *= hurry
	wants.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] or a[0] == b[0] and a.hash() < b.hash())
	_one_of_each()


## The best few strokes for each piece and corner come first, so that the tries are not spent on near-copies.
func _one_of_each() -> void:
	var seen := {}
	var first: Array = []
	var rest: Array = []
	for w in wants:
		var key := "%d/%d/%s" % [w[4], w[5], w[6]]
		seen[key] = seen.get(key, 0) + 1
		(first if seen[key] <= 2 else rest).append(w)
	wants = first + rest


## Strokes that send piece `i` straight to corner `c`, from each free place, directly or off the far rail.
func _line_up(i: int, c: int, spots: Array) -> void:
	var at := _seat.pos[i]
	var hole: Vector2 = Sim.pockets()[c]
	var way := (hole - at).normalized()
	var run := maxf(0.5, at.distance_to(hole) - Sim.POCKET)
	if not _clear(at, hole, Sim.COIN, i):
		return
	var ghost := at - way * (Sim.COIN + Sim.STRIKER)
	# Behind a piece that lies at a rail the striker, which is bigger, stands a little further in.
	var room := ghost.clamp(Vector2.ONE * Sim.STRIKER, Vector2.ONE * (Sim.SIZE - Sim.STRIKER))
	if room.distance_to(ghost) > 1.0:
		return
	var tight := room != ghost
	ghost = room
	for x in spots:
		var from := Vector2(x, Sim.BASE)
		var go := ghost - from
		var d := go.length()
		if d > 0.5:
			var cut := go.dot(way) / d
			if cut > 0.3 and _clear(from, ghost, Sim.STRIKER, i):
				_add(x, go.angle() + PI / 2.0, d, cut, run * (1.6 if tight else 1.0), i, c, false)
		_bank(x, ghost, way, run, i, c)


## The striker meets the far rail first. It keeps its sideways speed and loses a part of the other.
func _bank(x: float, ghost: Vector2, way: Vector2, run: float, i: int, c: int) -> void:
	var up := Sim.BASE - Sim.STRIKER
	var back := ghost.y - Sim.STRIKER
	if back < 6.0:
		return
	var k := (ghost.x - x) / (up + back / Sim.RAIL_KEEP)
	var turn_at := Vector2(x + k * up, Sim.STRIKER)
	if turn_at.x < 8.0 or turn_at.x > Sim.SIZE - 8.0:
		return
	var comes := (ghost - turn_at).normalized()
	var cut := comes.dot(way)
	if cut < 0.5 or not _clear(Vector2(x, Sim.BASE), turn_at, Sim.STRIKER, -1) or not _clear(turn_at, ghost, Sim.STRIKER, i):
		return
	var d := Vector2(x, Sim.BASE).distance_to(turn_at) + turn_at.distance_to(ghost)
	_add(x, (turn_at - Vector2(x, Sim.BASE)).angle() + PI / 2.0, d, cut, run, i, c, true)


## `promise` is how far the aim may stray and the piece still goes down, in radians.
func _add(x: float, angle: float, d: float, cut: float, run: float, i: int, c: int, banked: bool) -> void:
	var promise := (Sim.POCKET * 0.8 / (run + 3.0)) * ((Sim.COIN + Sim.STRIKER) * cut / (d + 4.0))
	var leave := sqrt(24.0 * 24.0 + 2.0 * Sim.FRICTION * run)
	var hit := leave / (cut * (1.0 + Sim.COIN_KEEP) * Sim.MASS / (Sim.MASS + 1.0))
	var speed := sqrt(hit * hit * (1.45 if banked else 1.0) + 2.0 * Sim.FRICTION * d)
	if speed > Sim.FASTEST:
		return
	var power := clampf((speed - Sim.SLOWEST) / (Sim.FASTEST - Sim.SLOWEST), 0.0, 1.0)
	wants.append([promise * (0.5 if banked else 1.0), x, angle, power, i, c, banked])


## Nothing goes down directly: a push that at least moves the piece.
func _nudge(i: int, spots: Array) -> void:
	for x in spots:
		var from := Vector2(x, Sim.BASE)
		var go := _seat.pos[i] - from
		if go.length() > 6.0 and _clear(from, _seat.pos[i] - go.normalized() * (Sim.COIN + Sim.STRIKER), Sim.STRIKER, i):
			wants.append([0.00001 + 0.00001 * absf(x - 37.0) / 40.0, x, go.angle() + PI / 2.0, 0.42, i, -1, false])
			return


## Can a disc of radius `r` slide from a to b without touching anything but `but`?
func _clear(a: Vector2, b: Vector2, r: float, but: int) -> bool:
	for j in range(1, Sim.COUNT):
		if j == but or _seat.on[j] == 0:
			continue
		var near := Geometry2D.get_closest_point_to_segment(_seat.pos[j], a, b)
		if near.distance_to(_seat.pos[j]) < r + Sim.COIN + 0.05:
			return false
	return true
