extends SceneTree
## Lacquer River (Xiangqi) rules: published perft counts, every refusal reason, blocks, endings,
## replay, seeded random games and a differential check of attacked().
## Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const REASONS := ["over", "own", "leg", "eye", "river", "palace", "screen", "between", "facing", "open", "reach"]

var checks := 0
var failures := 0
var reasons_seen := {}


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	test_perft()
	test_own_and_reach()
	test_horse_leg()
	test_elephant_eye_and_river()
	test_palace_limits()
	test_soldiers()
	test_cannon()
	test_rook_between()
	test_facing_and_open()
	test_facing_as_checker()
	test_mate_stuck_and_reasons()
	test_repetition_and_perpetual()
	test_quiet_and_long()
	test_blocks()
	test_taken_with_head_starts()
	test_play_and_replay()
	var games: Array = test_random_games()
	test_differential(games)
	test_why_not_matches_legal(games)
	test_all_reasons_seen()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func sq(r: int, c: int) -> int:
	return r * 9 + c


func board_of(pieces: Array) -> PackedInt32Array:
	var b := PackedInt32Array()
	b.resize(90)
	for pc in pieces:
		b[sq(pc[0], pc[1])] = pc[2] | (pc[3] << 4)
	return b


func state_of(pieces: Array, turn: int) -> Dictionary:
	var st: Dictionary = R.from_position(Array(board_of(pieces)), turn)
	expect(not st.is_empty(), "position accepted turn %d" % turn)
	return st


func wn(st: Dictionary, from: int, to: int) -> String:
	var r: String = R.why_not(st, from, to)
	reasons_seen[r] = true
	return r


func perft(board: PackedInt32Array, turn: int, depth: int) -> int:
	if depth == 0:
		return 1
	var moves: PackedInt32Array = R.legal_packed(board, turn)
	if depth == 1:
		return moves.size()
	var total := 0
	for m in moves:
		var cap: int = R.apply_fast(board, m)
		total += perft(board, 1 - turn, depth - 1)
		R.undo_fast(board, m, cap)
	return total


func test_perft() -> void:
	var st: Dictionary = R.new_game(0)
	for pair in [[1, 44], [2, 1920]]:
		var got: int = perft(st.board.duplicate(), 0, pair[0])
		expect(got == pair[1], "start perft %d = %d, want %d" % [pair[0], got, pair[1]])
	var began: int = Time.get_ticks_msec()
	var got3: int = perft(st.board.duplicate(), 0, 3)
	var ms: int = maxi(Time.get_ticks_msec() - began, 1)
	expect(got3 == 79666, "start perft 3 = %d, want 79666" % got3)
	print("perft3 leaves=%d ms=%d" % [got3, ms])


func test_own_and_reach() -> void:
	var st: Dictionary = R.new_game(0)
	expect(wn(st, sq(9, 0), sq(9, 1)) == "own", "own: target holds own piece")
	expect(wn(st, sq(0, 1), sq(2, 0)) == "own", "own: side 1 piece on side 0 move")
	expect(wn(st, sq(8, 0), sq(7, 0)) == "own", "own: empty start point")
	expect(wn(st, sq(9, 1), sq(6, 1)) == "reach", "reach: horse cannot go straight three")
	expect(wn(st, sq(9, 1), sq(9, 1)) == "reach", "reach: same point")
	expect(wn(st, sq(9, 0), sq(8, 0)) == "", "rook steps one forward in the start")
	expect(wn(st, sq(9, 0), sq(5, 0)) == "between", "rook path blocked by soldier")
	expect(not R.legal_moves(st).is_empty(), "start has legal moves")


func test_horse_leg() -> void:
	var st := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [8, 1, 7, 0], [9, 1, 4, 0]], 0)
	var h := sq(9, 1)
	expect(wn(st, h, sq(7, 0)) == "leg", "horse: leg (8,1) occupied blocks (7,0)")
	expect(wn(st, h, sq(7, 2)) == "leg", "horse: leg (8,1) occupied blocks (7,2)")
	expect(wn(st, h, sq(8, 3)) == "", "horse: other leg (9,2) empty, jump to (8,3)")
	var bl: Array = R.blocks(st.board, h)
	expect(bl.size() == 1 and bl[0].kind == "leg" and bl[0].at == sq(8, 1), "blocks: leg bar on (8,1)")
	if bl.size() == 1:
		var to: Array = bl[0].to.duplicate()
		to.sort()
		expect(to == [sq(7, 0), sq(7, 2)], "blocks: lost jumps are (7,0) and (7,2)")
	var free := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [9, 1, 4, 0]], 0)
	expect(wn(free, h, sq(7, 0)) == "", "horse: no leg blocker, jump is legal")


