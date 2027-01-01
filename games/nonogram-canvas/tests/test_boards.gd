extends "res://tests/base.gd"
## Every picture: its numbers, one answer, no guess ever, no two alike, and enough to do in each.


func run() -> void:
	expect(Boards.SIZES.reduce(func(a: int, b: int) -> int: return a + b) == Boards.COUNT, "the shelves hold all boards")
	expect(Boards.Art.SMALL.size() == 130 and Boards.Art.MEDIUM.size() == 96 and Boards.Art.LARGE.size() == 60 and Boards.Art.MURALS.size() == 72
		and Boards.Art.TILES.size() == Boards.DAY_COUNT, "as many as the listing says")
	expect(Boards.Art.MURAL_NAMES.size() == Boards.mural_count(), "each mural has a name")
	var seen := {}
	for index in ALL:
		var board := Boards.make(index)
		var n: int = board["n"]
		var side: int = n
		match Boards.shelf_of(index):
			Boards.SMALL:
				expect(n in [5, 6], "small board %d is %d wide" % [index, n])
			Boards.MEDIUM, Boards.MURALS:
				expect(n == 10, "board %d is 10 wide" % index)
			Boards.LARGE:
				expect(n == 15, "board %d is 15 wide" % index)
			_:
				expect(n == (15 if (index - Boards.COUNT) % 7 >= 5 else 10), "tile %d has the size of its weekday" % index)
		expect(board["answer"].size() == side * side and board["paint"].size() == side * side, "board %d is square" % index)
		expect(Rules.complete(board, board["answer"]), "board %d: the answer is right" % index)
		expect(_by_logic(board), "board %d is finished line by line, without a guess" % index)
		var key := Rules.packed(board["answer"])
		expect(not seen.has(key), "board %d is not board %s again" % [index, seen.get(key, "")])
		seen[key] = index
		if index >= 130:
			expect(board["answer"].count(1) >= side * side * 0.2 and board["answer"].count(1) <= side * side * 0.92, "board %d: %d squares to paint" % [index, board["answer"].count(1)])
			var colors := {}
			for c in board["paint"]:
				colors[c] = true
			expect(colors.size() >= 2, "board %d has colors" % index)
	for index in ALL:  # mirrored or turned copies among the drawn pictures would be dull too
		if index < 130 or index >= 286:
			continue
		for other in _turned(Boards.make(index)):
			expect(not seen.has(other) or seen[other] == index, "board %d is not board %s turned" % [index, seen.get(other, "")])
	_days()


## Only what the numbers of single lines force; finishing like this also proves there is one answer.
func _by_logic(board: Dictionary) -> bool:
	var n: int = board["n"]
	var state := Rules.blank(board)
	var moved := true
	while moved:
		moved = false
		for down in [false, true]:
			for k in n:
				var line := Rules.line(state, k, down, n)
				if not line.has(0):
					continue
				var seen := Hints.read_line(board["cols" if down else "rows"][k], line)
				if seen.is_empty():
					return false
				var at := Rules.squares(k, down, n)
				for p in seen["on"]:
					state[at[p]] = Rules.PAINT
					moved = true
				for p in seen["off"]:
					state[at[p]] = Rules.MARK
					moved = true
	return not state.has(0) and range(n * n).all(func(i: int) -> bool: return (state[i] == Rules.PAINT) == (board["answer"][i] == 1))


func _turned(board: Dictionary) -> Array:
	var n: int = board["n"]
	var out := []
	for how in range(1, 8):
		var text := ""
		for y in n:
			for x in n:
				var a := n - 1 - x if how & 1 else x
				var b := n - 1 - y if how & 2 else y
				text += str(board["answer"][a * n + b if how & 4 else b * n + a])
		out.append(text)
	return out


func _days() -> void:
	var seen := {}
	for d in Boards.DAY_COUNT:
		var date := Days.shifted("2027-01-04", d)
		var index := Boards.day_index(date)
		expect(index >= Boards.COUNT and index < ALL and not seen.has(index), "%s has a tile of its own" % date)
		seen[index] = true
		expect((int(Boards.make(index)["n"]) == 15) == (Days.weekday(date) >= 5), "%s: large on Saturday and Sunday only" % date)
	expect(Days.weekday("2027-01-04") == 0 and Days.weekday("2027-01-03") == 6, "the week begins on Monday")
	expect(Boards.day_index("2027-01-04") == Boards.day_index(Days.shifted("2027-01-04", 371)), "after 53 weeks they come again")
	expect(Days.shifted("2026-12-31", 1) == "2027-01-01" and Days.shifted("2028-03-01", -1) == "2028-02-29", "dates count across months and years")
