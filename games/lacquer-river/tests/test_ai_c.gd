extends SceneTree
## The ladder, part 2: the casual player against Nora (steady) and Viktor (sharp), and the neighbour rungs:
## Walter beats Pearl, Nora beats Walter, Viktor beats Nora. Seeded matches with a few random opening plies,
## alternating colours, games capped at 160 plies, an undecided game judged by material (points).
## Targets: casual about 15 percent against Nora and hardly ever against Viktor. Part 1 is test_ai_b.gd.
## Run with `-- seedset=N games=K` for another fixed seed set and game count. Prints results; checks=N
## failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const E = preload("res://scripts/ai_eval.gd")

const MAX_PLIES := 160
## Viktor in the ladder matches gets a quarter of its default node budget (ai.gd SHARP_BUDGET), so that
## the matches fit in about a minute on the build machine. Its default budget is timed in test_ai.gd.
const MATCH_SHARP_BUDGET := 1500
const OPENING_PLIES := 4
const GAMES := 24  # both seed sets were checked at this size
## Points per type for the casual player's own counting (soldier 1 ... rook 9, as in ai_eval.gd / 100).
const UNIT := [0, 0, 2, 2, 4, 9, 5, 1]

var checks := 0
var failures := 0
var games_per_match := GAMES


func _initialize() -> void:
	var shift := seed_offset()
	games_per_match = games_arg()
	var started := Time.get_ticks_msec()
	var vs_nora := match_run("casual", "steady", 10000 + shift, "casual vs Nora")
	band(vs_nora, 0.05, 0.25, "casual vs Nora")
	var vs_viktor := match_run("casual", "sharp", 12000 + shift, "casual vs Viktor")
	band(vs_viktor, 0.0, 0.08, "casual vs Viktor")
	var walter_pearl := match_run("fair", "gentle", 14000 + shift, "Walter vs Pearl")
	band(walter_pearl, 0.6, 1.0, "Walter vs Pearl")
	var nora_walter := match_run("steady", "fair", 16000 + shift, "Nora vs Walter")
	band(nora_walter, 0.6, 1.0, "Nora vs Walter")
	var viktor_nora := match_run("sharp", "steady", 18000 + shift, "Viktor vs Nora")
	band(viktor_nora, 0.6, 1.0, "Viktor vs Nora")
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func seed_offset() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seedset="):
			return int(arg.substr(8)) * 100000
	return 0


func games_arg() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("games="):
			return int(arg.substr(6))
	return GAMES


func band(rate: float, low: float, high: float, label: String) -> void:
	expect(rate >= low and rate <= high, "%s: win rate %.2f, band %.2f to %.2f" % [label, rate, low, high])


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## The casual player: takes a mate in one; else the most valuable piece that nothing protects; else moves an
## attacked piece worth a horse or more to a safe point; else a forward move that is not hung; else any
## legal move at random. It does not look further ahead than that.
func casual_move(st: Dictionary, r: RandomNumberGenerator) -> int:
	var legal: Array = R.legal_moves(st)
	if legal.is_empty():
		return -1
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	for m in legal:
		var nxt: Dictionary = R.play(st, m)
		if (nxt.over == "mate" or nxt.over == "stuck") and nxt.winner == side:
			return m
	var best := -1
	var best_v := 0
	for m in legal:
		var to := R.to_of(m)
		if b[to] == 0:
			continue
		var v: int = UNIT[b[to] & 15]
		var cap := R.apply_fast(b, m)
		var protected := R.attacked(b, to, 1 - side)
		R.undo_fast(b, m, cap)
		if not protected and v > best_v:
			best_v = v
			best = m
	if best >= 0:
		return best
	var escapes: Array = []
	for m in legal:
		var fr := R.from_of(m)
		if (b[fr] & 15) == R.GENERAL or UNIT[b[fr] & 15] < 4 or not R.attacked(b, fr, 1 - side):
			continue
		var cap := R.apply_fast(b, m)
		var safe := not R.attacked(b, R.to_of(m), 1 - side)
		R.undo_fast(b, m, cap)
		if safe:
			escapes.append(m)
	if not escapes.is_empty():
		return escapes[r.randi_range(0, escapes.size() - 1)]
	var safe_moves: Array = []
	var forward: Array = []
	for m in legal:
		var fr := R.from_of(m)
		var to := R.to_of(m)
		var cap := R.apply_fast(b, m)
		var ok := not R.attacked(b, to, 1 - side) or R.attacked(b, to, side)
		R.undo_fast(b, m, cap)
		if not ok:
			continue
		safe_moves.append(m)
		if E.advance(to, side) > E.advance(fr, side):
			forward.append(m)
	if not forward.is_empty() and r.randf() < 0.7:
		return forward[r.randi_range(0, forward.size() - 1)]
	if not safe_moves.is_empty():
		return safe_moves[r.randi_range(0, safe_moves.size() - 1)]
	return legal[r.randi_range(0, legal.size() - 1)]


func pick(level: String, st: Dictionary, r: RandomNumberGenerator, search: AI.Search) -> int:
	if level == "casual":
		return casual_move(st, r)
	return AI.choose(st, level, r, search, MATCH_SHARP_BUDGET if level == "sharp" else 0)


## Opening: a few random legal plies, the same for both colours of a seed.
func opening(seed_value: int) -> Dictionary:
	var st := R.new_game(0)
	var r := rng(seed_value)
	for i in OPENING_PLIES:
		var legal: Array = R.legal_moves(st)
		st = R.play(st, legal[r.randi_range(0, legal.size() - 1)])
	return st


## One game: returns +1 when a wins, -1 when b wins, 0 for a draw. An undecided game is judged by
## material: the side with more points on the board wins, equal material is a draw.
func play_game(level_a: String, level_b: String, a_side: int, seed_value: int) -> Dictionary:
	var st := opening(seed_value)
	var r := rng(seed_value * 7 + 1)
	var search := AI.Search.new()
	var illegal := 0
	var plies := 0
	while st.over == "" and plies < MAX_PLIES:
		var level := level_a if st.turn == a_side else level_b
		var m := pick(level, st, r, search)
		if m < 0:
			break
		if not R.legal_moves(st).has(m):
			illegal += 1
			break
		st = R.play(st, m)
		plies += 1
	var result := 0
	if st.over != "" and st.winner >= 0:
		result = 1 if st.winner == a_side else -1
	elif st.over == "":
		var lead := E.evaluate(st.board, a_side)
		result = 1 if lead > 0 else (-1 if lead < 0 else 0)
	return {"result": result, "illegal": illegal, "plies": plies}


## Returns a's score over the games (a win 1, a draw half), with colours alternating.
func match_run(level_a: String, level_b: String, seed_base: int, label: String) -> float:
	var score := 0.0
	var wins := 0
	var losses := 0
	var draws := 0
	var illegal := 0
	var started := Time.get_ticks_msec()
	var longest := 0
	for g in games_per_match:
		var res := play_game(level_a, level_b, g % 2, seed_base + g)
		if res.result == 1:
			wins += 1
			score += 1.0
		elif res.result == -1:
			losses += 1
		else:
			draws += 1
			score += 0.5
		illegal += res.illegal
		longest = maxi(longest, res.plies)
	var rate := score / games_per_match
	print("%s: %d games: %d wins, %d losses, %d draws, score %.2f, %d illegal, %d ms (longest %d plies)" % [label, games_per_match, wins, losses, draws, rate, illegal, Time.get_ticks_msec() - started, longest])
	expect(illegal == 0, label + ": no illegal moves")
	return rate
