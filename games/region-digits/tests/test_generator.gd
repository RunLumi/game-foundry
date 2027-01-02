extends SceneTree
# Generator: valid regions, a full valid solution, givens that agree with it, exactly one solution, and repeatable output.

const Generator := preload("res://scripts/suguru/generator.gd")
const Grid := preload("res://scripts/suguru/grid.gd")
const Solver := preload("res://scripts/suguru/solver.gd")

var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _regions_valid(puzzle: Dictionary) -> bool:
	var w: int = puzzle["w"]
	var h: int = puzzle["h"]
	var regions: Array = puzzle["regions"]
	var sizes := {}
	for r in regions:
		sizes[r] = int(sizes.get(r, 0)) + 1
	for r in sizes.keys():
		if int(sizes[r]) < 1 or int(sizes[r]) > 5:
			return false
	# Each region must be one connected piece (orthogonal steps inside the region).
	for r in sizes.keys():
		var cells: Array = []
		for i in range(regions.size()):
			if regions[i] == r:
				cells.append(i)
		var seen := {cells[0]: true}
		var queue: Array = [cells[0]]
		while not queue.is_empty():
			var cell: int = queue.pop_back()
			var x := cell % w
			var y := int(cell / w)
			for step in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
				var nx: int = x + int(step[0])
				var ny: int = y + int(step[1])
				if nx < 0 or ny < 0 or nx >= w or ny >= h:
					continue
				var next := ny * w + nx
				if regions[next] == r and not seen.has(next):
					seen[next] = true
					queue.append(next)
		if seen.size() != cells.size():
			return false
	return true


func _givens_match_solution(puzzle: Dictionary) -> bool:
	var givens: Array = puzzle["givens"]
	var solution: Array = puzzle["solution"]
	for i in range(givens.size()):
		if int(givens[i]) != 0 and int(givens[i]) != int(solution[i]):
			return false
	return true


func _clue_count(puzzle: Dictionary) -> int:
	var n := 0
	for g in puzzle["givens"]:
		if int(g) != 0:
			n += 1
	return n


func _check_puzzle(puzzle: Dictionary, target: int, label: String) -> void:
	_check(not puzzle.is_empty(), label + ": a puzzle is generated")
	if puzzle.is_empty():
		return
	var cells := int(puzzle["w"]) * int(puzzle["h"])
	_check((puzzle["regions"] as Array).size() == cells, label + ": every cell belongs to a region")
	_check(_regions_valid(puzzle), label + ": regions are connected and have 1 to 5 cells")
	_check(Grid.check_values(puzzle, puzzle["solution"]).is_empty(), label + ": the stored solution follows every rule")
	_check(Grid.is_complete(puzzle, puzzle["solution"]), label + ": the stored solution is complete")
	_check(_givens_match_solution(puzzle), label + ": every given agrees with the solution")
	var found := Solver.count_solutions(puzzle, 2)
	_check(int(found["count"]) == 1, label + ": exactly one solution")
	_check(found["solution"] == puzzle["solution"], label + ": the solver finds the stored solution")
	var clues := _clue_count(puzzle)
	_check(clues >= 3, label + ": at least three clues")
	if clues > target:
		# Stopped above the target only because no clue can go without losing uniqueness.
		var stuck := true
		for i in range(cells):
			var givens: Array = (puzzle["givens"] as Array).duplicate()
			if int(givens[i]) == 0:
				continue
			givens[i] = 0
			var trial := puzzle.duplicate()
			trial["givens"] = givens
			if int(Solver.count_solutions(trial, 2)["count"]) == 1:
				stuck = false
				break
		_check(stuck, label + ": no clue could be removed while keeping one solution")


func _init() -> void:
	var p := Generator.generate(6, 6, 42, 14)
	_check_puzzle(p, 14, "6x6 seed 42")

	var again := Generator.generate(6, 6, 42, 14)
	_check(again == p, "the same seed gives the same puzzle")

	var other := Generator.generate(6, 6, 43, 14)
	_check(other != p, "a different seed gives a different puzzle")

	_check_puzzle(Generator.generate(5, 5, 7, 11), 11, "5x5 seed 7")
	_check_puzzle(Generator.generate(6, 5, 9, 13), 13, "6x5 seed 9")

	print("test_generator: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