func test_elephant_eye_and_river() -> void:
	var eye := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [8, 3, 7, 0], [9, 2, 3, 0]], 0)
	expect(wn(eye, sq(9, 2), sq(7, 4)) == "eye", "elephant: eye (8,3) occupied")
	expect(wn(eye, sq(9, 2), sq(7, 0)) == "", "elephant: other eye (8,1) empty")
	var bl: Array = R.blocks(eye.board, sq(9, 2))
	expect(bl.size() == 1 and bl[0].kind == "eye" and bl[0].at == sq(8, 3), "blocks: eye bar on (8,3)")
	if bl.size() == 1:
		expect(bl[0].to == [sq(7, 4)], "blocks: lost jump is (7,4)")
	var rv := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [6, 5, 7, 0], [5, 4, 3, 0]], 0)
	expect(wn(rv, sq(5, 4), sq(3, 2)) == "river", "elephant: may not cross the river")
	expect(wn(rv, sq(5, 4), sq(3, 6)) == "river", "elephant: may not cross to (3,6)")
	expect(wn(rv, sq(5, 4), sq(7, 2)) == "", "elephant: back into own side")
	expect(wn(rv, sq(5, 4), sq(7, 6)) == "eye", "elephant: eye (6,5) occupied by soldier")
	var none: Array = R.blocks(rv.board, sq(5, 4))
	expect(none.size() == 1 and none[0].kind == "eye", "blocks: elephant eye (6,5) only")


func test_palace_limits() -> void:
	var gen := state_of([[0, 3, 1, 1], [9, 5, 1, 0]], 0)
	expect(wn(gen, sq(9, 5), sq(9, 6)) == "palace", "general may not leave the palace")
	expect(wn(gen, sq(9, 5), sq(8, 5)) == "", "general steps up inside the palace")
	expect(wn(gen, sq(9, 5), sq(9, 4)) == "", "general steps across inside the palace")
	expect(wn(gen, sq(9, 5), sq(7, 5)) == "reach", "general moves one step only")
	expect(wn(gen, sq(9, 5), sq(8, 4)) == "reach", "general does not move diagonally")
	var adv := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [7, 5, 2, 0]], 0)
	expect(wn(adv, sq(7, 5), sq(6, 6)) == "palace", "advisor may not leave the palace")
	expect(wn(adv, sq(7, 5), sq(8, 4)) == "", "advisor steps diagonally in the palace")
	expect(wn(adv, sq(7, 5), sq(7, 6)) == "reach", "advisor does not move straight")


func test_soldiers() -> void:
	var st := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [6, 4, 7, 0], [4, 4, 7, 0], [2, 4, 7, 1], [5, 0, 7, 1]], 0)
	expect(wn(st, sq(6, 4), sq(5, 4)) == "", "soldier moves forward before the river")
	expect(wn(st, sq(6, 4), sq(6, 3)) == "reach", "soldier may not turn before the river")
	expect(wn(st, sq(6, 4), sq(7, 4)) == "reach", "soldier never moves backwards")
	expect(wn(st, sq(4, 4), sq(3, 4)) == "", "soldier moves forward after the river")
	expect(wn(st, sq(4, 4), sq(4, 3)) == "", "soldier turns sideways after the river")
	expect(wn(st, sq(4, 4), sq(4, 5)) == "", "soldier turns the other way after the river")
	expect(wn(st, sq(4, 4), sq(5, 4)) == "reach", "soldier still never moves backwards")
	var st1 := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [6, 4, 7, 0], [4, 4, 7, 0], [2, 4, 7, 1], [5, 0, 7, 1]], 1)
	expect(wn(st1, sq(2, 4), sq(3, 4)) == "", "side 1 soldier moves down before the river")
	expect(wn(st1, sq(2, 4), sq(2, 5)) == "reach", "side 1 soldier may not turn before the river")
	expect(wn(st1, sq(5, 0), sq(6, 0)) == "", "side 1 soldier moves forward after the river")
	expect(wn(st1, sq(5, 0), sq(5, 1)) == "", "side 1 soldier turns after the river")
	expect(wn(st1, sq(5, 0), sq(4, 0)) == "reach", "side 1 soldier never moves backwards")


