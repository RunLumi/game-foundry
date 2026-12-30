extends SceneTree
## The look back tells the truth: the turn it names is one of the player's, its move is legal and
## not the one played, and from there equal players do clearly better with that move than with the
## one played. Seeded, so every machine sees the same games.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const LookBack = preload("res://scripts/look_back.gd")
const LOSSES := 36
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


func _on(history: Array, rng: RandomNumberGenerator) -> float:
	var h := history
	var board: Array = h[h.size() - 1]["board"]
	var side: int = h[h.size() - 1]["side"]
	while true:
		var w := R.winner(board, side, true)
		if w != 0:
			return 1.0 if w == R.DARK else 0.0
		if R.is_draw(h):
			return 0.5
		var m: Dictionary = AI.choose(board, side, true, 5, rng, h)["move"]
		h = R.record(h, board, m)
		board = R.apply(board, m)
		side = -side
	return 0.0


func _run() -> void:
	expect(LookBack.find(R.start_history(), R.DARK, true).is_empty(), "nothing to look back on at the start")
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var lost := 0
	var found := 0
	var better := 0.0
	var played := 0.0
	while lost < LOSSES:
		var board := R.start()
		var history := R.start_history()
		var side := R.DARK
		while R.winner(board, side, true) == 0 and not R.is_draw(history):
			var m: Dictionary = AI.choose(board, side, true, 0 if side == R.DARK else 5, rng, history)["move"]
			history = R.record(history, board, m)
			board = R.apply(board, m)
			side = -side
		if R.winner(board, side, true) != R.LIGHT:
			continue
		lost += 1
		var copy := history.duplicate(true)
		var f := LookBack.find(history, R.DARK, true)
		expect(history == copy, "the look back changes nothing")
		if f.is_empty():
			continue
		found += 1
		var at: int = f["at"]
		expect(int(history[at]["side"]) == R.DARK, "it names one of your turns")
		var there: Array = history[at]["board"]
		expect(R.legal_moves(there, R.DARK, true).has(f["move"]), "its move is legal")
		expect(R.apply(there, f["move"]) != history[at + 1]["board"], "its move is not the one you played")
		var turn := 0
		for i in at + 1:
			turn += 1 if int(history[i]["side"]) == R.DARK else 0
		expect(int(f["turn"]) == turn, "the turn number counts your turns")
		better += _on(R.record(history.slice(0, at + 1), there, f["move"]), rng)
		played += _on(history.slice(0, at + 2), rng)
	expect(found >= LOSSES * 2 / 3, "most lost games have such a turn (%d of %d)" % [found, LOSSES])
	expect(better >= played + found * 0.08, "the better move does better between equals (%.1f to %.1f of %d)" % [better, played, found])
	print("test_look_back lost=%d found=%d points with the better move %.1f, with the played one %.1f, checks=%d failures=%d" % [lost, found, better, played, checks, failures])
	quit(1 if failures > 0 else 0)
