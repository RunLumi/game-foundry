extends SceneTree
## The computer (scripts/ai.gd): legal moves over seeded positions and all levels, repeatable answers,
## no change to the state, mate in one, rooks not hung, cancel, hint facts, and Viktor's time.
## Ladder matches are in test_ai_b.gd and test_ai_c.gd. Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const E = preload("res://scripts/ai_eval.gd")
const LEVELS := ["gentle", "fair", "steady", "sharp"]
## Budget for the many-position checks (speed is measured separately at the default budget).
const QUICK_BUDGET := 1500

var checks := 0
var failures := 0


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	test_legal_moves()
	test_repeatable()
	test_unchanged()
	test_mate_in_one()
	test_rook_not_hung()
	test_cancel()
	test_hint_facts()
	test_allows_mate()
	test_sharp_time()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## A position reached by playing `plies` moves of the gentle level from the start, with the seed.
func midgame(plies: int, seed_value: int) -> Dictionary:
	var st := R.new_game(0)
	var r := rng(seed_value)
	var search := AI.Search.new()
	for i in plies:
		var m := AI.choose(st, "gentle", r, search, QUICK_BUDGET)
		if m < 0:
			break
		st = R.play(st, m)
	return st


## Random sparse position with both generals in their palaces, side 0 to move; {} when not usable.
func random_position(r: RandomNumberGenerator, extra_min: int, extra_max: int) -> Dictionary:
	var board := PackedInt32Array()
	board.resize(R.POINTS)
	board.fill(0)
	# Side 0 general: palace files 3 to 5, rows 7 to 9 (point = row * 9 + col).
	var k0 := (7 + r.randi_range(0, 2)) * 9 + 3 + r.randi_range(0, 2)
	var k1 := r.randi_range(0, 2) * 9 + 3 + r.randi_range(0, 2)
	board[k0] = R.GENERAL
	board[k1] = R.GENERAL | (1 << 4)
	var kinds := [R.ROOK, R.HORSE, R.CANNON, R.SOLDIER, R.ADVISOR, R.ELEPHANT]
	for i in r.randi_range(extra_min, extra_max):
		var p := r.randi_range(0, R.POINTS - 1)
		if board[p] == 0:
			board[p] = kinds[r.randi_range(0, kinds.size() - 1)] | (r.randi_range(0, 1) << 4)
	if R.in_check(board, 1):
		return {}
	var st := R.from_position(Array(board), 0)
	return st if st.over == "" else {}


## Every legal move that ends the game with the foe lost (mate, or the foe has no reply).
func is_win(st: Dictionary, m: int) -> bool:
	var nxt: Dictionary = R.play(st, m)
	return (nxt.over == "mate" or nxt.over == "stuck") and nxt.winner == st.turn


func mates_in_one(st: Dictionary) -> Array:
	var out := []
	for m in R.legal_moves(st):
		if is_win(st, m):
			out.append(m)
	return out


func test_legal_moves() -> void:
	var count := 0
	for g in 44:
		var plies := 2 + (g * 3) % 40
		var st := midgame(plies, 500 + g)
		if st.over != "":
			continue
		for level in LEVELS:
			var r := rng(77 + g)
			var m := AI.choose(st, level, r, AI.Search.new(), QUICK_BUDGET)
			expect(R.legal_moves(st).has(m), "legal move: game %d, %d plies, %s" % [g, plies, level])
		count += 1
	expect(count >= 40, "at least 40 positions checked, got %d" % count)
	print("legal moves: %d positions x %d levels" % [count, LEVELS.size()])


