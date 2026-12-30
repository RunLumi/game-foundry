extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## The large boards (pure, no scene): Classic 16 x 16 with 40 mines and Expert 16 x 30 with 99.
##   - for many seeds and first digs, corners and edges included, the board is guess-free, has every
##     mine, none next to the first dig, and is the same when it is made again;
##   - solver.gd, which the hints use and which knows nothing of how the board was made, clears it
##     from the first dig alone;
##   - on a few boards the game's own hints play it to the end and never open a mine;
##   - a saved large board is valid, and a board with the wrong size or mines is not.
const R = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")
const Forge = preload("res://scripts/forge.gd")
const SEEDS := {3: 220, 4: 160}
const SECOND_LOOK := {3: 30, 4: 14}
const PLAYED := {3: 3, 4: 1}
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	for level in [3, 4]:
		_audit(level)
		_saved(level)
	_same_rules()
	print("large_boards checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _first(level: int, seed_no: int) -> int:
	var w: int = R.LEVELS[level]["w"]
	var h: int = R.LEVELS[level]["h"]
	var special := [0, w - 1, (h - 1) * w, w * h - 1, w / 2, (h / 2) * w, (h / 2) * w + w / 2]
	return special[seed_no] if seed_no < special.size() else (seed_no * 7919) % (w * h)


func _audit(level: int) -> void:
	var spec: Dictionary = R.LEVELS[level]
	var w: int = spec["w"]
	var h: int = spec["h"]
	expect(R.is_large(level) and not R.is_large(level - 3), "%s is large" % spec["name"])
	var forge := Forge.new(w, h, int(spec["mines"]))
	var slowest := 0
	var moves := 0
	for seed_no in int(SEEDS[level]):
		var first := _first(level, seed_no)
		var tag := "%s seed %d first %d" % [spec["name"], seed_no, first]
		var t0 := Time.get_ticks_msec()
		var g: Dictionary = forge.make(seed_no, first)
		slowest = maxi(slowest, Time.get_ticks_msec() - t0)
		moves += forge.repairs
		var mines: Array = g["mines"]
		expect(bool(g["guess_free"]), "%s: guess-free" % tag)
		var seen := {}
		for m in mines:
			seen[m] = true
		expect(seen.size() == int(spec["mines"]) and mines.size() == seen.size(), "%s: %d different mines" % [tag, spec["mines"]])
		var clear := not seen.has(first)
		for j in Solver.nbrs(w, h, first):
			clear = clear and not seen.has(j)
		expect(clear, "%s: the first dig opens an area" % tag)
		if seed_no < int(SECOND_LOOK[level]):
			expect(Solver.solvable(w, h, mines, first), "%s: the hints' solver clears it" % tag)
			expect(R.generate(level, seed_no, first) == g, "%s: the same board again" % tag)
		if seed_no < int(PLAYED[level]):
			_play(level, seed_no, first, tag)
	print("%s: %d boards, slowest %d ms, %.1f moves of mines a board" % [spec["name"], SEEDS[level], slowest, moves / float(SEEDS[level])])


func _play(level: int, seed_no: int, first: int, tag: String) -> void:
	var st: Dictionary = R.reveal(R.new_game(level, seed_no), first)
	var guard := 0
	while st["phase"] == "play" and guard < 500:
		guard += 1
		var hint: Dictionary = R.hint(st)
		if hint.is_empty():
			break
		st = R.reveal(st, int(hint["cell"]))
	expect(st["phase"] == "won", "%s: hints alone clear the board (%s after %d)" % [tag, st["phase"], guard])


func _saved(level: int) -> void:
	var st: Dictionary = R.reveal(R.new_game(level, 5), 40)
	var back: Variant = JSON.parse_string(JSON.stringify(st))
	expect(R.valid(back) and R.normalised(back) == st, "%s: a saved board comes back the same" % R.LEVELS[level]["name"])
	var fewer: Dictionary = (back as Dictionary).duplicate(true)
	(fewer["mines"] as Array).pop_back()
	expect(not R.valid(fewer), "a board that lost a mine is refused")
	var other: Dictionary = (back as Dictionary).duplicate(true)
	other["level"] = 7 - level
	expect(not R.valid(other), "a board of another size is refused")


## forge.gd and solver.gd are two programs for the same three rules: on random boards, guess or
## no guess, they must agree.
func _same_rules() -> void:
	var forge := Forge.new(9, 9, 12)
	var both := {true: 0, false: 0}
	var differ := 0
	for k in 400:
		var rng := RandomNumberGenerator.new()
		rng.seed = k + 1
		forge._deal(rng, 40)
		var a := forge.solve_all(40)
		both[a] += 1
		if a != Solver.solvable(9, 9, forge.mines_list(), 40):
			differ += 1
	expect(differ == 0, "both solvers agree on 400 random boards (%d differ)" % differ)
	expect(both[true] > 50 and both[false] > 50, "the sample has boards of both kinds (%s)" % both)
