extends SceneTree
## A neighbour that is ahead does not repeat a position; draws say why; a neighbour reads only
## the board. Also with jumps optional.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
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


func _board(pieces: Dictionary) -> Array:
	var b: Array = []
	b.resize(32)
	b.fill(0)
	for k in pieces:
		b[k] = pieces[k]
	return b


func _run() -> void:
	# Three kings against one: from many starts Rosa must finish, not shuffle.
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var won := 0
	var games := 12
	for g in games:
		var squares: Array = range(32)
		for i in range(31, 0, -1):
			var j := rng.randi() % (i + 1)
			var t: int = squares[i]
			squares[i] = squares[j]
			squares[j] = t
		var board := _board({squares[0]: -2, squares[1]: -2, squares[2]: -2, squares[3]: 2})
		var history := [R.entry(board, R.LIGHT, false)]
		var side := R.LIGHT
		while R.winner(board, side, true) == 0 and not R.is_draw(history):
			var m: Dictionary = AI.choose(board, side, true, 2, rng, history)["move"]
			history = R.record(history, board, m)
			board = R.apply(board, m)
			side = -side
		won += 1 if R.winner(board, side, true) == R.LIGHT else 0
	expect(won >= games * 3 / 4, "Rosa wins three kings against one (%d of %d)" % [won, games])

	# Given the choice, the side that is ahead leaves a position it has been in.
	var b := _board({13: -2, 22: -2, 28: 2, 6: -1})
	var free: Dictionary = AI.choose(b, R.LIGHT, true, 2, null, [])["move"]
	var been := [R.entry(R.apply(b, free), R.DARK, false), R.entry(b, R.LIGHT, false)]
	expect(AI.choose(b, R.LIGHT, true, 2, null, been)["move"] != free, "Rosa does not go back to a position already played")

	expect(R.draw_reason([]) == "" and R.repeats([]) == 0, "no history, no draw")
	var a := R.start()
	var c := _board({0: -1, 31: 1})
	var rep := [R.entry(a, 1, false), R.entry(c, -1, true), R.entry(a, 1, true), R.entry(c, -1, true)]
	expect(R.repeats(rep) == 2 and R.draw_reason(rep) == "", "twice is a warning, not a draw")
	expect(R.draw_reason(rep + [R.entry(a, 1, true)]) == "repeat", "three times is a draw by repetition")
	var quiet: Array = []
	for k in 81:
		quiet.append({"board": [k], "side": 1, "progress": false})
	expect(R.draw_reason(quiet) == "quiet", "80 quiet moves are a draw for that reason")

	# With jumps optional every level still plays legal moves and finishes in good time.
	var slowest := 0
	for level in AI.LEVEL_ORDER:
		var board := R.start()
		var side := R.DARK
		for ply in (16 if level == 4 else 40):
			var moves := R.legal_moves(board, side, false)
			if moves.is_empty():
				break
			var pick := AI.choose(board, side, false, level if ply % 2 == 0 else 3, rng)
			expect(moves.has(pick["move"]), "level %d plays a legal move with jumps optional" % level)
			expect(int(pick["nodes"]) <= int(AI.config(level)["budget"]), "level %d keeps its budget" % level)
			slowest = maxi(slowest, int(pick["ms"]))
			board = R.apply(board, pick["move"])
			side = -side
	print("test_manners three kings v one: %d of %d won, slowest move %d ms, checks=%d failures=%d" % [won, games, slowest, checks, failures])
	quit(1 if failures > 0 else 0)
