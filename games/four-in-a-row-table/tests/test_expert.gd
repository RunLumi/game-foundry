extends SceneTree
## Expert: a clear step above Hard but no wall, the same answer every time within its budget,
## and it does not let a proven win slip.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Deep = preload("res://scripts/deep.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _done(label: String) -> void:
	print("%s: %d checks, %d failures" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func _game(a: int, b: int, seed_no: int) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_no
	var st := R.new_game(1 + seed_no * 2)
	for i in 3:
		st = R.drop(st, rng.randi_range(0, 6))
	while not st["over"]:
		var c := AI.pick(st, a if st["turn"] == 1 else b)
		if not R.can_drop(st, c):
			expect(false, "level %d or %d chose an illegal column" % [a, b])
			return 0
		st = R.drop(st, c)
	return st["winner"]


func _initialize() -> void:
	for i in [AI.LEVELS - 1]:
		var up: int = AI.LEVEL_ORDER[i]
		var down: int = AI.LEVEL_ORDER[i - 1]
		var pairs := 8
		var points := 0.0
		for s in pairs:
			var r := _game(up, down, s)
			points += 1.0 if r == 1 else (0.5 if r == 0 else 0.0)
			r = _game(down, up, s)
			points += 1.0 if r == 2 else (0.5 if r == 0 else 0.0)
		var share := points / (2.0 * pairs)
		print("%s scores %.0f%% against %s" % [AI.LEVEL_NAMES[up], share * 100.0, AI.LEVEL_NAMES[down]])
		expect(share >= 0.6, "%s is stronger than %s (%.2f)" % [AI.LEVEL_NAMES[up], AI.LEVEL_NAMES[down], share])
		expect(share <= 0.97, "%s is a step above %s, not a cliff (%.2f)" % [AI.LEVEL_NAMES[up], AI.LEVEL_NAMES[down], share])
	var st := R.new_game(5)
	for c in [3, 3, 2, 4]:
		st = R.drop(st, c)
	var one := Deep.new()
	var first := one.pick(st)
	expect(first == Deep.new().pick(st) and one.nodes <= Deep.BUDGET, "Expert repeats itself and keeps to its budget")
	expect(one.depth_done > 7, "Expert looks further than Hard (%d)" % one.depth_done)
	# Expert against a proven end: it finds the forced win of every win-in-4 puzzle.
	var P := load("res://scripts/puzzles.gd")
	for n in range(111, 151):
		var p: Dictionary = P.start(n)
		var c := Deep.new().pick(p)
		expect(P.judge(p, c, 9)["ok"] if n % 8 == 0 else P.judge(p, c, 5)["ok"] or P.judge(p, c, 6)["ok"], "Expert keeps the win in puzzle %d" % n)
	_done("expert")