func test_cannon() -> void:
	var none := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 6, 0], [5, 4, 7, 1]], 0)
	expect(wn(none, sq(5, 0), sq(5, 1)) == "", "cannon moves with no piece between")
	expect(wn(none, sq(5, 0), sq(5, 4)) == "screen", "cannon takes with no screen: refused")
	expect(R.blocks(board_of([[5, 0, 6, 0], [5, 4, 7, 1]]), sq(5, 0)).is_empty(), "blocks: no screen, no bar")
	var one := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 6, 0], [5, 2, 7, 0], [5, 4, 7, 1]], 0)
	expect(wn(one, sq(5, 0), sq(5, 4)) == "", "cannon takes over exactly one screen")
	expect(wn(one, sq(5, 0), sq(5, 3)) == "between", "cannon moves to an empty point past a piece: refused")
	expect(wn(one, sq(5, 0), sq(5, 2)) == "own", "cannon does not take its own screen")
	var two := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 6, 0], [5, 2, 7, 0], [5, 3, 7, 0], [5, 4, 7, 1]], 0)
	expect(wn(two, sq(5, 0), sq(5, 4)) == "screen", "cannon takes over two screens: refused")
	expect(wn(two, sq(5, 0), sq(5, 5)) == "between", "cannon past two screens to empty: refused")
	var bl: Array = R.blocks(one.board, sq(5, 0))
	expect(bl.size() == 1 and bl[0].kind == "screen" and bl[0].at == sq(5, 2) and bl[0].to == [sq(5, 4)], "blocks: screen bar on (5,2) to (5,4)")
	var start: Dictionary = R.new_game(0)
	expect(wn(start, sq(7, 1), sq(2, 1)) == "screen", "start: cannon over no screen is refused")
	expect(wn(start, sq(7, 1), sq(1, 1)) == "between", "start: cannon past one piece to empty is refused")
	expect(wn(start, sq(7, 1), sq(0, 1)) == "", "start: cannon takes the horse over one screen")


func test_rook_between() -> void:
	var st := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 5, 0], [5, 2, 7, 0], [5, 4, 7, 1]], 0)
	expect(wn(st, sq(5, 0), sq(5, 1)) == "", "rook moves along an empty line")
	expect(wn(st, sq(5, 0), sq(5, 3)) == "between", "rook may not move past a piece")
	expect(wn(st, sq(5, 0), sq(5, 4)) == "between", "rook may not capture past a piece")
	expect(wn(st, sq(5, 0), sq(6, 1)) == "reach", "rook moves straight only")


func test_facing_and_open() -> void:
	var fac := state_of([[0, 3, 1, 1], [9, 4, 1, 0]], 0)
	expect(wn(fac, sq(9, 4), sq(9, 3)) == "facing", "general may not face the enemy general")
	expect(wn(fac, sq(9, 4), sq(9, 5)) == "", "general steps off the file")
	var pin := state_of([[0, 3, 1, 1], [9, 5, 1, 0], [7, 5, 5, 0], [0, 5, 5, 1]], 0)
	expect(wn(pin, sq(7, 5), sq(7, 6)) == "open", "pinned rook may not leave the file")
	expect(wn(pin, sq(7, 5), sq(6, 5)) == "", "pinned rook may move along the file")


func test_facing_as_checker() -> void:
	var board := board_of([[0, 3, 1, 1], [9, 3, 1, 0]])
	expect(R.in_check(board, 0), "facing general checks side 0")
	expect(R.in_check(board, 1), "facing general checks side 1")
	var st: Dictionary = R._state(board, 0, 0, [], 0)
	var cs: Array[int] = R.checkers(st)
	expect(cs == [sq(0, 3)], "checkers: the enemy general when facing")


