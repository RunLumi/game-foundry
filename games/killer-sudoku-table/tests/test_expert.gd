extends SceneTree
## The Expert book: which boards, that the reasons finish them, and that every step shown to a
## player is true. Part `-- <k> <n>` checks every n-th board from k; without it, a tenth.
const R = preload("res://scripts/rules.gd")
const X = preload("res://scripts/expert.gd")
const Book = preload("res://scripts/expert_book.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var part := int(a[0]) if a.size() > 1 else 0
	var of := int(a[1]) if a.size() > 1 else 10
	expect(Book.size() == Book.COUNT, "300 boards")
	for n in range(1 + part, Book.COUNT + 1, of):
		var p := Book.puzzle(n)
		expect(R.valid_puzzle(p) and R.singletons(p) == 0 and R.max_cage(p) <= 5, "board %d is a killer sudoku with no number given" % n)
		expect(X.finishes(p), "the reasons finish board %d" % n)
	for n in [301 + part, 777 + part, 2999 + part, 4800 - part]:
		expect(X.finishes(Book.puzzle(n)), "a later board, %d, is finished too" % n)
	var steps := 0
	var longest := 0
	var slowest := 0
	for n in [1 + part, 150 + part, 300 - part]:
		var p := Book.puzzle(n)
		var vals: Array = []
		vals.resize(81)
		vals.fill(0)
		var ruled := vals.duplicate()
		for _k in 81:
			var t := Time.get_ticks_msec()
			var line := X.plan(p, vals, ruled)
			slowest = maxi(slowest, Time.get_ticks_msec() - t)
			expect(not line.is_empty(), "board %d never leaves the player without a reason" % n)
			if line.is_empty():
				break
			longest = maxi(longest, line.size())
			for s in line:
				steps += 1
				if s.has("drop"):
					expect(not s["drop"].is_empty() and s["text"] != "", "a step crosses something out and says why")
					for c in s["drop"]:
						expect(int(s["drop"][c]) & R.bit(int(p["solution"][c])) == 0 and int(vals[c]) == 0, "board %d: a crossed number is never the answer" % n)
						ruled[c] |= int(s["drop"][c])
				else:
					if s["kind"] == "outie" and s["text"].contains("stick out by one"):
						var unit: Array = R.units()[s["units"][0]]
						var out := {}
						for i in 81:
							if not i in unit and unit.any(func(u: int) -> bool: return p["cage"][u] == p["cage"][i]):
								out[i] = true
						expect(out.size() == 1, "'one cell' is said only of one cell")
					expect(int(s["digit"]) == int(p["solution"][s["cell"]]), "board %d: a filled number is the answer" % n)
					vals[s["cell"]] = s["digit"]
		expect(R.is_solved(p, vals), "board %d is solved by hints alone" % n)
	print("test_expert: %d checks, %d failures; %d steps, longest line %d, slowest hint %d ms" % [checks, failures, steps, longest, slowest])
	quit(1 if failures else 0)
