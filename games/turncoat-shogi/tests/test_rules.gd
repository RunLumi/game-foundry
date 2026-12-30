extends SceneTree
## Turncoat Shogi rules: published perft counts, every refusal, forced and optional turning,
## repetition and perpetual check, mates, head starts, seeded random games and replay.
## Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")

var checks := 0
var failures := 0


func _initialize() -> void:
	var started: int = Time.get_ticks_msec()
	test_perft()
	test_refusals()
	test_turning()
	test_captured_turned()
	test_repetition()
	test_head_start()
	test_mates()
	test_checkers()
	test_play_and_replay()
	test_random_games(9, 100)
	test_random_games(5, 100)
	test_move_limit()
	print("run_ms=%d" % (Time.get_ticks_msec() - started))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func sf(n: int, text: String) -> Dictionary:
	return R.from_sfen(n, text)


func copy_hands(hands: Array) -> Array:
	return [hands[0].duplicate(), hands[1].duplicate()]


func perft(board: PackedInt32Array, hands: Array, n: int, side: int, depth: int) -> int:
	if depth == 0:
		return 1
	var moves: PackedInt32Array = R.legal_packed(board, hands, n, side)
	if depth == 1:
		return moves.size()
	var total := 0
	for m in moves:
		var cap: int = R.apply_fast(board, hands, m, side)
		total += perft(board, hands, n, 1 - side, depth - 1)
		R.undo_fast(board, hands, m, side, cap)
	return total


func perft_of(st: Dictionary, depth: int) -> int:
	return perft(st.board.duplicate(), copy_hands(st.hands), st.n, st.turn, depth)


func test_perft() -> void:
	var st9: Dictionary = R.new_game(9, 0)
	for pair in [[1, 30], [2, 900]]:
		var got := perft_of(st9, pair[0])
		expect(got == pair[1], "9x9 start perft %d = %d, want %d" % [pair[0], got, pair[1]])
	var began: int = Time.get_ticks_msec()
	var got3 := perft_of(st9, 3)
	var ms: int = maxi(Time.get_ticks_msec() - began, 1)
	expect(got3 == 25470, "9x9 start perft 3 = %d, want 25470" % got3)
	print("perft9 d3 leaves=%d ms=%d leaves_per_s=%d" % [got3, ms, got3 * 1000 / ms])
	var st5: Dictionary = R.new_game(5, 0)
	for pair in [[1, 14], [2, 181], [3, 2512], [4, 35401]]:
		var got5 := perft_of(st5, pair[0])
		expect(got5 == pair[1], "5x5 start perft %d = %d, want %d" % [pair[0], got5, pair[1]])
	var tricky := sf(9, "l6nl/5+P1gk/2np1S3/p1p4Pp/3P2Sp1/1PPb2P1P/P5GS1/R8/LN4bKL w RGgsn5p 1")
	for pair in [[1, 207], [2, 28684]]:
		var got6 := perft_of(tricky, pair[0])
		expect(got6 == pair[1], "tricky perft %d = %d, want %d" % [pair[0], got6, pair[1]])


func test_refusals() -> void:
	var mate := sf(5, "k3R/5/1G3/5/4K w - 1")
	expect(R.why_not(mate, 0, 1) == "over", "why_not over")
	var pinned := sf(5, "r3k/5/5/R4/K4 b - 1")
	expect(R.why_not(pinned, 15, 9) == "reach", "why_not reach")
	expect(R.why_not(pinned, 20, 15) == "own", "why_not own: own piece on target")
	expect(R.why_not(pinned, 0, 1) == "own", "why_not own: enemy piece")
	expect(R.why_not(pinned, 15, 16) == "open", "why_not open: pinned rook")
	expect(R.why_not(pinned, 15, 10) == "", "why_not legal rook move")
	var kings := sf(5, "4k/5/5/5/K4 b N 1")
	expect(R.why_not(kings, 81 + 3, 20) == "reach", "why_not reach: drop on occupied")
	expect(R.why_not(sf(5, "4k/5/5/5/K4 b - 1"), 82, 7) == "own", "why_not own: empty pocket")
	expect(R.why_not(sf(5, "4k/5/2P2/5/K4 b P 1"), 82, 7) == "file", "why_not file: second pawn")
	expect(R.why_not(sf(5, "4k/5/2+P2/5/K4 b P 1"), 82, 7) == "", "turned pawn is not on the file")
	expect(R.why_not(sf(5, "4k/5/5/5/K4 b P 1"), 82, 2) == "stuck", "why_not stuck: pawn on last row")
	expect(R.why_not(sf(5, "4k/5/5/5/K4 b N 1"), 84, 5) == "stuck", "why_not stuck: knight on last two rows")
	expect(R.why_not(sf(5, "4k/5/5/5/K4 b N 1"), 84, 10) == "", "knight drop on a live row")
	var drop_mate := sf(5, "k4/2G1R/1G3/5/4K b P 1")
	expect(R.why_not(drop_mate, 82, 5) == "pawn_mate", "why_not pawn_mate")
	expect(not R.legal_moves(drop_mate).has(R.drop(1, 5)), "pawn drop mate missing from legal moves")
	expect(is_same(R.play(drop_mate, R.drop(1, 5)), drop_mate), "play refuses pawn drop mate")