func test_mate_stuck_and_reasons() -> void:
	var mate := state_of([[0, 3, 1, 1], [0, 5, 5, 0], [5, 3, 5, 0], [9, 5, 1, 0]], 1)
	expect(mate.over == "mate" and mate.winner == 0, "mate: side 1 lost by mate")
	expect(R.legal_moves(mate).is_empty(), "mate: no legal moves")
	expect(wn(mate, sq(0, 3), sq(1, 3)) == "over", "over: refused after mate")
	var reasons: Array = R.mate_reasons(mate)
	expect(reasons.size() == 2, "mate reasons: two palace steps")
	for r in reasons:
		if r.p == sq(1, 3):
			expect(r.kind == "covered" and r.by == [sq(5, 3)], "mate reasons: (1,3) covered by the rook on the file")
		elif r.p == sq(0, 4):
			expect(r.kind == "covered" and r.by == [sq(0, 5)], "mate reasons: (0,4) covered by the rook beside it")
		else:
			expect(false, "mate reasons: unexpected point %d" % r.p)
	var checked: Array[int] = R.checkers(mate)
	checked.sort()
	expect(checked == [sq(0, 5), sq(5, 3)], "checkers: both rooks check")
	var stuck := state_of([[0, 3, 1, 1], [1, 5, 5, 0], [5, 4, 5, 0], [9, 5, 1, 0]], 1)
	expect(stuck.over == "stuck" and stuck.winner == 0, "stuck: no legal move and not in check loses")
	var sr: Array = R.mate_reasons(stuck)
	expect(sr.size() == 2 and sr[0].kind == "covered" and sr[1].kind == "covered", "stuck reasons: both covered")
	var lone := state_of([[0, 3, 1, 1], [9, 5, 1, 0]], 1)
	expect(lone.over == "", "a lone general with moves is not over")


func test_repetition_and_perpetual() -> void:
	var st: Dictionary = state_of([[0, 3, 1, 1], [9, 5, 1, 0]], 0)
	var plies := [[86, 77], [3, 12], [77, 86], [12, 3]]
	for i in 2:
		for m in plies:
			st = R.play(st, R.move(m[0], m[1]))
	expect(st.over == "repeat" and st.winner == -1, "repeat: third occurrence without check is a draw")
	expect(st.log.size() == 8, "repeat: ended after eight plies")
	expect(R.legal_moves(st).is_empty(), "repeat: no moves after the draw")

	var pe := state_of([[0, 4, 1, 1], [9, 3, 1, 0], [0, 8, 5, 0]], 1)
	var cycle := [[4, 13], [8, 17], [13, 4], [17, 8]]
	var last: Dictionary = pe
	for i in 2:
		for m in cycle:
			last = R.play(last, R.move(m[0], m[1]))
	expect(last.over == "perpetual" and last.winner == 1, "perpetual: rook checks every time, side 0 loses")
	expect(last.checks == [0, 1, 0, 1, 0, 1, 0, 1], "perpetual: the rook gave check on its own moves only")

	var verdict: Array = R._repeat_verdict([1, 1, 1, 1], 0, 0)
	expect(verdict == ["repeat", -1], "both checking every move is a draw")
	var lose: Array = R._repeat_verdict([1, 0, 1, 0], 0, 0)
	expect(lose == ["perpetual", 1], "only side 0 checking every move loses")
	var mixed: Array = R._repeat_verdict([0, 1, 1, 0], 0, 0)
	expect(mixed == ["repeat", -1], "neither side checking every move is a draw")


