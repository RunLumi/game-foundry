extends SceneTree
## Milestone seals: reached() at, below and across marks, never twice for the same count,
## earned(), a calm line for every mark, and a Seal node that ends at scale 1 with its
## accessibility name.
const M = preload("res://scripts/milestones.gd")
const Seal = preload("res://scripts/seal.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(50.0)
	watchdog.timeout.connect(func() -> void:
		push_error("milestones watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_reached()
	_earned()
	_lines()
	_seal()
	print("test_milestones: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _reached() -> void:
	expect(M.reached(0, 1) == 1, "the first win reaches mark 1")
	expect(M.reached(0, 10) == 10, "a jump across marks reports the largest one passed")
	expect(M.reached(1, 9) == 0, "below the next mark reports nothing")
	expect(M.reached(9, 10) == 10, "landing exactly on a mark reports it")
	expect(M.reached(10, 10) == 0, "no win, no mark")
	expect(M.reached(10, 11) == 0, "a win past a mark does not repeat it")
	expect(M.reached(99, 100) == 100, "mark 100 is reached on the 100th win")
	expect(M.reached(249, 250) == 250, "mark 250 is reached on the 250th win")
	expect(M.reached(499, 500) == 500, "mark 500 is reached on the 500th win")
	expect(M.reached(0, 500) == 500, "one jump across every mark reports the top one")
	var hits: Array = []
	for c in range(1, 501):
		var r: int = M.reached(c - 1, c)
		if r != 0:
			hits.append(r)
	expect(hits == M.MARKS, "walking one win at a time hits each mark exactly once: %s" % str(hits))
	for m in M.MARKS:
		expect(M.reached(m, m) == 0, "mark %d is not reached again at the same count" % m)


func _earned() -> void:
	expect(M.earned(0) == [], "no cleared boards, no seals")
	expect(M.earned(1) == [1], "one cleared board earns the first seal")
	expect(M.earned(9) == [1], "nine cleared boards earn only the first seal")
	expect(M.earned(25) == [1, 10, 25], "25 cleared boards earn the first three seals, lowest first")
	expect(M.earned(500) == M.MARKS, "500 cleared boards earn every seal")


func _lines() -> void:
	for m in M.MARKS:
		expect(M.line(m) != "", "mark %d has a non-empty line" % m)
	expect(M.line(7) == "", "a count that is not a mark has no line")
	expect(M.line(1) == "Your first board cleared.", "first mark line")


func _seal() -> void:
	var seal: Control = Seal.new()
	seal.setup(100, 72.0, ThemeDB.fallback_font, false, "x")
	root.add_child(seal)
	expect(seal.scale == Vector2.ONE, "a seal without animation sits at scale 1")
	expect(seal.accessibility_name == "x", "the seal carries its accessibility name")
	expect(seal.is_in_group("seal"), "the seal joins the seal group")
	expect(seal.custom_minimum_size == Vector2(72.0, 72.0), "the seal is sized to its diameter")
	root.remove_child(seal)
	seal.free()
