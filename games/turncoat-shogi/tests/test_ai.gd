extends SceneTree
## The computer (scripts/ai.gd): legal moves over seeded games on both boards, repeatable answers,
## no change to the state, mate in one and two, hanging pieces, hint facts, cancel, Freya's time.
## Matches are in test_ai_b.gd. Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const E = preload("res://scripts/ai_eval.gd")
const LEVELS := ["gentle", "steady", "sharp"]

var checks := 0
var failures := 0


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	test_legal_games()
	test_repeatable()
	test_unchanged()
	test_mate_in_one()
	test_mate_in_two()
	test_hanging_rook()
	test_own_rook()
	test_hints()
	test_cancel()
	test_freya_time()
	test_mabel_habits()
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


## A position reached by playing `plies` moves of the gentle level from the start.
func midgame(n: int, plies: int, seed_value: int) -> Dictionary:
	var st := R.new_game(n, 0)
	var r := rng(seed_value)
	var search := AI.Search.new()
	for i in plies:
		var m := AI.choose(st, "gentle", r, search)
		if m < 0:
			break
		st = R.play(st, m)
	return st


func is_mate(st: Dictionary, m: int) -> bool:
	var nxt: Dictionary = R.play(st, m)
	return nxt.over == "mate" and nxt.winner == st.turn


## A move that ends the game with the foe to move and lost: checkmate, or no legal move at all.
func is_win(st: Dictionary, m: int) -> bool:
	var nxt: Dictionary = R.play(st, m)
	return (nxt.over == "mate" or nxt.over == "stuck") and nxt.winner == st.turn


func mates_in_one(st: Dictionary) -> Array:
	var out := []
	for m in R.legal_moves(st):
		if is_win(st, m):
			out.append(m)
	return out


## Every mate-in-two first move: after it, each legal reply leaves a mate in one.
func mates_in_two(st: Dictionary) -> Array:
	var out := []
	for m1 in R.legal_moves(st):
		var s1: Dictionary = R.play(st, m1)
		var replies := R.legal_moves(s1)
		if replies.is_empty():
			continue
		var forced := true
		for r in replies:
			var s2: Dictionary = R.play(s1, r)
			if s2.over != "" or mates_in_one(s2).is_empty():
				forced = false
				break
		if forced:
			out.append(m1)
	return out


## A random few-piece position with our turn to move; {} when it is not a usable position.
func random_position(r: RandomNumberGenerator, n: int) -> Dictionary:
	var nn := n * n
	var board := PackedInt32Array()
	board.resize(nn)
	board.fill(0)
	board[r.randi_range(0, nn - 1)] = R.KING
	var k1 := r.randi_range(0, nn - 1)
	if board[k1] != 0:
		return {}
	board[k1] = R.KING | (1 << 4)
	var kinds := [R.GOLD, R.SILVER, R.ROOK, R.BISHOP, R.PAWN, R.LANCE, R.KNIGHT]
	for i in r.randi_range(1, 3):
		var p := r.randi_range(0, nn - 1)
		if board[p] == 0:
			board[p] = kinds[r.randi_range(0, kinds.size() - 1)] | (r.randi_range(0, 1) << 4)
	var hand0 := [0, 0, 0, 0, 0, 0, 0, 0]
	var hand1 := [0, 0, 0, 0, 0, 0, 0, 0]
	hand0[kinds[r.randi_range(0, 2)]] = r.randi_range(0, 1)
	hand1[kinds[r.randi_range(0, 2)]] = r.randi_range(0, 1)
	if R.in_check(board, n, 1):
		return {}
	var st := R.from_position(n, Array(board), hand0, hand1, 0)
	return st if st.over == "" else {}


func test_legal_games() -> void:
	var levels := ["gentle", "steady", "sharp"]
	for n in [5, 9]:
		var games := 6 if n == 5 else 2
		for g in games:
			var st := R.new_game(n, g % 4)
			var r := rng(100 * n + g)
			var search := AI.Search.new()
			var plies := 0
			var limit := 160 if n == 5 else 70
			while st.over == "" and plies < limit:
				var level: String = levels[(plies + g) % 3]
				var m := AI.choose(st, level, r, search, 1500 if n == 9 else 400)
				var legal := R.legal_moves(st)
				expect(legal.has(m), "legal move n=%d game=%d ply=%d level=%s" % [n, g, plies, level])
				if not legal.has(m):
					break
				st = R.play(st, m)
				plies += 1
			if st.over != "":
				expect(AI.choose(st, "sharp", r, AI.Search.new(), 100) == -1, "no move when the game is over")
	print("legal games: done")


func test_repeatable() -> void:
	var st := midgame(9, 14, 3)
	var from_log: Dictionary = R.replay(9, 0, st.log)
	expect(from_log.board == st.board and from_log.turn == st.turn, "replay reproduces the position")
	for level in LEVELS:
		var a := AI.choose(st, level, rng(7), AI.Search.new(), 2000)
		var b := AI.choose(st, level, rng(7), AI.Search.new(), 2000)
		var c := AI.choose(from_log, level, rng(7), AI.Search.new(), 2000)
		expect(a >= 0 and a == b and a == c, "same seed and log give the same answer: " + level)
	var s5 := midgame(5, 6, 9)
	var first := AI.choose(s5, "sharp", rng(1), AI.Search.new(), 3000)
	expect(first == AI.choose(s5, "sharp", rng(1), AI.Search.new(), 3000), "Freya repeats on 5x5")