func test_turning() -> void:
	var pawn_zone := sf(5, "4k/2P2/5/5/K4 b - 1")
	expect(R.turn_choice(pawn_zone, 7, 2) == "must", "pawn onto last row must turn")
	expect(R.legal_moves(pawn_zone).has(R.move(7, 2, true)), "forced turn move is legal")
	expect(not R.legal_moves(pawn_zone).has(R.move(7, 2, false)), "unturned pawn cannot stand on last row")
	var turned := R.play(pawn_zone, R.move(7, 2, true))
	expect(turned.board[2] == 9, "forced pawn is turned over")
	expect(R.turn_choice(sf(5, "4k/5/2P2/5/K4 b - 1"), 12, 7) == "no", "pawn outside the zone cannot turn")
	var silver_in := sf(9, "4k4/9/4S4/9/9/9/9/9/4K4 b - 1")
	expect(R.turn_choice(silver_in, 22, 13) == "may", "silver leaving the zone may turn")
	var silver_out := sf(9, "4k4/9/9/9/4S4/9/9/9/4K4 b - 1")
	expect(R.turn_choice(silver_out, 40, 31) == "no", "silver outside the zone cannot turn")
	var knight := sf(9, "4k4/9/9/4N4/9/9/9/9/4K4 b - 1")
	expect(R.turn_choice(knight, 31, 12) == "must", "knight onto the last two rows must turn")


func test_captured_turned() -> void:
	var st := sf(5, "2+b1k/5/2+R2/5/K4 b - 1")
	var after := R.play(st, R.move(12, 2))
	expect(after.log.size() == 1, "turned rook captures turned bishop")
	expect(after.hands[0][R.BISHOP] == 1, "captured turned bishop is unturned in the pocket")
	expect(after.board[2] == 15, "capturing rook keeps its turned form")


func test_repetition() -> void:
	var kings := sf(5, "4k/5/5/5/K4 b - 1")
	var cycle := [R.move(20, 15), R.move(4, 3), R.move(15, 20), R.move(3, 4)]
	var st := kings
	for i in 12:
		st = R.play(st, cycle[i % 4])
		if i == 10:
			expect(st.over == "", "fourfold not yet at ply 11")
	expect(st.over == "repeat" and st.winner == -1, "fourfold repetition is a draw")
	var perp := sf(5, "k4/4R/5/5/K4 b - 1")
	var seq := [R.move(9, 4), R.move(0, 5), R.move(4, 9), R.move(5, 0)]
	for i in 12:
		perp = R.play(perp, seq[i % 4])
		expect(perp.log.size() == i + 1, "perpetual sequence ply %d is legal" % i)
	expect(perp.over == "perpetual" and perp.winner == 1, "perpetual check loses for the checking side")


func test_head_start() -> void:
	var bishop := 6 | 16
	var rook := 7 | 16
	expect(R.new_game(9, 0).turn == 0, "no head start: side 0 moves first")
	var one: Dictionary = R.new_game(9, 1)
	expect(one.turn == 1 and count_of(one.board, bishop) == 0 and count_of(one.board, rook) == 1, "head 1 removes side 1 bishop")
	var two: Dictionary = R.new_game(9, 2)
	expect(two.turn == 1 and count_of(two.board, rook) == 0 and count_of(two.board, bishop) == 1, "head 2 removes side 1 rook")
	var three: Dictionary = R.new_game(9, 3)
	expect(count_of(three.board, bishop) == 0 and count_of(three.board, rook) == 0, "head 3 removes both")
	var small: Dictionary = R.new_game(5, 3)
	expect(small.turn == 1 and count_of(small.board, bishop) == 0 and count_of(small.board, rook) == 0, "5x5 head 3")
	expect(R.new_game(9, 4).is_empty(), "invalid head is refused")


func count_of(board: PackedInt32Array, v: int) -> int:
	var total := 0
	for x in board:
		if x == v:
			total += 1
	return total


func count_kind(reasons: Array, kind: String) -> int:
	var total := 0
	for r in reasons:
		if r.kind == kind:
			total += 1
	return total


