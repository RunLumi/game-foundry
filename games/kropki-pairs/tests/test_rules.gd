extends "res://tests/base.gd"
## The rules, checked against a second statement of them written here.


func _right(level: Dictionary, grid: Array) -> Array:
	var n: int = level["size"]
	return range(n * n).map(func(cell: int) -> bool:
		for edge in level["edges"]:
			if cell == edge[0] or cell == edge[1]:
				var low := mini(grid[edge[0]], grid[edge[1]])
				var high := maxi(grid[edge[0]], grid[edge[1]])
				var marks := ("w" if high - low == 1 else "") + ("b" if high == low * 2 else "")
				if low == high or edge[2] == "." and marks != "" or edge[2] != "." and not marks.contains(edge[2]):
					return false
		return range(cell % n, n * n, n).filter(func(c: int) -> bool: return grid[c] == grid[cell]).size() == 1)


func run() -> void:
	expect(Rules.fits("w", 1, 2) and Rules.fits("b", 1, 2) and not Rules.fits(".", 1, 2), "1 beside 2 fits both pearls, never none")
	expect(Rules.fits("w", 4, 3) and not Rules.fits("b", 4, 3) and Rules.fits("b", 3, 6) and Rules.fits(".", 1, 4) and not Rules.fits(".", 3, 3), "the other pairs")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 400:
		var index := rng.randi_range(0, Boards.COUNT + Boards.DAY_COUNT - 1)
		var level := Boards.make(index)
		var n: int = level["size"]
		var grid := Boards.solution(index).duplicate()
		for swap in rng.randi_range(0, 6):
			var row := rng.randi_range(0, n - 1) * n
			var a := row + rng.randi_range(0, n - 1)
			var b := row + rng.randi_range(0, n - 1)
			if not level["tied"].has(a) and not level["tied"].has(b):
				var held: int = grid[a]
				grid[a] = grid[b]
				grid[b] = held
		expect(Rules.valid_entries(level, grid), "swaps in a row stay valid")
		expect(Rules.lit(level, grid) == _right(level, grid), "board %d: the clear beads are the right ones" % index)
		expect(Rules.complete(level, grid) == (grid == Boards.solution(index)), "only the answer is complete")
		expect(Rules.fewest(level, grid, Boards.solution(index)) <= 6, "never more swaps back than were made")
	var level := Boards.make(0)
	expect(Rules.fewest(level, [1, 2, 3, 4] + level["start"].slice(4), [2, 1, 4, 3] + level["start"].slice(4)) == 2, "two swaps for two pairs")
	expect(Rules.fewest(level, [1, 2, 3, 4] + level["start"].slice(4), [2, 3, 4, 1] + level["start"].slice(4)) == 3, "three for a round of four")
	var good: Array = level["start"].duplicate()
	for bad in [null, 7, [], good.slice(1), good.map(func(_v: int) -> int: return 1), good.map(func(v: int) -> float: return v + 0.5), good.map(func(v: int) -> String: return str(v))]:
		expect(not Rules.valid_entries(level, bad), "refused: %s" % str(bad))
	var tied: int = level["tied"].keys()[0]
	var moved: Array = good.duplicate()
	var other: int = range(tied - tied % 4, tied - tied % 4 + 4).filter(func(c: int) -> bool: return c != tied)[0]
	moved[tied] = good[other]
	moved[other] = good[tied]
	expect(not Rules.valid_entries(level, moved), "a bead with silver ends cannot have moved")