func test_unchanged() -> void:
	var st := midgame(9, 20, 4)
	var board0: PackedInt32Array = st.board.duplicate()
	var hand0: Array = [st.hands[0].duplicate(), st.hands[1].duplicate()]
	var log0: Array = st.log.duplicate()
	var turn0: int = st.turn
	var search := AI.Search.new()
	for level in LEVELS:
		AI.choose(st, level, rng(2), search, 800)
	AI.hint(st, search, 800)
	expect(st.board == board0 and st.hands[0] == hand0[0] and st.hands[1] == hand0[1] and st.log == log0 and st.turn == turn0, "the state is not changed")


func test_mate_in_one() -> void:
	var r := rng(21)
	var found: Array = []
	var tries := 0
	while found.size() < 16 and tries < 6000:
		tries += 1
		var n := 5 if tries % 3 != 0 else 9
		var st := random_position(r, n)
		if st.is_empty() or mates_in_one(st).is_empty():
			continue
		found.append(st)
	expect(found.size() >= 12, "found %d mate-in-one positions, need 12" % found.size())
	for st in found:
		var mates := mates_in_one(st)
		var arlo := AI.choose(st, "steady", rng(5), AI.Search.new())
		var freya := AI.choose(st, "sharp", rng(5), AI.Search.new())
		expect(mates.has(arlo), "Arlo takes mate in one or a stalemate win (n=%d)" % st.n)
		expect(mates.has(freya), "Freya takes mate in one or a stalemate win (n=%d)" % st.n)
	print("mate in one: %d positions" % found.size())


func test_mate_in_two() -> void:
	var r := rng(33)
	var checked := 0
	var tries := 0
	var started := Time.get_ticks_msec()
	while checked < 6 and tries < 3000 and Time.get_ticks_msec() - started < 15000:
		tries += 1
		var st := random_position(r, 5)
		if st.is_empty() or not mates_in_one(st).is_empty():
			continue
		var forced := mates_in_two(st)
		if forced.is_empty():
			continue
		checked += 1
		var m := AI.choose(st, "sharp", rng(9), AI.Search.new())
		expect(forced.has(m), "Freya plays a mate in two when one exists (position %d)" % checked)
	print("mate in two: %d positions in %d tries" % [checked, tries])
	expect(checked >= 3, "found at least 3 mate-in-two positions")


func test_hanging_rook() -> void:
	var st := R.from_sfen(5, "k4/5/2r1R/5/4K b - 1")
	for level in ["steady", "sharp"]:
		var m := AI.choose(st, level, rng(1), AI.Search.new(), 3000)
		expect(R.to_of(m) == 12 and R.from_of(m) == 14, "%s takes the hanging rook" % level)
	expect(E.kind_of(st, R.move(14, 12)) == "take", "the capture is a take")


func test_own_rook() -> void:
	var st := R.from_sfen(5, "b3k/5/2R2/5/4K b - 1")
	for level in ["steady", "sharp"]:
		var m := AI.choose(st, level, rng(1), AI.Search.new(), 3000)
		var after: Dictionary = R.play(st, m)
		var safe := true
		for p in 25:
			if after.board[p] == R.ROOK and R.attacked(after.board, 5, p, 1) and not R.attacked(after.board, 5, p, 0):
				safe = false
		expect(after.board != st.board and safe, "%s does not leave its rook hanging" % level)


func test_hints() -> void:
	var search := AI.Search.new()
	var r := rng(44)
	var samples: Array = []
	for i in 8:
		var st := random_position(r, 5)
		if not st.is_empty():
			samples.append(st)
	for i in 4:
		samples.append(midgame(9, 10 + 6 * i, 50 + i))
	samples.append(R.from_sfen(5, "k4/5/2r1R/5/4K b - 1"))
	for st in samples:
		var h := AI.hint(st, search, 2000)
		var m: int = h.m
		var kind: String = h.kind
		var n: int = st.n
		expect(m >= 0 and R.legal_moves(st).has(m), "hint is legal")
		match kind:
			"mate":
				expect(is_mate(st, m), "hint says mate: it is")
			"take":
				expect(R.from_of(m) < R.DROP_BASE and st.board[R.to_of(m)] != 0, "hint says take: a piece is taken")
			"check":
				expect(R.in_check(R.play(st, m).board, n, 1 - st.turn), "hint says check: it is")
			"turn":
				expect(R.turns(m), "hint says turn: the move turns over")
			"safe", "look":
				pass
			_:
				expect(false, "unknown hint kind " + kind)
	expect(AI.hint(R.from_sfen(5, "k4/5/2r1R/5/4K b - 1"), search, 2000).kind == "take", "hint on the hanging rook is take")


