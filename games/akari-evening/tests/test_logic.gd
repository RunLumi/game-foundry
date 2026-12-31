extends SceneTree
## Named deductions (logic.gd): every board is solved from empty by the named rules, boards
## 101 to 150 never need "follow" (trying a value and seeing it fail), each has exactly one
## solution, and one next step stays fast on 7x7. Prints which rule is the hardest on each board.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Logic = preload("res://scripts/logic.gd")
const LATE_FROM := 100
const MAX_STEP_MS := 100.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var hardest_early := {}
	var hardest_late := {}
	var used_early := {}
	var used_late := {}
	var worst_ms: float = 0.0
	var worst_board: int = 0
	for index in range(Factory.COUNT):
		var level: Dictionary = Factory.make(index)
		var late: bool = index >= LATE_FROM
		var result: Dictionary = Logic.trace(level)
		var rules: Array = result["rules"]
		expect(bool(result["solved"]), "board %d is solved by the named rules" % (index + 1))
		if late:
			expect(not rules.has("follow"), "board %d (101 or later) never needs follow" % (index + 1))
			expect(Rules.count_solutions(level, 2) == 1, "board %d has exactly one solution" % (index + 1))
		var hardest := "full"
		for rule in rules:
			if int(Logic.RULE_RANK[rule]) > int(Logic.RULE_RANK[hardest]):
				hardest = str(rule)
			(used_late if late else used_early)[rule] = int((used_late if late else used_early).get(rule, 0)) + 1
		var bucket: Dictionary = hardest_late if late else hardest_early
		bucket[hardest] = int(bucket.get(hardest, 0)) + 1
		# Timing: one next step from the blank board and from the reference answer's known state.
		var started := Time.get_ticks_usec()
		var blank_known := Logic.known_from(level, Rules.blank(level))
		Logic.next_step(level, blank_known)
		var elapsed := float(Time.get_ticks_usec() - started) / 1000.0
		if elapsed > worst_ms:
			worst_ms = elapsed
			worst_board = index + 1
		var solved_known := Logic.known_from(level, Rules.blank(level))
		var answer: Array = Factory.reference_solution(index)
		expect(Logic.next_step(level, Logic.known_from(level, answer)).is_empty(),
			"board %d: a finished board has no step left" % (index + 1))
		expect(solved_known.size() <= Rules.size_of(level) * Rules.size_of(level),
			"board %d: known state stays on the board" % (index + 1))
	expect(worst_ms < MAX_STEP_MS, "one next step takes under %d ms (worst %.1f ms on board %d)" % [int(MAX_STEP_MS), worst_ms, worst_board])

	print("Hardest rule per board, boards 1-100: %s" % str(hardest_early))
	print("Hardest rule per board, boards 101-150: %s" % str(hardest_late))
	print("Rule uses, boards 1-100: %s" % str(used_early))
	print("Rule uses, boards 101-150: %s" % str(used_late))
	print("Slowest single next step: %.1f ms on board %d" % [worst_ms, worst_board])
	print("logic checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
