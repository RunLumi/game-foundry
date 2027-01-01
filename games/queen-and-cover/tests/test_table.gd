extends SceneTree
## The rules (scripts/table.gd), one case after another on boards set by hand: a turn goes on with an own piece; the
## other side's pieces stay down; the queen needs a cover; fouls; nobody's last piece before the queen; points; alone;
## saving; and 300 boards of random strokes that never break a rule.

const Sim = preload("res://scripts/sim.gd")
const Table = preload("res://scripts/table.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("table test watchdog")
		quit(1))
	turns()
	queen_and_cover()
	fouls()
	last_piece()
	ends()
	both_at_once()
	alone()
	places()
	saving()
	random_boards()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## A board under way: `gone` lies in the pockets. Side 0 began and has cream (1 to 9).
func _t(gone: Array = [], turn: int = 0) -> Object:
	var t = Table.new()
	t.start(0)
	t.strokes = 5
	t.turn = turn
	for i in gone:
		t.sim.on[i] = 0
	return t


## As if a stroke had just pocketed these.
func _falls(t, which: Array) -> Dictionary:
	t.sim.fell = which.duplicate()
	t.sim.on[0] = 1
	for i in which:
		t.sim.on[i] = 0
	t.settle()
	return t.last


func turns() -> void:
	var t = _t()
	expect(t.owns(0, 1) and t.owns(0, 9) and t.owns(1, 10) and t.owns(1, 18) and not t.owns(0, 19) and not t.owns(0, 0), "who begins has cream")
	_falls(t, [])
	expect(t.turn == 1 and not t.last["again"], "nothing down: the other side")
	_falls(t, [12])
	expect(t.turn == 1 and t.last["again"] and t.left(1) == 8, "an own piece: again")
	_falls(t, [3])
	expect(t.turn == 0 and t.left(0) == 8 and t.last["other"] == 1, "a piece of the other side stays down and the turn is over")
	_falls(t, [4, 13])
	expect(t.turn == 0 and t.left(0) == 7 and t.left(1) == 7, "both: it stays your turn")


func queen_and_cover() -> void:
	var t = _t()
	_falls(t, [19])
	expect(t.last["queen"] == "early" and t.sim.on[19] == 1 and t.turn == 1, "no queen before the first own piece")
	t = _t([1])
	expect(t.may_take_queen(0) and not t.may_take_queen(1), "side 0 has one down, side 1 none")
	_falls(t, [19])
	expect(t.last["queen"] == "up" and t.queen == Table.UNCOVERED and t.queen_by == 0 and t.turn == 0, "the queen is down and waits for her cover")
	var kept: Dictionary = t.to_dict()
	_falls(t, [2])
	expect(t.last["queen"] == "covered" and t.queen == Table.COVERED and t.turn == 0, "covered by the next stroke")
	t = Table.from_dict(JSON.parse_string(JSON.stringify(kept, "", true, true)))
	_falls(t, [14])
	expect(t.last["queen"] == "back" and t.sim.on[19] == 1 and t.queen == Table.ON_BOARD and t.turn == 1, "not covered: she comes back")
	t = _t([1])
	_falls(t, [19, 2])
	expect(t.last["queen"] == "covered" and t.queen_by == 0, "both in one stroke")
	t = _t()
	_falls(t, [19, 2])
	expect(t.queen == Table.COVERED, "also when it is the first own piece")


func fouls() -> void:
	var t = _t()
	_falls(t, [0])
	expect(t.turn == 1 and t.left(0) == 9 and t.last["foul"], "the striker down, nothing to give back")
	t = _t([1, 2])
	_falls(t, [3, 0])
	expect(t.turn == 1 and t.left(0) == 8 and t.last["own"] == 0, "the piece comes back and one more")
	t = _t([1, 2])
	_falls(t, [19, 0])
	expect(t.queen == Table.ON_BOARD and t.sim.on[19] == 1 and t.left(0) == 8, "the queen too")
	t = _t([1, 2, 19])
	t.queen = Table.UNCOVERED
	t.queen_by = 0
	_falls(t, [0, 4])
	expect(t.queen == Table.ON_BOARD and t.left(0) == 8 and t.turn == 1, "no cover with a foul")
	t = _t([1, 2])
	_falls(t, [0, 15])
	expect(t.left(1) == 8 and t.left(0) == 8, "the other side keeps its piece")


func last_piece() -> void:
	var t = _t([1, 2, 3, 4, 5, 6, 7, 8])
	_falls(t, [9])
	expect(t.left(0) == 1 and t.last["kept"] and t.turn == 1 and not t.over, "the last piece comes back while the queen is out")
	_falls(t, [19])
	t = _t([1, 2, 3, 4, 5, 6, 7, 8])
	_falls(t, [19, 9])
	expect(t.over and t.winner == 0 and t.points == 9 + 3, "queen and last piece in one stroke win")
	t = _t([10, 11, 12, 13, 14, 15, 16, 17])
	_falls(t, [18])
	expect(t.left(1) == 1 and t.last["kept"] and t.turn == 1, "also the last piece of the other side")
	t = _t([10, 11, 12, 13, 14, 15, 16, 17])
	_falls(t, [18, 1])
	expect(t.left(1) == 1 and t.turn == 0 and t.last["again"], "an own piece with it: the turn goes on")
	t = _t([1, 10, 11, 12, 13, 14, 15, 16, 17])
	_falls(t, [18, 19])
	expect(t.queen == Table.UNCOVERED and t.turn == 0 and t.left(1) == 1, "the queen with it: she may still be covered")