func test_cancel() -> void:
	var st := midgame(9, 16, 5)
	var search := AI.Search.new()
	search.cancel = true
	var t0 := Time.get_ticks_msec()
	var m := AI.choose(st, "sharp", rng(1), search)
	var ms := Time.get_ticks_msec() - t0
	expect(ms < 1000 and R.legal_moves(st).has(m), "cancelled search returns quickly (%d ms)" % ms)
	print("cancel: %d ms" % ms)


func test_freya_time() -> void:
	var total := 0
	var worst := 0
	for i in 3:
		var st := midgame(9, 26 + 8 * i, 60 + i)
		var search := AI.Search.new()
		var t0 := Time.get_ticks_msec()
		var m := AI.choose(st, "sharp", rng(3), search)
		var ms := Time.get_ticks_msec() - t0
		var per_second := float(search.nodes) * 1000.0 / maxf(float(ms), 1.0)
		print("freya middle game %d: %d ms, %d nodes, %.0f nodes/s, move %d" % [i + 1, ms, search.nodes, per_second, m])
		expect(m >= 0 and ms < 4000, "Freya answers a middle game in under 4 s (%d ms)" % ms)
		total += ms
		worst = maxi(worst, ms)
	print("freya total %d ms, worst %d ms" % [total, worst])


## Mabel as a beginner: a mate in one about 3 times in 10, no shuffling back, and development in the
## opening. Shuffling is measured over Mabel's own moves in mirror games; development counts the
## distinct pieces she moves in her first 12 quiet moves (no piece of hers attacked) of a 9x9 game.
func test_mabel_habits() -> void:
	var r := rng(77)
	var mate_positions: Array = []
	var tries := 0
	while mate_positions.size() < 20 and tries < 8000:
		tries += 1
		var st := random_position(r, 5 if tries % 2 == 0 else 9)
		if not st.is_empty() and not mates_in_one(st).is_empty():
			mate_positions.append(st)
	var wins := 0
	var trials := 0
	for pi in mate_positions.size():
		var st: Dictionary = mate_positions[pi]
		var mates := mates_in_one(st)
		for seed_value in 5:
			trials += 1
			var m := AI.choose(st, "gentle", rng(pi * 100 + seed_value + 1), AI.Search.new())
			if mates.has(m):
				wins += 1
	var rate := float(wins) / maxf(float(trials), 1.0)
	print("Mabel takes a mate in one in %.2f of %d trials (%d positions)" % [rate, trials, mate_positions.size()])
	expect(mate_positions.size() >= 20 and rate >= 0.3 and rate <= 0.65, "Mabel sees a mate in one about half the time (got %.2f)" % rate)

	var back := 0
	var own := 0
	for g in 12:
		var n := 5 if g < 8 else 9
		var st := R.new_game(n, 0)
		var gr := rng(500 + g)
		var search := AI.Search.new()
		var prev := [[], []]  # each side's previous move as [from, to]
		var plies := 0
		while st.over == "" and plies < (120 if n == 9 else 160):
			var m := AI.choose(st, "gentle", gr, search)
			if m < 0:
				break
			var fr := R.from_of(m)
			var to := R.to_of(m)
			var mine: Array = prev[st.turn]
			own += 1
			if fr < R.DROP_BASE and not mine.is_empty() and fr == mine[1] and to == mine[0]:
				back += 1
			prev[st.turn] = [fr, to]
			st = R.play(st, m)
			plies += 1
	var share := float(back) / maxf(float(own), 1.0)
	print("Mabel moves straight back in %d of %d of her moves (%.3f)" % [back, own, share])
	expect(share <= 0.05, "Mabel moves back to where it just came from at most 1 time in 20 (got %.3f)" % share)

	var worst := 99
	for g in 3:
		var st := R.new_game(9, 0)
		var gr := rng(900 + g)
		var search := AI.Search.new()
		var ids := {}
		for p in 81:
			if st.board[p] != 0:
				ids[p] = p
		var moved := {}
		var counted := 0
		var plies := 0
		while st.over == "" and plies < 40 and counted < 12:
			var m := AI.choose(st, "gentle", gr, search)
			if m < 0:
				break
			var fr := R.from_of(m)
			var to := R.to_of(m)
			if st.turn == 0 and not _any_attacked(st, 0):
				if fr < R.DROP_BASE:
					moved[ids.get(fr, -1)] = true
				counted += 1
			if fr >= R.DROP_BASE:
				ids[to] = 1000 + plies
			else:
				ids[to] = ids.get(fr, -1)
				ids.erase(fr)
			st = R.play(st, m)
			plies += 1
		moved.erase(-1)
		worst = mini(worst, moved.size())
		print("Mabel develops %d different pieces in her first %d quiet moves (game %d)" % [moved.size(), counted, g + 1])
	expect(worst >= 4, "Mabel develops at least 4 different pieces in her first 12 quiet moves (worst %d)" % worst)


## True when one of the side's pieces (not the king) is attacked by the other side.
func _any_attacked(st: Dictionary, side: int) -> bool:
	for p in st.n * st.n:
		var v: int = st.board[p]
		if v != 0 and (v >> 4) == side and (v & 15) != R.KING and R.attacked(st.board, st.n, p, 1 - side):
			return true
	return false

