extends SceneTree
## The neighbours climb in steps, and the first ones can be beaten. Seeded games from random
## four-ply openings, both colours; budgets are positions, so every machine gets the same games.
## The casual player looks one move ahead and moves at random one time in four; in 1.0.3 that
## player won 1 of 3,677 games against June.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const CASUAL := -1
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(500.0).timeout.connect(quit.bind(1))  # watchdog
	call_deferred("_run")


func _casual(board: Array, side: int, rng: RandomNumberGenerator) -> Dictionary:
	var moves := R.legal_moves(board, side, true)
	if rng.randf() < 0.25:
		return moves[rng.randi() % moves.size()]
	var best := -100000
	var pool: Array = []
	for m in moves:
		var a := R.apply(board, m)
		var end: int = R.row_of((m["path"] as Array).back())
		var s := (R.count(a, side) + R.kings(a, side) - R.count(a, -side) - R.kings(a, -side)) * 100 + ((7 - end) if side > 0 else end) * 3
		if s > best:
			best = s
			pool = [m]
		elif s == best:
			pool.append(m)
	return pool[rng.randi() % pool.size()]


## Share of the points for a against b; also counts draws in which one side is two or more up.
func _share(a: int, b: int, games: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + a * 10 + b
	var points := 0.0
	var stuck := 0
	for g in games:
		var board := R.start()
		var history := R.start_history()
		var side := R.DARK
		var ply := 0
		while true:
			var w := R.winner(board, side, true)
			if w != 0:
				points += 1.0 if (w == R.DARK) == (g % 2 == 0) else 0.0
				break
			if R.is_draw(history):
				points += 0.5
				stuck += 1 if absi(R.count(board, 1) + R.kings(board, 1) - R.count(board, -1) - R.kings(board, -1)) >= 2 else 0
				break
			var moves := R.legal_moves(board, side, true)
			var who := a if (side == R.DARK) == (g % 2 == 0) else b
			var m: Dictionary
			if ply < 4:
				m = moves[rng.randi() % moves.size()]
			elif who == CASUAL:
				m = _casual(board, side, rng)
			else:
				m = AI.choose(board, side, true, who, rng, history)["move"]
			history = R.record(history, board, m)
			board = R.apply(board, m)
			side = -side
			ply += 1
	return [points / games, stuck]


func _run() -> void:
	expect(AI.LEVEL_ORDER == [3, 0, 5, 1, 2, 4], "Pearl, June, Hank, Walt, Rosa, Otis")
	var p := _share(CASUAL, 3, 160)
	expect(p[0] > 0.35 and p[0] < 0.62, "a casual player and Pearl are about even (%.2f)" % p[0])
	var j := _share(CASUAL, 0, 160)
	expect(j[0] > 0.08 and j[0] < 0.35, "a casual player takes something off June (%.2f)" % j[0])
	var line := "casual v Pearl %.2f, v June %.2f" % [p[0], j[0]]
	var last: int = AI.LEVEL_ORDER[0]
	for level in [0, 5, 1]:
		var games := 120 if level == 0 else (60 if level == 5 else 16)
		var s := _share(level, last, games)
		expect(s[0] >= 0.70, "level %d beats the one below (%.2f)" % [level, s[0]])
		expect(s[1] <= games / 12, "level %d wins won games instead of walking in circles (%d of %d)" % [level, s[1], games])
		line += ", level %d v %d %.2f" % [level, last, s[0]]
		last = level
	# The top three look further and further ahead.
	var depth := {1: 0, 2: 0, 4: 0}
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for g in 6:
		var board := R.start()
		var side := R.DARK
		for k in 10 + g * 2:
			var moves := R.legal_moves(board, side, true)
			if moves.is_empty():
				break
			board = R.apply(board, moves[rng.randi() % moves.size()])
			side = -side
		if R.legal_moves(board, side, true).size() < 2:
			continue
		for level in depth:
			depth[level] += int(AI.choose(board, side, true, level, null)["depth"])
	expect(depth[1] < depth[2] and depth[2] < depth[4], "Walt, Rosa and Otis look further in turn (%s)" % str(depth))
	expect(AI.step(3, -1) == -1 and AI.step(4, 1) == -1 and AI.step(0, 1) == 5, "one step up and down the row")
	print("test_levels %s, checks=%d failures=%d" % [line, checks, failures])
	quit(1 if failures > 0 else 0)