func ends() -> void:
	var t = _t([1, 2, 3, 4, 5, 6, 7, 8, 19, 10, 11])
	t.queen = Table.COVERED
	t.queen_by = 1
	_falls(t, [9])
	expect(t.over and t.winner == 0 and t.points == 7, "the other side's pieces count; its queen does not count for the winner")
	t = _t([1, 2, 10, 11, 12, 13, 14, 15, 16, 17, 19])
	t.queen = Table.COVERED
	t.queen_by = 1
	_falls(t, [18])
	expect(t.over and t.winner == 1 and t.points == 7 + 3, "who pockets the other side's last piece loses")
	t = _t([1, 2, 10, 11, 12, 13, 14, 15, 16, 17, 19])
	t.queen = Table.COVERED
	t.queen_by = 0
	_falls(t, [18, 0])
	expect(t.over and t.winner == 1 and t.points == 8, "also with a foul, after the penalty")


func both_at_once() -> void:
	var t = _t([1, 2, 3, 4, 5, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 19])
	t.queen = Table.COVERED
	t.queen_by = 1
	_falls(t, [9, 18])
	expect(t.over and t.winner == 0 and t.points == 1, "both last pieces in one stroke: who played wins one point")


func alone() -> void:
	var t = Table.new()
	t.start(0, true)
	expect(t.left(0) == 18 and t.owns(0, 15), "alone all pieces are yours")
	_falls(t, [])
	expect(t.turn == 0, "and every turn")
	_falls(t, [4, 15])
	expect(t.left(0) == 16, "both colours count")
	_falls(t, [0])
	expect(t.left(0) == 17, "a foul costs one")
	t.sim.on.fill(0)
	t.sim.on[3] = 1
	t.sim.on[19] = 1
	_falls(t, [3])
	expect(t.left(0) == 1 and not t.over, "the last one waits for the queen")
	_falls(t, [19])
	_falls(t, [3])
	expect(t.over and t.winner == 0 and t.points == 0, "the board is clear")


func places() -> void:
	var t = _t()
	expect(t.clamp_place(0, 0.0) == Sim.LEFT and t.clamp_place(0, 99.0) == Sim.RIGHT and t.clamp_place(1, 40.0) == 40.0, "on the line")
	t.sim.pos[1] = Vector2(40, Sim.BASE)
	var x: float = t.clamp_place(0, 40.0)
	expect(x != 40.0 and absf(x - 40.0) < 5.2 and t.sim.is_free(Vector2(x, Sim.BASE), Sim.STRIKER), "beside a piece that lies there (%.2f)" % x)
	t.start(1)
	t.strike(37.0, 0.0, 0.5)
	expect(t.sim.vel[0].y > 0.0 and t.sim.pos[0].y < 20.0, "side 1 plays from the other end")


func saving() -> void:
	var t = _t([1, 12])
	t.strike(30.0, 0.1, 0.9)
	t.sim.finish()
	t.settle()
	var d: Dictionary = t.to_dict()
	var back = Table.from_dict(JSON.parse_string(JSON.stringify(d, "", true, true)))
	expect(back != null and back.to_dict() == d, "a board comes back exactly")
	back.strike(40.0, -0.2, 0.8)
	t.strike(40.0, -0.2, 0.8)
	back.sim.finish()
	t.sim.finish()
	back.settle()
	t.settle()
	expect(back.to_dict() == t.to_dict() and back.sim.fell == t.sim.fell, "and plays on the same")
	for bad in [null, [], {}, 7, {"at": []}]:
		expect(Table.from_dict(bad) == null, "not a board: %s" % str(bad))
	for change in [["turn", 2], ["turn", 0.5], ["queen", 1], ["queen_by", 0], ["strokes", -1], ["winner", 0], ["points", 5], ["over", true], ["solo", 1], ["breaker", "0"], ["strokes", NAN]]:
		var e: Dictionary = d.duplicate(true)
		e[change[0]] = change[1]
		expect(Table.from_dict(e) == null, "no board with %s %s" % change)
	for p in [[1], [1, 2, 3], [0.5, 30], [30, 73], ["a", 3], [INF, 3], 5]:
		var e2: Dictionary = d.duplicate(true)
		e2["at"][4] = p
		expect(Table.from_dict(e2) == null, "no piece at %s" % str(p))


func random_boards() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var ended := 0
	for n in 60:
		var t = Table.new()
		t.start(n % 2, n % 5 == 0)
		for k in 320:
			var me: int = t.turn
			t.strike(rng.randf_range(Sim.LEFT, Sim.RIGHT), rng.randf_range(-0.9, 0.9), rng.randf_range(0.4, 1.0))
			if k % 3 == 0:
				t.sim.finish()
			else:  # quicker: pieces that go down by lot
				for i in range(1, Sim.COUNT):
					if t.sim.on[i] == 1 and rng.randf() < 0.06:
						t.sim.on[i] = 0
						t.sim.fell.append(i)
				if rng.randf() < 0.08:
					t.sim.fell.append(0)
				t.sim.vel.fill(Vector2.ZERO)
			t.settle()
			expect(Table.from_dict(t.to_dict()) != null, "board %d, stroke %d: a board that can be saved (%s)" % [n, k, str(t.last)])
			if t.over:
				ended += 1
				expect(t.solo or t.points >= 1 and t.points <= 12, "points between 1 and 12 (%d)" % t.points)
				break
			expect(t.solo or (t.turn == me) == t.last["again"], "the turn follows the stroke")
			expect(t.left(0) > 0 and t.left(1) > 0, "both have pieces while it goes on")
	expect(ended > 40, "most boards come to an end (%d)" % ended)
