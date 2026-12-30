extends SceneTree
## Tests for scripts/problems.gd: the small knots (DESIGN.md "Small knots: 60").
## Every knot is proven again with the in-game solver and with rules.gd's own legal moves:
## exactly one first move works, no mate sooner, chapter conditions, every wrong check is
## answered by a reply that escapes, replay rejects garbage, no duplicates or mirrors, legal
## starts. Prints checks and failures; quits with status 1 on any failure.
## Run: HOME=$TMPDIR/pz_home godot --headless --path <game> --script res://tests/test_problems.gd < /dev/null

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/problems.gd")
const TIME_LIMIT_S := 0.25
const N := 5

var checks := 0
var failures := 0
var slowest := 0.0
var slowest_what := ""
var t_begin := 0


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


## Every legal move of ours that gives check, read from rules.gd only.
func legal_checks(st: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for m in R.legal_moves(st):
		var nxt := R.play(st, m)
		if not is_same(nxt, st) and not R.checkers(nxt).is_empty():
			out.append(m)
	return out


func canon(i: int) -> String:
	var p: Dictionary = P.LIST[i]
	var b: Array = p["board"]
	var mir: Array = []
	for r in N:
		for c in N:
			mir.append(b[r * N + (N - 1 - c)])
	var h := str(p["hand"]) + str(p["their"])
	return str(b) + h + "|" + str(mir) + h


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	t_begin = Time.get_ticks_msec()
	expect(P.count() == 60, "there are 60 knots (have %d)" % P.count())
	var seen := {}
	var drop_firsts := 0
	var unturned_firsts := 0
	var per := {}
	for i in P.count():
		var ch := P.chapter_of(i)
		per[ch] = int(per.get(ch, 0)) + 1
		var n := P.moves_of(i)
		var st := P.start(i)
		expect(st.over == "", "knot %d starts with a game in progress" % i)
		expect(not R.in_check(st.board, N, 1), "knot %d: their king is not in check at the start" % i)
		expect(R.king_square(st.board, 0) == -1, "knot %d: we have no king" % i)
		expect(R.king_square(st.board, 1) >= 0, "knot %d: their king is on the board" % i)
		var key := canon(i)
		expect(not seen.has(key), "knot %d is not a duplicate or mirror" % i)
		seen[key] = i

		# Exactly one first move works, and the solver's hint is it.
		var t0 := Time.get_ticks_usec()
		var works_list: Array[int] = []
		for m in legal_checks(st):
			if P.works(i, st, m):
				works_list.append(m)
		timed("knot %d works() on all first checks" % i, t0)
		expect(works_list.size() == 1, "knot %d: exactly one first move works (have %d)" % [i, works_list.size()])
		if works_list.size() != 1:
			continue
		var first := works_list[0]
		t0 = Time.get_ticks_usec()
		var hint := P.hint(i, st)
		timed("knot %d hint()" % i, t0)
		expect(hint == first, "knot %d: hint is the working move" % i)
		expect(int(P.LIST[i]["first"]) == first, "knot %d: stored first move matches the solver" % i)

		# Not mate sooner than the knot's n-th move.
		expect(P.shortest(i) == n, "knot %d: mate comes at move %d and not sooner (shortest %d)" % [i, n, P.shortest(i)])

		# Chapter conditions on the first move.
		if ch == 1:
			expect(R.type_of_drop(first) > 0, "knot %d (from the pocket): the working move is a drop" % i)
			drop_firsts += 1
		if ch == 2:
			expect(R.type_of_drop(first) == 0, "knot %d (turned over): the working move is a board move" % i)
			var twin := first ^ (1 << 14)
			# Plain is right only for a silver, and turning it over usually loses the check: a legal move is enough.
			expect(twin in (legal_checks(st) if first & (1 << 14) else R.legal_moves(st)), "knot %d: the twin can be played" % i)
			expect(not P.works(i, st, twin), "knot %d: the twin fails" % i)
			var st_t := R.play(st, twin)
			expect(R.legal_moves(st_t).size() > 0, "knot %d: the twin is not mate" % i)
			if not R.turns(first):
				unturned_firsts += 1
		if ch == 4:
			var st1 := R.play(st, first)
			var captured := false
			for r in R.legal_moves(st1):
				if R.to_of(r) == R.to_of(first):
					captured = true
			expect(captured, "knot %d (give one up): a capture of the moved piece is an answer" % i)

		# Every wrong first check is answered by a reply that refutes it.
		var wrong_t := Time.get_ticks_usec()
		for m in legal_checks(st):
			if m == first:
				continue
			var st1 := R.play(st, m)
			t0 = Time.get_ticks_usec()
			var reply := P.answer(i, st1)
			timed("knot %d answer()" % i, t0)
			expect(reply >= 0 and reply in R.legal_moves(st1), "knot %d: a wrong check gets a legal reply" % i)
			var st2 := R.play(st1, reply)
			expect(not is_same(st2, st1), "knot %d: the reply plays" % i)
			expect(P.why_failed(i, st1, reply) != "", "knot %d: the reply has a reason" % i)
			t0 = Time.get_ticks_usec()
			var status := P.status(i, st2)
			timed("knot %d status()" % i, t0)
			expect(status == "failed", "knot %d: a wrong check fails after the reply (%s)" % [i, status])
		timed("knot %d wrong checks" % i, wrong_t)

		# Solve the knot with the solver's own hints and answers; it must end solved in n moves.
		var cur := st
		var ours := 0
		var log: Array = []
		while true:
			var s := P.status(i, cur)
			if s != "play":
				break
			var m := P.hint(i, cur)
			if m < 0:
				break
			cur = R.play(cur, m)
			log.append(m)
			ours += 1
			var reply := P.answer(i, cur)
			if reply < 0:
				break
			cur = R.play(cur, reply)
			log.append(reply)
		expect(P.status(i, cur) == "solved", "knot %d solved by hints and answers" % i)
		expect(ours == n, "knot %d solved in %d of our moves (have %d)" % [i, n, ours])

		# Replay: the saved log gives the same state; garbage gives {}.
		var back := P.replay(i, log)
		expect(not back.is_empty(), "knot %d: its own log replays" % i)
		if not back.is_empty():
			expect(back.log == cur.log, "knot %d: replay gives the same log" % i)
		expect(P.replay(i, "x").is_empty(), "knot %d: replay rejects a string" % i)
		expect(P.replay(i, [-1]).is_empty(), "knot %d: replay rejects a negative move" % i)
		expect(P.replay(i, [999999999]).is_empty(), "knot %d: replay rejects a huge move" % i)
		expect(P.replay(i, [null, {}]).is_empty(), "knot %d: replay rejects junk values" % i)
		expect(P.replay(i, [first, first, first, first, first, first, first, first, first, first]).is_empty(),
			"knot %d: replay rejects too many moves" % i)
		var not_check := -1
		for m in R.legal_moves(st):
			var nxt := R.play(st, m)
			if R.checkers(nxt).is_empty():
				not_check = m
				break
		if not_check >= 0:
			expect(P.replay(i, [not_check]).is_empty(), "knot %d: replay rejects a move that is not a check" % i)

	expect(drop_firsts == 10, "chapter 1 knots all start with a drop (have %d)" % drop_firsts)
	expect(unturned_firsts >= 3, "chapter 2: at least 3 knots where not turning over is right (have %d)" % unturned_firsts)
	for ch in 6:
		expect(int(per.get(ch, 0)) == 10, "chapter %d has 10 knots (have %d)" % [ch, int(per.get(ch, 0))])
	print("checks=%d failures=%d slowest=%.3f s (%s) time=%d ms" % [
		checks, failures, slowest, slowest_what, Time.get_ticks_msec() - t_begin])
	quit(1 if failures > 0 else 0)
