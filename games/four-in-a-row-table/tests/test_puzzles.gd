extends SceneTree
## Every puzzle can be played to its end: against the game's own answers and against random
## ones, following the hint wins in time, and every reason a hint gives is true on the board.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _done(label: String) -> void:
	print("%s: %d checks, %d failures" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func _initialize() -> void:
	expect(Puzzles.count() == 150, "150 puzzles")
	var goals := {2: 0, 3: 0, 4: 0}
	var seen := {}
	var before := 2
	for n in range(1, Puzzles.count() + 1):
		var k := Puzzles.goal(n)
		goals[k] += 1
		expect(k >= before, "puzzle %d: the goals never get shorter" % n)
		before = k
		var g: Array = Puzzles.start(n)["grid"]
		var m: Array = []
		for r in R.ROWS:
			for c in R.COLS:
				m.append(g[r * R.COLS + R.COLS - 1 - c])
		expect(not seen.has(str(g)) and not seen.has(str(m)), "puzzle %d is no copy or mirror of another" % n)
		seen[str(g)] = true
		_play(n, -1)
		for s in 6:
			_play(n, s)
	expect(goals == {2: 50, 3: 60, 4: 40}, "50, 60 and 40 puzzles: %s" % goals)
	_done("puzzles")


func _play(n: int, seed_no: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = n * 100 + seed_no
	var st := Puzzles.start(n)
	var used := 0
	while not st["over"]:
		var left := Puzzles.left(n, st)
		expect(left == Puzzles.goal(n) - used, "puzzle %d: moves left count down" % n)
		if left < 1:
			break
		var col := Puzzles.best(st, left)
		if col < 0:
			expect(false, "puzzle %d: the way to win was lost" % n)
			return
		_reason(n, st, col, left)
		st = R.drop(st, col)
		used += 1
		if not st["over"]:
			var legal := R.legal_cols(st)
			var answer: int = Puzzles.defend(st, maxi(1, Puzzles.left(n, st))) if seed_no < 0 else legal[rng.randi_range(0, legal.size() - 1)]
			expect(answer in legal, "puzzle %d: the answer is a legal move" % n)
			st = R.drop(st, answer)
	expect(st["winner"] == 1 and used <= Puzzles.goal(n), "puzzle %d is won in time (%d of %d)" % [n, used, Puzzles.goal(n)])
	if seed_no < 0:
		expect(used == Puzzles.goal(n), "puzzle %d: the computer holds out as long as it can (%d)" % [n, used])


func _reason(n: int, st: Dictionary, col: int, left: int) -> void:
	var r := Puzzles.reason(st, col, left)
	var after := R.drop(st, col)
	var next := R.winning_cols(after, 1).size()
	var ok := false
	match r["key"]:
		"win":
			ok = after["winner"] == 1
		"double":
			ok = next >= 2
		"force":
			ok = next == 1 and R.winning_cols(after, 2).is_empty()
		"quiet":
			ok = next == 0 and r["args"][1] == left - 1 and r["args"][1] >= 1
	expect(ok and AI.REASONS.has(r["key"]), "puzzle %d: the reason '%s' is true" % [n, r["key"]])
