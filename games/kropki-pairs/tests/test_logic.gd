extends "res://tests/base.gd"
## Every board of the books and of the days: valid, solved by the reasons of logic.gd alone, and with
## one answer by a plain search that knows none of them. test_logic_b/_c/_d.gd take the other parts.
var part := 0
const PARTS := 4


func run() -> void:
	var stuck: Array = []
	for index in range(part, Boards.COUNT + Boards.DAY_COUNT, PARTS):
		var level := Boards.make(index)
		expect(Rules.valid_level(level), "board %d is valid and not solved at the start" % index)
		expect(Rules.complete(level, Boards.solution(index)), "board %d: the stored answer is right" % index)
		expect(Rules.count_solutions(level) == 1, "board %d has one answer" % index)
		var result := Logic.solve(level)
		if not result["solved"]:
			stuck.append(index)
		else:
			expect(result["grid"] == Boards.solution(index), "board %d: the reasons lead to the answer" % index)
	expect(stuck.is_empty(), "no board needs a guess: %s" % str(stuck))
