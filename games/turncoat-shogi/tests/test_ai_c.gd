extends SceneTree
## The ladder, part 2: Arlo against Hugo and Freya against Arlo (20 games each, alternating colours), and
## the head start: Hugo against Arlo without rook and bishop (20 games, Arlo plays side 1). Run with
## `-- seedset=N` for another fixed seed set. Prints results and checks=N failures=M.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")

const MAX_PLIES := 200
const MATCH_FREYA_BUDGET := 1200
const MATCH_STEADY_BUDGET := 60000
const UNIT := [0, 1, 3, 3, 4, 5, 6, 8, 0, 5, 5, 5, 5, 0, 8, 10]

var checks := 0
var failures := 0


func _initialize() -> void:
	var shift := seed_offset()
	var started := Time.get_ticks_msec()
	var arlo_hugo := match_run(5, "steady", MATCH_STEADY_BUDGET, "hugo", 0, 20, 9000 + shift, MAX_PLIES, "Arlo vs Hugo")
	expect(arlo_hugo.wins >= 13, "Arlo beats Hugo in at least 13 of 20 (got %d)" % arlo_hugo.wins)
	var freya_arlo := match_run(5, "sharp", MATCH_FREYA_BUDGET, "steady", MATCH_STEADY_BUDGET, 20, 11000 + shift, MAX_PLIES, "Freya vs Arlo")
	expect(freya_arlo.wins >= 13, "Freya beats Arlo in at least 13 of 20 (got %d)" % freya_arlo.wins)
	# A head start helps the weaker side: without rook and bishop Arlo wins far fewer games. (Hugo often
	# cannot finish them off, so this counts Arlo's wins, not Hugo's.)
	var helped := match_run(5, "fair", MATCH_FREYA_BUDGET, "steady", MATCH_STEADY_BUDGET, 20, 12000 + shift, MAX_PLIES, "Hugo vs Arlo without rook and bishop", 3)
	expect(helped.losses <= 10, "Arlo without rook and bishop wins at most 10 of 20 (got %d; %d of 20 with them)" % [helped.losses, arlo_hugo.wins])
	print("seed_shift=%d run_ms=%d" % [shift, Time.get_ticks_msec() - started])
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func seed_offset() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("seedset="):
			return int(arg.substr(8)) * 100000
	return 0


func rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## The simple player: the most valuable piece it can take, otherwise a random legal move.
func simple_move(st: Dictionary, r: RandomNumberGenerator) -> int:
	var legal := R.legal_moves(st)
	if legal.is_empty():
		return -1
	var best := -1
	var best_v := 0
	for m in legal:
		var v: int = UNIT[st.board[R.to_of(m)] & 15] if st.board[R.to_of(m)] != 0 else 0
		if v > best_v:
			best_v = v
			best = m
	if best >= 0:
		return best
	return legal[r.randi_range(0, legal.size() - 1)]


