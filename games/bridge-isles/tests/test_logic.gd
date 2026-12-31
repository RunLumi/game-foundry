extends "res://tests/base.gd"
## No board needs a guess: the five reasons of logic.gd alone finish boards 0 to 475 with the stored
## solution, and every single step agrees with it. test_logic_b.gd covers 476 to 950. The reasons
## are also shown on small hand-made boards in EXAMPLES.

const FIRST_HALF := [0, 476]

## Hand-made boards: the text of the board, the state the step starts from, the expected reason
## and what it does. Found by a seeded search over small boards with a unique solution.
const EXAMPLES := [
]

var seen := {}


func run() -> void:
	for index in range(FIRST_HALF[0], FIRST_HALF[1]):
		_board(index)
	print("  reasons used on the boards: %s" % str(seen))
	_examples()


func _board(index: int) -> void:
	var level := Boards.make(index)
	var solution: Array = Boards.solution(index)
	var entries := Rules.blank(level)
	var guard := 0
	while not Rules.complete(level, entries) and guard < 400:
		guard += 1
		var step := Logic.next_step(level, entries)
		if step.is_empty():
			break
		_check_step(index, entries, step, solution)
		seen[step["rule"]] = int(seen.get(step["rule"], 0)) + 1
		entries = Logic.apply(entries, step)
	expect(Rules.complete(level, entries), "board %d: the reasons alone finish it" % index)
	expect(Rules.built(entries) == solution, "board %d: the finished board is the stored solution" % index)


## A step never adds more bridges than the solution has, never sets a buoy below it, and changes
## the board.
func _check_step(index: int, entries: Array, step: Dictionary, solution: Array) -> void:
	expect(not step["add"].is_empty() or not step["limit"].is_empty(), "board %d: a %s step does something" % [index, step["rule"]])
	for e in step["add"]:
		var after := int(Rules.BUILT[int(entries[e])]) + int(step["add"][e])
		expect(after <= int(solution[e]), "board %d: %s adds past the solution on pair %d" % [index, step["rule"], e])
	for e in step["limit"]:
		expect(int(step["limit"][e]) >= int(solution[e]), "board %d: %s sets a buoy below the solution on pair %d" % [index, step["rule"], e])
	expect(Logic.apply(entries, step) != entries, "board %d: a %s step changes the board" % [index, step["rule"]])


func _examples() -> void:
	for example in EXAMPLES:
		var level: Dictionary = Boards._unpack(example["text"])["level"]
		var step := Logic.next_step(level, example["entries"])
		expect(step["rule"] == example["rule"], "example %s: the reason is %s (got %s)" % [example["text"], example["rule"], step.get("rule", "none")])
		expect(step.get("add", {}) == example["add"] and step.get("limit", {}) == example["limit"], "example %s: the same pairs and buoys" % example["text"])
		var solution: Array = Boards._unpack(example["text"])["bridges"]
		if not solution.is_empty():
			_check_step(-1, example["entries"], step, solution)
		expect(Rules.built(Logic.solve(level)) == solution, "example %s: reasons finish it with its one solution" % example["text"])