func test_quiet_and_long() -> void:
	var st: Dictionary = state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 5, 0], [5, 4, 7, 1]], 0)
	st = R.play(st, R.move(86, 77))
	st = R.play(st, R.move(3, 12))
	st = R.play(st, R.move(77, 86))
	expect(st.quiet == 3 and st.over == "", "quiet counts plies without a capture")
	var near: Dictionary = state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 5, 0], [5, 4, 7, 1]], 0)
	near.quiet = 119
	var quiet_end: Dictionary = R.play(near, R.move(45, 46))
	expect(quiet_end.over == "quiet" and quiet_end.winner == -1, "quiet: 120 plies without a capture is a draw")
	var captured: Dictionary = R.play(near, R.move(45, 49))
	expect(captured.quiet == 0 and captured.over == "", "a capture resets the quiet count")
	var long_st: Dictionary = state_of([[0, 3, 1, 1], [9, 5, 1, 0], [5, 0, 5, 0], [5, 4, 7, 1]], 0)
	var pad_log := []
	var pad_checks := []
	for i in 399:
		pad_log.append(0)
		pad_checks.append(0)
	long_st.log = pad_log
	long_st.checks = pad_checks
	var long_end: Dictionary = R.play(long_st, R.move(45, 46))
	expect(long_end.log.size() == 400 and long_end.over == "long", "long: 400 moves is a draw")


func test_blocks() -> void:
	var empty := board_of([[0, 3, 1, 1], [9, 5, 1, 0]])
	expect(R.blocks(empty, sq(9, 1)).is_empty(), "blocks: none when nothing is in the way")
	expect(R.blocks(empty, sq(4, 4)).is_empty(), "blocks: none on an empty point")


func test_taken_with_head_starts() -> void:
	for h in 4:
		var st: Dictionary = R.new_game(h)
		var t: Array = R.taken(st)
		var all_zero := true
		for s in 2:
			for c in t[s]:
				if c != 0:
					all_zero = false
		expect(all_zero, "taken: head start %d counts nothing as taken" % h)
		var board: PackedInt32Array = st.board
		var cannon_at: int = sq(7, 1)
		var c_v: int = board[cannon_at]
		board[cannon_at] = 0
		var t2: Array = R.taken(st)
		expect(t2[0][R.CANNON] == 1 and t2[1][R.CANNON] == 0, "taken: one side 0 cannon missing (head %d)" % h)
		board[cannon_at] = c_v
		board[sq(2, 1)] = 0
		var t3: Array = R.taken(st)
		expect(t3[1][R.CANNON] == 1 and t3[0][R.CANNON] == 0, "taken: one side 1 cannon missing (head %d)" % h)
	expect(R.new_game(3).turn == 1, "head start: side 1 moves first")
	expect(R.new_game(0).turn == 0, "no head start: side 0 moves first")
	expect(R.new_game(3).board[0] == 0 and R.new_game(3).board[1] == 0, "head 3 removes the left rook and horse")


func test_play_and_replay() -> void:
	var st: Dictionary = R.new_game(0)
	var before_board: PackedInt32Array = st.board.duplicate()
	var before_log: int = st.log.size()
	var bad: Dictionary = R.play(st, R.move(sq(9, 1), sq(6, 1)))
	expect(is_same(bad, st), "play returns the same object when refused")
	var nxt: Dictionary = R.play(st, R.move(sq(9, 1), sq(7, 0)))
	expect(not is_same(nxt, st), "play returns a new state when legal")
	expect(st.board == before_board and st.log.size() == before_log and st.turn == 0, "play never mutates its state")
	expect(nxt.turn == 1 and nxt.log.size() == 1, "play moves the turn and logs the move")
	expect(R.replay(0, []).turn == 0, "replay of an empty log gives the start")
	var line := []
	var s2: Dictionary = R.new_game(0)
	for m in [R.move(sq(9, 1), sq(7, 0)), R.move(sq(0, 1), sq(2, 0)), R.move(sq(7, 1), sq(7, 4))]:
		s2 = R.play(s2, m)
		line.append(m)
	var floats: Array = JSON.parse_string(JSON.stringify(line))
	var rep: Dictionary = R.replay(0.0, floats)
	expect(not rep.is_empty() and rep.board == s2.board and rep.turn == s2.turn, "replay accepts JSON floats")
	expect(R.replay(0, [R.move(sq(9, 4), sq(9, 3))]).is_empty(), "replay: a refused move gives {}")
	expect(R.replay(0, [R.move(sq(1, 1), sq(1, 2))]).is_empty(), "replay: an illegal move gives {}")
	expect(R.replay("x", []).is_empty(), "replay: a string head gives {}")
	expect(R.replay(0, "abc").is_empty(), "replay: a string log gives {}")
	expect(R.replay(0, ["a"]).is_empty(), "replay: a string move gives {}")
	expect(R.replay(0, [null]).is_empty(), "replay: a null move gives {}")
	expect(R.replay(0, [1.5]).is_empty(), "replay: a fractional move gives {}")
	expect(R.replay(9, []).is_empty(), "replay: a head outside 0..3 gives {}")


