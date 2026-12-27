extends SceneTree
## The six computer levels are a ladder: each beats the one below it clearly, but not always,
## in games that start from three random discs. Expert has its own file, test_expert.gd.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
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
	expect(AI.LEVEL_ORDER.size() == AI.LEVELS and AI.LEVEL_NAMES.size() == AI.LEVELS, "every level has a name and a place")
	expect(AI.LEVEL_NAMES.slice(0, 3) == ["Easy", "Medium", "Hard"], "levels stored by version 1.0 keep their numbers")
	for i in range(1, AI.LEVELS - 1):
		var up: int = AI.LEVEL_ORDER[i]
		var down: int = AI.LEVEL_ORDER[i - 1]
		var pairs := 60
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
	_done("levels")