func test_repeatable() -> void:
	var st := midgame(14, 3)
	var from_log: Dictionary = R.replay(0, st.log)
	expect(from_log.board == st.board and from_log.turn == st.turn, "replay reproduces the position")
	for level in LEVELS:
		var a := AI.choose(st, level, rng(7), AI.Search.new(), QUICK_BUDGET)
		var b := AI.choose(st, level, rng(7), AI.Search.new(), QUICK_BUDGET)
		var c := AI.choose(from_log, level, rng(7), AI.Search.new(), QUICK_BUDGET)
		expect(a >= 0 and a == b and a == c, "same seed and log give the same answer: " + level)
	var s2 := midgame(6, 9)
	var first := AI.choose(s2, "sharp", rng(1), AI.Search.new(), QUICK_BUDGET)
	expect(first == AI.choose(s2, "sharp", rng(1), AI.Search.new(), QUICK_BUDGET), "Viktor repeats its answer")


func test_unchanged() -> void:
	var st := midgame(20, 4)
	var board0: PackedInt32Array = st.board.duplicate()
	var log0: Array = st.log.duplicate()
	var turn0: int = st.turn
	var search := AI.Search.new()
	for level in LEVELS:
		AI.choose(st, level, rng(2), search, QUICK_BUDGET)
	AI.hint(st, search, QUICK_BUDGET)
	expect(st.board == board0 and st.log == log0 and st.turn == turn0, "the state is not changed")


func test_mate_in_one() -> void:
	var r := rng(21)
	var found: Array = []
	var tries := 0
	while found.size() < 20 and tries < 20000:
		tries += 1
		var st := random_position(r, 2, 5)
		if st.is_empty() or mates_in_one(st).is_empty():
			continue
		found.append(st)
	expect(found.size() >= 20, "found %d mate-in-one positions, need 20" % found.size())
	for st in found:
		var mates := mates_in_one(st)
		var steady := AI.choose(st, "steady", rng(5), AI.Search.new(), QUICK_BUDGET)
		var sharp := AI.choose(st, "sharp", rng(5), AI.Search.new(), QUICK_BUDGET)
		expect(mates.has(steady), "Nora takes mate in one")
		expect(mates.has(sharp), "Viktor takes mate in one")
	print("mate in one: %d positions" % found.size())


## Positions where one of side 0's rooks is attacked and not defended, and a saving move exists.
## Viktor's move must leave no rook hanging.
func test_rook_not_hung() -> void:
	var r := rng(41)
	var checked := 0
	var tries := 0
	while checked < 12 and tries < 20000:
		tries += 1
		var st := random_position(r, 3, 7)
		if st.is_empty():
			continue
		var b: PackedInt32Array = st.board
		var hangs_rook := false
		for p in R.POINTS:
			if b[p] == (R.ROOK | 0) and R.attacked(b, p, 1) and E.see(b, p, 1) > 0:
				hangs_rook = true
		if not hangs_rook or not someone_saves_rook(st):
			continue
		checked += 1
		var m := AI.choose(st, "sharp", rng(3), AI.Search.new(), QUICK_BUDGET)
		var after: PackedInt32Array = b.duplicate()
		R.apply_fast(after, m)
		expect(not rook_taken_next(after), "Viktor does not leave a rook hanging (position %d)" % checked)
	expect(checked >= 12, "found %d positions with a hanging rook, need 12" % checked)


## True when some legal move leaves none of side 0's rooks hanging (so the test can ask for one).
func someone_saves_rook(st: Dictionary) -> bool:
	for m in R.legal_moves(st):
		var after: PackedInt32Array = st.board.duplicate()
		R.apply_fast(after, m)
		if not rook_taken_next(after):
			return true
	return false


## True when side 1, to move on b, has a legal capture of one of side 0's rooks. A check that forces
## a reply is not a hanging rook: the capture is not legal while the check stands.
func rook_taken_next(b: PackedInt32Array) -> bool:
	for m in R.pseudo_moves(b, 1, true):
		var to := R.to_of(m)
		if b[to] != R.ROOK:
			continue
		var cap := R.apply_fast(b, m)
		var legal := not R.in_check(b, 1)
		R.undo_fast(b, m, cap)
		if legal:
			return true
	return false


