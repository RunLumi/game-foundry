extends SceneTree
## Rules of the Codeword levels: each has one solution, the hint walk solves it, and the square,
## code and daily helpers keep their promises.

const R = preload("res://scripts/rules.gd")
const Games = preload("res://scripts/games.gd")

var checks := 0
var failures := 0


func check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + description)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: rules watchdog")
		quit(1))
	_run()


func _run() -> void:
	for p in R.LEVELS:
		check(R.solve_count(p) == 1, "unique bank-constrained solution")
		check(R.complete(p, p["answer"]), "answer valid")
		check(not R.complete(p, R.blank(p)), "blank not solved")
		check(R.assign(p, R.blank(p), p["givens"][0], "Z") == R.blank(p), "given immutable")

	for p in R.LEVELS:
		check(R.hint(p, p["answer"]) == {}, "hint is empty when solved")
		var walk: Array = R.blank(p)
		var steps := 0
		var walk_ok := true
		while not R.complete(p, walk) and steps < 26:
			var h: Dictionary = R.hint(p, walk)
			if h.is_empty():
				walk_ok = false
				break
			check(not (h["code"] in p["givens"]), "hint never returns a given")
			check(h["letter"] == p["answer"][h["code"]], "hint letter matches answer")
			walk = R.assign(p, walk, h["code"], h["letter"])
			steps += 1
		check(walk_ok and R.complete(p, walk), "hint walk solves within 26 steps")

		var base: Array = R.blank(p)
		var target := -1
		for n in R.used_codes(p):
			if not (n in p["givens"]):
				target = n
				break
		var bad := ""
		for i in range(R.LETTERS.length()):
			var c: String = R.LETTERS.substr(i, 1)
			if not (c in p["answer"]):
				bad = c
				break
		var bad_board: Array = R.assign(p, base, target, bad)
		var bad_before: Array = bad_board.duplicate()
		var p_before: Dictionary = p.duplicate(true)
		var hw: Dictionary = R.hint(p, bad_board)
		check(hw.get("code", -1) == target and hw.get("kind", "") == "fix", "wrong code gets a fix hint")
		check(bad_board == bad_before, "hint does not mutate board")

		# next_square returns a square of the grid; the code on it must be open and not given.
		var q: int = R.next_square(p, base, -1)
		var nb: int = p["codes"][q] if q >= 0 else 0
		var bl: Array = R.blank(p)
		check(nb > 0 and (nb in R.used_codes(p)) and not (nb in p["givens"]) and bl[nb] == "", "next_square finds an empty non-given code")
		check(R.next_square(p, p["answer"], -1) == -1, "next_square returns -1 when full")
		var nq: int = R.next_square(p, bad_board, p["codes"].find(target))
		var nw: int = p["codes"][nq] if nq >= 0 else 0
		check(nw != target and not (nw in p["givens"]) and nw > 0 and bad_board[nw] == "", "next_square skips the filled code")
		check(bad_board == bad_before, "next_square does not mutate board")

		var free: Array = []
		for n in R.used_codes(p):
			if not (n in p["givens"]):
				free.append(n)
		check(not free.is_empty(), "level has free codes")
		var start: int = R.step_code(p, 0, 1)
		check(start == free[0], "step_code from 0 forward is smallest free code")
		check(R.step_code(p, 0, -1) == free[free.size() - 1], "step_code from 0 backward is largest free code")
		var cur: int = start
		for i in range(free.size()):
			cur = R.step_code(p, cur, 1)
			check(not (cur in p["givens"]), "step_code never returns a given")
			if i < free.size() - 1:
				check(cur != start, "step_code does not cycle early")
		check(cur == start, "step_code cycles back after one lap")
		check(R.step_code(p, free[0], -1) == free[free.size() - 1], "step_code backward wraps")
		check(p == p_before, "level dictionary not mutated")

	# The daily order: every day lands in range, neighbouring days differ, and a full cycle visits every puzzle.
	for id in Games.IDS:
		var n: int = Games.count(id)
		var seen := {}
		for d in range(-5, 41):
			var idx: int = Games.daily(id, d)
			check(idx >= 0 and idx < n, "daily index in range")
			check(Games.daily(id, d) != Games.daily(id, d + 1), "consecutive days give different puzzles")
		for d in n:
			seen[Games.daily(id, d)] = true
		check(seen.size() == n, "one cycle of days visits every %s puzzle" % id)

	print("rules checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
