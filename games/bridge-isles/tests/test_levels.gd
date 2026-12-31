extends "res://tests/base.gd"
## Every board of the game: the stored solution is accepted, it is the one the clues of the board
## describe, and the clues are in range.


func run() -> void:
	for index in Boards.COUNT + Boards.DAY_COUNT:
		var level := Boards.make(index)
		var sol: Array = Boards.solution(index)
		var entries := sol.duplicate()
		expect(Rules.valid_entries(level, entries) and Rules.complete(level, entries), "board %d: the stored solution is complete" % index)
		for clue in level["clues"]:
			expect(int(clue) >= 1 and int(clue) <= 8, "board %d: every clue is 1 to 8" % index)
		expect(level["nodes"].size() >= 5, "board %d: at least five islands" % index)
