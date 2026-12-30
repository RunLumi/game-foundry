extends SceneTree
## Tests for scripts/problems.gd: the 60 crossings (DESIGN.md "Crossings: 60 small endings").
## Each crossing is checked with rules.gd's own legal moves and with a plain, unmemoised solver
## written here: exactly one first move works, no mate sooner, chapter conditions, legal starts
## and placements, hint() played against answer() solves every crossing, wrong checks are
## answered by a reply that escapes, why_failed names the reply, replay round-trips and rejects
## garbage, and no two crossings are alike, mirrored ones included. Prints checks and failures;
## quits with status 1 on any failure.
## Run: HOME=$TMPDIR/hp godot --headless --path <game> --script res://tests/test_problems.gd < /dev/null

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/problems.gd")
const TIME_LIMIT_S := 0.25
const ROOK := 5
const CANNON := 6
const HORSE := 4
const GENERAL := 1
const PER := 10
const EXPECT_N := [1, 1, 1, 1, 2, 3]

var checks := 0
var failures := 0
var slowest := 0.0
var slowest_what := ""
var two_checks := [0, 0, 0, 0, 0, 0]


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func timed(what: String, t0: int) -> void:
	var s := float(Time.get_ticks_usec() - t0) / 1000000.0
	if s > slowest:
		slowest = s
		slowest_what = what
	expect(s < TIME_LIMIT_S, "%s took %.3f s" % [what, s])