## A person who knows the moves and has played a few games. Takes a mate in one when there is one; else
## the most valuable piece that is not protected; else moves an attacked piece worth 4 or more to a safe
## square; else a random legal move that does not lose a piece at once, preferring forward moves.
## It does not look further ahead than that.
func casual_move(st: Dictionary, r: RandomNumberGenerator) -> int:
	var legal := R.legal_moves(st)
	if legal.is_empty():
		return -1
	var n: int = st.n
	var side: int = st.turn
	var b: PackedInt32Array = st.board.duplicate()
	var h := [st.hands[0].duplicate(), st.hands[1].duplicate()]
	for m in legal:
		var nxt: Dictionary = R.play(st, m)
		if nxt.over == "mate" and nxt.winner == side:
			return m
	var best := -1
	var best_v := 0
	for m in legal:
		var to := R.to_of(m)
		if R.from_of(m) >= R.DROP_BASE or b[to] == 0:
			continue
		var v: int = UNIT[b[to] & 15]
		var cap := R.apply_fast(b, h, m, side)
		var protected := R.attacked(b, n, to, 1 - side)
		R.undo_fast(b, h, m, side, cap)
		if not protected and v > best_v:
			best_v = v
			best = m
	if best >= 0:
		return best
	var escapes: Array = []
	for m in legal:
		var fr := R.from_of(m)
		if fr >= R.DROP_BASE or UNIT[b[fr] & 15] < 4 or not R.attacked(b, n, fr, 1 - side):
			continue
		var cap := R.apply_fast(b, h, m, side)
		var safe := not R.attacked(b, n, R.to_of(m), 1 - side)
		R.undo_fast(b, h, m, side, cap)
		if safe:
			escapes.append(m)
	if not escapes.is_empty():
		return escapes[r.randi_range(0, escapes.size() - 1)]
	var safe_moves: Array = []
	var forward: Array = []
	for m in legal:
		var to := R.to_of(m)
		var fr := R.from_of(m)
		var cap := R.apply_fast(b, h, m, side)
		var ok := not R.attacked(b, n, to, 1 - side) or R.attacked(b, n, to, side)
		R.undo_fast(b, h, m, side, cap)
		if not ok:
			continue
		safe_moves.append(m)
		var forward_now := int(float(to) / n) < int(float(fr) / n) if side == 0 else int(float(to) / n) > int(float(fr) / n)
		if fr < R.DROP_BASE and forward_now:
			forward.append(m)
	if not forward.is_empty() and r.randf() < 0.7:
		return forward[r.randi_range(0, forward.size() - 1)]
	if not safe_moves.is_empty():
		return safe_moves[r.randi_range(0, safe_moves.size() - 1)]
	return legal[r.randi_range(0, legal.size() - 1)]


func pick(level: String, st: Dictionary, r: RandomNumberGenerator, search: AI.Search, budget: int) -> int:
	match level:
		"simple":
			return simple_move(st, r)
		"casual":
			return casual_move(st, r)
		"hugo":
			return AI.choose(st, "fair", r, search, budget)
	return AI.choose(st, level, r, search, budget)


## One game, side a moving first when a_side is 0. Returns +1 when a wins, -1 when b wins, 0 for a
## draw or a stop. `errors` counts moves that were not legal.
func play_game(n: int, a_side: int, a: Dictionary, b: Dictionary, seed_value: int, plies_cap: int, head: int = 0) -> Dictionary:
	var st := R.new_game(n, head)
	var r := rng(seed_value)
	var search := AI.Search.new()
	var errors := 0
	var plies := 0
	while st.over == "" and plies < plies_cap:
		var eng: Dictionary = a if st.turn == a_side else b
		var m := pick(eng.level, st, r, search, eng.budget)
		if m < 0:
			break
		var nxt: Dictionary = R.play(st, m)
		if is_same(nxt, st):
			errors += 1
			break
		st = nxt
		plies += 1
	var result := 0
	if st.over != "" and st.winner >= 0:
		result = 1 if st.winner == a_side else -1
	return {"result": result, "errors": errors, "plies": plies}


## Alternating colours without a head start. With a head start (head > 0) the engine b is the side that
## lacks the piece and plays side 1 in every game; a plays side 0.
func match_run(n: int, level_a: String, budget_a: int, level_b: String, budget_b: int, games: int, seed_base: int, cap: int, label: String, head: int = 0) -> Dictionary:
	var a := {"level": level_a, "budget": budget_a}
	var b := {"level": level_b, "budget": budget_b}
	var wins := 0
	var losses := 0
	var draws := 0
	var errors := 0
	var started := Time.get_ticks_msec()
	var longest := 0
	for g in games:
		var a_side := 0 if head > 0 else g % 2
		var res := play_game(n, a_side, a, b, seed_base + g, cap, head)
		wins += 1 if res.result == 1 else 0
		losses += 1 if res.result == -1 else 0
		draws += 1 if res.result == 0 else 0
		errors += res.errors
		longest = maxi(longest, res.plies)
	var ms := Time.get_ticks_msec() - started
	print("%s: %d games: %d wins, %d losses, %d draws, %d illegal, %d ms (longest %d plies)" % [label, games, wins, losses, draws, errors, ms, longest])
	expect(errors == 0, label + ": no illegal moves")
	return {"wins": wins, "losses": losses, "draws": draws, "errors": errors}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)