func test_cancel() -> void:
	var st := midgame(18, 12)
	var search := AI.Search.new()
	search.cancel = true
	var m := AI.choose(st, "sharp", rng(1), search, 200000)
	expect(R.legal_moves(st).has(m), "a cancelled search still returns a legal move")
	expect(search.nodes <= 512, "a cancelled search stops within 256 nodes (used %d)" % search.nodes)
	search.cancel = false
	var full := AI.choose(st, "sharp", rng(1), AI.Search.new(), 200000)
	expect(R.legal_moves(st).has(full), "a search after cancel is legal")


## Hint kinds: each one checked on the board.
func test_hint_facts() -> void:
	var kinds := {}
	for g in 24:
		var st := midgame(4 + g * 2, 300 + g)
		if st.over != "":
			continue
		var h := AI.hint(st, AI.Search.new(), QUICK_BUDGET)
		var m: int = h.m
		var kind: String = h.kind
		expect(R.legal_moves(st).has(m), "hint move is legal")
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		var side: int = st.turn
		var b: PackedInt32Array = st.board.duplicate()
		var to := R.to_of(m)
		var victim: int = b[to]
		var hang_before := E.hanging(b, side)
		var was_check := R.in_check(b, side)
		R.apply_fast(b, m)
		if kind == "mate":
			expect(is_win(st, m), "hint says mate: it is")
		elif kind == "take":
			expect(victim != 0 and (victim >> 4) != side, "hint says take: a piece of the foe is taken")
		elif kind == "safe":
			expect((was_check and not R.in_check(b, side)) or E.hanging(b, side) < hang_before, "hint says safe: it is")
		elif kind == "check":
			expect(R.in_check(b, 1 - side), "hint says check: the foe is in check")
		else:
			expect(kind == "look", "hint kind is one of the five: " + kind)
	print("hint kinds: %s" % str(kinds))


## E.allows_mate (board level, used by Pearl) against the rules' own replay, for every move of random positions:
## true when the foe has a reply after which side 0 has no legal move. Both answers must occur.
func test_allows_mate() -> void:
	var r := rng(55)
	var yes := 0
	var no := 0
	var positions := 0
	while positions < 40:
		var st := random_position(r, 2, 6)
		if st.is_empty():
			continue
		positions += 1
		for m in R.legal_moves(st):
			var want := false
			var nxt: Dictionary = R.play(st, m)
			if nxt.over == "":
				for reply in R.legal_moves(nxt):
					var s2: Dictionary = R.play(nxt, reply)
					if (s2.over == "mate" or s2.over == "stuck") and s2.winner == 1 - st.turn:
						want = true
						break
			var got: bool = E.allows_mate(st.board, m, st.turn)
			expect(got == want, "allows_mate agrees with the rules (position %d)" % positions)
			if want:
				yes += 1
			else:
				no += 1
	expect(yes > 0 and no > 0, "allows_mate has true and false cases (%d true, %d false)" % [yes, no])
	print("allows_mate: %d true, %d false" % [yes, no])


## Viktor at its default budget: the slowest move over a set of positions, which must stay under 2 s.
func test_sharp_time() -> void:
	var slowest := 0
	var worst_nodes := 0
	for g in 8:
		var st := midgame(10 + g * 6, 900 + g)
		if st.over != "":
			continue
		var t0 := Time.get_ticks_msec()
		var search := AI.Search.new()
		AI.choose(st, "sharp", rng(1), search)
		var ms := Time.get_ticks_msec() - t0
		slowest = maxi(slowest, ms)
		worst_nodes = maxi(worst_nodes, search.nodes)
	print("sharp slowest move: %d ms (nodes %d, budget %d)" % [slowest, worst_nodes, AI.SHARP_BUDGET])
	expect(slowest <= 2000, "Viktor answers within 2 s (slowest %d ms)" % slowest)