## Every legal move of ours that gives check, from rules.gd only.
func legal_checks(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for m in R.legal_moves(st):
		var nxt: Dictionary = R.play(st, int(m))
		if not is_same(nxt, st) and R.in_check(nxt.board, int(nxt.turn)):
			out.append(int(m))
	return out


## Test-local solver, no memo: side to move (ours) forces mate with checks within k moves.
func forced_mate(st: Dictionary, k: int) -> bool:
	if k <= 0:
		return false
	for m in legal_checks(st):
		if forced_after(R.play(st, m), k):
			return true
	return false


func forced_after(st: Dictionary, k: int) -> bool:
	var replies: Array = R.legal_moves(st)
	if replies.is_empty():
		return true
	if k < 2:
		return false
	for r in replies:
		if not forced_mate(R.play(st, int(r)), k - 1):
			return false
	return true


## Our checking first moves that force mate within k.
func winners_within(st: Dictionary, k: int) -> Array[int]:
	var out: Array[int] = []
	for m in legal_checks(st):
		if forced_after(R.play(st, m), k):
			out.append(m)
	return out


func board_of(i: int) -> Array:
	var b: Array = []
	b.resize(90)
	b.fill(0)
	var at: Array = P.LIST[i]["at"]
	for k in range(0, at.size(), 2):
		b[int(at[k])] = int(at[k + 1])
	return b


func pieces_of(i: int) -> Dictionary:
	var out := {}
	var at: Array = P.LIST[i]["at"]
	for k in range(0, at.size(), 2):
		out[int(at[k])] = int(at[k + 1])
	return out


func mirror_point(p: int) -> int:
	return (p / 9) * 9 + (8 - p % 9)


func canon(i: int) -> String:
	var a := pieces_of(i)
	var straight: Array = []
	var flipped: Array = []
	for p in a:
		straight.append([p, a[p]])
		flipped.append([mirror_point(p), a[p]])
	straight.sort()
	flipped.sort()
	return str(straight)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var t0 := Time.get_ticks_usec()
	expect(P.count() == 60, "there are 60 crossings")
	var per := [0, 0, 0, 0, 0, 0]
	var keys := {}
	for i in P.count():
		var ch := P.chapter_of(i)
		per[ch] += 1
		expect(P.moves_of(i) == EXPECT_N[ch], "crossing %d allows %d moves" % [i, EXPECT_N[ch]])
		var key := canon(i)
		expect(not keys.has(key), "crossing %d is not a duplicate or mirror of %d" % [i, keys.get(key, -1)])
		keys[key] = i
	for ch in 6:
		expect(per[ch] == PER, "chapter %d has %d crossings" % [ch, PER])
	expect(keys.size() == 60, "60 distinct crossings, mirrors included")
	print("setup checks: ", checks, " failures: ", failures)

	for i in P.count():
		_check_crossing(i)

	_check_replay()
	for c in [4, 5]:
		expect(two_checks[c] >= 5, "chapter %d: at least five crossings have two other checks (%d)" % [c, two_checks[c]])
	print("slowest: %.3f s at %s" % [slowest, slowest_what])
	print("total %.1f s" % (float(Time.get_ticks_usec() - t0) / 1000000.0))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_crossing(i: int) -> void:
	var ch := P.chapter_of(i)
	var st := P.start(i)
	var b: Array = board_of(i)
	var pieces := pieces_of(i)
	var n_pieces := pieces.size()
	expect(n_pieces <= 9 and (ch != 0 or n_pieces <= 7), "crossing %d has at most 9 pieces (7 in chapter 0)" % i)
	expect(pieces.values().has(GENERAL) and pieces.values().has(GENERAL | 16), "crossing %d has both generals" % i)
	expect(not R.in_check(b, 1), "crossing %d: their general is not in check at the start" % i)
	expect(R.legal_moves(st).size() > 0, "crossing %d has legal moves" % i)
	_check_placement(i, pieces)

	var t0 := Time.get_ticks_usec()
	var checks_list := legal_checks(st)
	var working: Array[int] = []
	for m in checks_list:
		t0 = Time.get_ticks_usec()
		var ok := P.works(i, st, m)
		timed("works(%d)" % i, t0)
		if ok:
			working.append(m)
	expect(checks_list.size() > 0, "crossing %d has checking first moves" % i)
	expect(working.size() == 1, "crossing %d: exactly one first move works (found %d)" % [i, working.size()])
	var others := checks_list.size() - working.size()
	if not (ch == 0 and i < 3):
		expect(others >= 1, "crossing %d: another legal check does not work (criterion 7)" % i)
	if (ch == 4 or ch == 5) and others >= 2:
		two_checks[ch] += 1
	if working.size() != 1:
		return
	var m: int = working[0]
	expect(winners_within(st, EXPECT_N[ch]) == [m], "crossing %d: the plain solver agrees on the first move" % i)

	var from := m >> 7
	var kind := int(b[from]) & 15
	match ch:
		0: expect(kind == ROOK, "crossing %d (chapter 0) is mated by a rook" % i)
		1: expect(kind == CANNON, "crossing %d (chapter 1) is mated by a cannon" % i)
		2: expect(kind == HORSE, "crossing %d (chapter 2) is mated by a horse" % i)
		3:
			expect(kind != GENERAL, "crossing %d (chapter 3) is not mated by a general" % i)
			var alone := PackedInt32Array()
			for p in range(90):
				alone.append(0 if int(b[p]) == GENERAL else int(b[p]))
			R.apply_fast(alone, m)
			expect(R.legal_packed(alone, 1).size() > 0,
				"crossing %d (chapter 3): without our general it is no mate" % i)
	if ch == 4 or ch == 5:
		var k: int = EXPECT_N[ch]
		expect(not forced_mate(st, k - 1), "crossing %d: no mate sooner than %d" % [i, k])
		for m2 in checks_list:
			var after: Dictionary = R.play(st, m2)
			expect(R.legal_moves(after).size() > 0 or k == 1, "crossing %d: no mate in one" % i)
	else:
		expect(winners_within(st, 1) == [m], "crossing %d: the mate is in one move" % i)

	_check_solve(i, st, ch)
	_check_wrong_checks(i, st, checks_list, working)


func _check_placement(i: int, pieces: Dictionary) -> void:
	for p in pieces:
		var v: int = pieces[p]
		var t := v & 15
		var s := v >> 4
		var c: int = p % 9
		var r: int = p / 9
		var ok := true
		match t:
			1: ok = c >= 3 and c <= 5 and (r >= 7 if s == 0 else r <= 2)
			2: ok = c >= 3 and c <= 5 and (r >= 7 if s == 0 else r <= 2) and (c + r) % 2 == s
			3: ok = (r >= 5 if s == 0 else r <= 4) and c % 2 == 0 and r % 2 == (1 if s == 0 else 0)
			7:
				if s == 0:
					ok = r <= 6 and not ((r == 5 or r == 6) and c % 2 == 1)
				else:
					ok = r >= 3 and not ((r == 3 or r == 4) and c % 2 == 1)
		expect(ok, "crossing %d: piece %d at %d,%d is where it can be" % [i, v, c, r])


func _check_solve(i: int, st: Dictionary, ch: int) -> void:
	var s := st
	var rounds := 0
	while P.status(i, s) != "solved" and rounds < 2 * PER:
		var t0 := Time.get_ticks_usec()
		var m := P.hint(i, s)
		timed("hint(%d)" % i, t0)
		expect(m >= 0, "crossing %d: hint finds a move" % i)
		if m < 0:
			return
		s = R.play(s, m)
		if int(s.turn) == 1 and not R.legal_moves(s).is_empty():
			t0 = Time.get_ticks_usec()
			var r := P.answer(i, s)
			timed("answer(%d)" % i, t0)
			expect(r >= 0, "crossing %d: their reply exists" % i)
			s = R.play(s, r)
		rounds += 1
	expect(P.status(i, s) == "solved", "crossing %d is solved by hint against answer" % i)
	expect(s.log.size() <= 2 * P.moves_of(i) - 1, "crossing %d solved within its moves" % i)


func _check_wrong_checks(i: int, st: Dictionary, checks_list: Array[int], working: Array[int]) -> void:
	for m in checks_list:
		if working.has(m):
			continue
		var after: Dictionary = R.play(st, m)
		var t0 := Time.get_ticks_usec()
		var r := P.answer(i, after)
		timed("answer(wrong %d)" % i, t0)
		expect(r >= 0, "crossing %d: a wrong check gets a reply" % i)
		if r < 0:
			continue
		var why: String = P.why_failed(i, after, r)
		expect(why in ["step", "take", "block"], "crossing %d: why_failed gives a known reason (%s)" % [i, why])
		var refuted: Dictionary = R.play(after, r)
		expect(not is_same(refuted, after), "crossing %d: the refuting reply is legal" % i)
		expect(P.status(i, refuted) == "failed", "crossing %d: a wrong check is refuted by the reply" % i)


func _check_replay() -> void:
	var ok_rounds := 0
	for i in P.count():
		var st := P.start(i)
		var s := st
		var log: Array = []
		var guard := 0
		while P.status(i, s) != "solved" and guard < 8:
			var m := P.hint(i, s)
			if m < 0:
				break
			s = R.play(s, m)
			log.append(m)
			if int(s.turn) == 1 and not R.legal_moves(s).is_empty():
				var r := P.answer(i, s)
				s = R.play(s, r)
				log.append(r)
			guard += 1
		var back: Dictionary = P.replay(i, log)
		expect(not back.is_empty() and back.board == s.board, "crossing %d: replay round-trips" % i)
		var json_log: Array = []
		for x in log:
			json_log.append(float(x))
		var again: Dictionary = P.replay(i, json_log)
		expect(not again.is_empty() and again.board == s.board, "crossing %d: replay takes JSON floats" % i)
		if not back.is_empty() and back.board == s.board:
			ok_rounds += 1
	expect(ok_rounds == P.count(), "every crossing replays")
	var first := P.start(0)
	expect(P.replay(0, "garbage").is_empty(), "replay rejects a string")
	expect(P.replay(0, [-1]).is_empty(), "replay rejects a negative move")
	expect(P.replay(0, [1.5]).is_empty(), "replay rejects a fractional move")
	expect(P.replay(0, [99999]).is_empty(), "replay rejects an off-board move")
	expect(P.replay(0, [0, 0, 0, 0, 0]).is_empty(), "replay rejects a log longer than the moves allowed")
	var quiet := legal_quiet(first)
	expect(P.replay(0, [quiet]).is_empty(), "replay rejects a move that is not a check")
	expect(P.replay(0, null).is_empty(), "replay rejects null")


func legal_quiet(st: Dictionary) -> int:
	for m in R.legal_moves(st):
		var nxt: Dictionary = R.play(st, int(m))
		if not is_same(nxt, st) and not R.in_check(nxt.board, int(nxt.turn)):
			return int(m)
	return 0