func check_invariants(st: Dictionary) -> String:
	var b: PackedInt32Array = st.board
	var gens := [0, 0]
	for p in 90:
		var v: int = b[p]
		if v == 0:
			continue
		var s: int = v >> 4
		var t: int = v & 15
		@warning_ignore("integer_division")
		var r: int = p / 9
		var c: int = p % 9
		if t == R.GENERAL:
			gens[s] += 1
			if c < 3 or c > 5 or (s == 0 and r < 7) or (s == 1 and r > 2):
				return "general outside its palace"
		elif t == R.ADVISOR:
			if c < 3 or c > 5 or (s == 0 and r < 7) or (s == 1 and r > 2):
				return "advisor outside its palace"
		elif t == R.ELEPHANT:
			if (s == 0 and r < 5) or (s == 1 and r > 4):
				return "elephant across the river"
	if gens != [1, 1]:
		return "not exactly two generals"
	return ""


func play_random(head: int, seed_value: int, sample: Array) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st: Dictionary = R.new_game(head)
	var ply := 0
	while String(st.over) == "":
		var moves: Array[int] = R.legal_moves(st)
		if moves.is_empty():
			break
		var m: int = moves[rng.randi() % moves.size()]
		st = R.play(st, m)
		ply += 1
		var bad: String = check_invariants(st)
		expect(bad == "", "random game %d ply %d: %s" % [seed_value, ply, bad])
		if bad != "":
			break
		if sample.size() < 400 and ply % 12 == 0:
			sample.append(st)
	return st


func test_random_games() -> Array:
	var samples: Array = []
	var total_plies := 0
	for i in 60:
		var st: Dictionary = play_random(i % 4, 9000 + i, samples)
		total_plies += st.log.size()
		expect(String(st.over) != "", "random game %d ended" % i)
		expect(st.log.size() <= R.MOVE_LIMIT, "random game %d within 400 moves" % i)
		var rep: Dictionary = R.replay(st.head, st.log)
		expect(not rep.is_empty(), "random game %d replays legally" % i)
		if not rep.is_empty():
			expect(rep.board == st.board and rep.turn == st.turn and rep.over == st.over, "random game %d replay matches" % i)
			expect(rep.quiet == st.quiet and rep.keys == st.keys, "random game %d keys and quiet match replay" % i)
	print("random games plies=%d samples=%d" % [total_plies, samples.size()])
	return samples


func test_differential(samples: Array) -> void:
	var n := 0
	for st in samples:
		if n >= 40:
			break
		n += 1
		var board: PackedInt32Array = st.board
		var face: bool = R._facing(board)
		for by in 2:
			var landing := {}
			for m in R.pseudo_moves(board, by):
				landing[R.to_of(m)] = true
			for p in 90:
				var v: int = board[p]
				if v == 0 or (v >> 4) == by:
					continue
				if (v & 15) == R.GENERAL and face:
					continue
				var got: bool = R.attacked(board, p, by)
				expect(got == landing.has(p), "differential: point %d by side %d" % [p, by])


func test_why_not_matches_legal(samples: Array) -> void:
	var n := 0
	for st in samples:
		if n >= 8:
			break
		n += 1
		var legal := {}
		for m in R.legal_moves(st):
			legal[m] = true
		var board: PackedInt32Array = st.board
		for from in 90:
			if board[from] == 0 or (board[from] >> 4) != st.turn:
				continue
			for to in 90:
				var m: int = R.move(from, to)
				var why: String = wn(st, from, to)
				expect((why == "") == legal.has(m), "why_not %d->%d is '%s' but legal=%s" % [from, to, why, legal.has(m)])


func test_all_reasons_seen() -> void:
	for r in REASONS:
		expect(reasons_seen.has(r), "why_not reached '%s'" % r)