func test_mates() -> void:
	var rook_mate := sf(5, "k3R/5/1G3/5/4K w - 1")
	expect(rook_mate.over == "mate" and rook_mate.winner == 0, "checkmate loses for the side in check")
	var reasons: Array = R.mate_reasons(rook_mate)
	expect(count_kind(reasons, "covered") == 3 and count_kind(reasons, "off") == 5, "rook mate: three covered neighbours, five off the board")
	var stuck := sf(5, "k4/2G2/1S3/5/4K w - 1")
	expect(stuck.over == "stuck" and stuck.winner == 0, "no legal move and not in check is stuck")
	expect(not R.in_check(stuck.board, 5, 1), "stuck king is not in check")
	var knight_mate := sf(5, "kg3/rb3/1N3/5/2K2 w - 1")
	expect(knight_mate.over == "mate" and knight_mate.winner == 0, "unblockable knight check is mate")
	expect(count_kind(R.mate_reasons(knight_mate), "own") == 3, "knight mate: three neighbours are own pieces")
	var push := sf(5, "k4/2G1R/PG3/5/4K b - 1")
	expect(R.why_not(push, 10, 5) == "", "pawn push that mates is legal")
	var pushed: Dictionary = R.play(push, R.move(10, 5))
	expect(pushed.over == "mate", "pawn push mate ends the game")
	expect(count_kind(R.mate_reasons(pushed), "covered") == 3, "pawn push mate: every neighbour covered")


func test_checkers() -> void:
	var double := sf(5, "k3R/5/2B2/5/4K w - 1")
	var found: Array = R.checkers(double)
	expect(found.size() == 2 and found.has(4) and found.has(12), "double check has two checkers")


func test_play_and_replay() -> void:
	var st: Dictionary = R.new_game(9, 0)
	var before: PackedInt32Array = st.board.duplicate()
	var legal: Array = R.legal_moves(st)
	var after: Dictionary = R.play(st, legal[0])
	expect(st.board == before and st.log.is_empty() and after.log.size() == 1, "play never mutates its input")
	expect(is_same(R.play(st, R.move(0, 1)), st), "illegal move returns the same object")
	var game := random_game(9, 0, 7, 60)
	var text := JSON.stringify(game.log)
	var back: Variant = JSON.parse_string(text)
	var replayed: Dictionary = R.replay(9, 0, back)
	expect(not replayed.is_empty() and replayed.board == game.board and replayed.turn == game.turn, "replay round trip with JSON floats")
	expect(not R.replay(9, 0, []).is_empty(), "empty log is the start position")
	for bad in [{}, "x", null, [1, "a"], [99999], [1.5], [-1]]:
		expect(R.replay(9, 0, bad).is_empty(), "replay refuses garbage %s" % str(bad))
	expect(R.replay(7, 0, []).is_empty(), "replay refuses an unknown size")


func piece_total(st: Dictionary) -> int:
	var total := 0
	for v in st.board:
		if v != 0:
			total += 1
	for side in 2:
		for t in range(1, 8):
			total += st.hands[side][t]
	return total


## Each side has exactly one king on the board.
func kings_ok(board: PackedInt32Array) -> bool:
	return count_of(board, 8) == 1 and count_of(board, 8 | 16) == 1


func random_step(st: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var pm: PackedInt32Array = R.pseudo_moves(st.board, st.hands, st.n, st.turn)
	if pm.is_empty():
		return st
	var start := rng.randi() % pm.size()
	for k in pm.size():
		var nxt: Dictionary = R.play(st, pm[(start + k) % pm.size()])
		if not is_same(nxt, st):
			return nxt
	return st


func random_game(n: int, head: int, seed_value: int, max_plies: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st: Dictionary = R.new_game(n, head)
	while st.over == "" and st.log.size() < max_plies:
		var nxt := random_step(st, rng)
		if is_same(nxt, st):
			break
		st = nxt
	return st


func test_move_limit() -> void:
	var reached := 0
	for g in 40:
		var st := random_game(9, 0, 9000 + g, 600)
		if st.over == "long":
			reached += 1
			expect(st.log.size() == 500 and st.winner == -1, "500 moves is a draw")
	expect(reached > 0, "some seeded 9x9 game reaches the 500-move draw")
	print("move limit reached in %d of 40 seeded 9x9 games" % reached)


func test_random_games(n: int, games: int) -> void:
	var ended := 0
	var kinds := {}
	for g in games:
		var st: Dictionary = R.new_game(n, g % 4)
		var total := piece_total(st)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1000 * n + g
		while st.over == "" and st.log.size() < 600:
			var nxt := random_step(st, rng)
			if is_same(nxt, st):
				break
			st = nxt
			expect(kings_ok(st.board), "%dx%d game %d ply %d: one king each side" % [n, n, g, st.log.size()])
			expect(piece_total(st) == total, "%dx%d game %d ply %d: piece count constant" % [n, n, g, st.log.size()])
		expect(st.over != "" or st.log.size() >= MOVE_LIMIT, "%dx%d game %d ends or reaches the limit" % [n, n, g])
		if st.over != "":
			ended += 1
		kinds[st.over] = kinds.get(st.over, 0) + 1
	print("random %dx%d games=%d over=%d kinds=%s" % [n, n, games, ended, str(kinds)])


const MOVE_LIMIT := 500
