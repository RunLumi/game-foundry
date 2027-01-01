extends "res://tests/base.gd"
## The rules by themselves: stretches, strokes, what counts as done, numbers that are ticked off.


func run() -> void:
	expect(Rules.runs([0, 1, 1, 0, 1, 2]) == [2, 1] and Rules.runs([1, 1, 1]) == [3] and Rules.runs([2, 0, 2]) == [], "stretches")
	var board := Boards.parse("cream .R.R./RRRRR/RRRRR/.RRR./..R..")
	expect(board["rows"] == [[1, 1], [5], [5], [3], [1]] and board["cols"] == [[2], [4], [4], [4], [2]], "a heart has the numbers of a heart")
	expect(Rules.complete(board, board["answer"]) and not Rules.complete(board, Rules.blank(board)), "painted right is done")
	var marked: Array = board["answer"].map(func(v: int) -> int: return Rules.PAINT if v == 1 else Rules.MARK)
	expect(Rules.complete(board, marked), "notes do not matter")
	marked[0] = Rules.PAINT
	expect(not Rules.complete(board, marked), "one square too many is not done")
	_strokes(board)
	_ticks()
	var half := Rules.blank(board)
	for c in range(5, 10):
		half[c] = Rules.PAINT
	expect(Rules.lines_done(board, half) == 1, "one line done")
	half = Rules.blank(board)
	half[1] = Rules.PAINT
	half[3] = Rules.PAINT
	expect(Rules.understood(board, half)[0] == Rules.MARK and Rules.understood(board, half)[5] == 0, "the rest of a done line counts as empty")
	expect(Rules.checked(board, Rules.packed(half)) == half, "a state survives the save")
	for bad in [null, 3, "012", "0".repeat(24) + "7", [1, 2], range(25), "0".repeat(26)]:
		expect(Rules.checked(board, bad).is_empty(), "not a state of this board: %s" % str(bad))
	expect(Rules.checked(board, half.map(func(v: int) -> float: return float(v))) == half, "numbers from JSON are fine")


func _strokes(board: Dictionary) -> void:
	var empty := Rules.blank(board)
	var row := Rules.stroke(board, empty, Rules.PAINT, 5, 9)
	expect(row["touched"] == [5, 6, 7, 8, 9] and row["state"].count(1) == 5 and empty.count(1) == 0, "a stroke paints a row and changes no older state")
	expect(Rules.stroke(board, empty, Rules.PAINT, 9, 5)["state"] == row["state"], "also from right to left")
	expect(Rules.stroke(board, empty, Rules.PAINT, 2, 22)["touched"] == [2, 7, 12, 17, 22], "or down a column")
	expect(Rules.stroke(board, empty, Rules.PAINT, 0, 13)["touched"] == [0, 1, 2, 3], "a slanted finger keeps to the longer way")
	expect(Rules.stroke(board, row["state"], Rules.PAINT, 7, 9)["state"].count(1) == 2, "on paint it takes paint away")
	var noted: Array = Rules.stroke(board, empty, Rules.MARK, 7, 7)["state"]
	var over := Rules.stroke(board, noted, Rules.PAINT, 5, 9)
	expect(over["state"][7] == Rules.MARK and over["state"].count(1) == 4, "a brush does not run over a note")
	expect(Rules.stroke(board, noted, Rules.PAINT, 7, 7)["state"][7] == Rules.PAINT, "but a tap on the note itself paints")
	expect(Rules.stroke(board, noted, Rules.MARK, 7, 7)["state"][7] == 0, "a note on a note takes it away")
	expect(Rules.stroke(board, row["state"], Rules.MARK, 5, 9)["state"].count(Rules.MARK) == 5, "notes go over paint when they begin there")


func _ticks() -> void:
	expect(Rules.ticked([2, 1], [1, 1, 2, 0, 0, 0]) == [true, false], "the first number is ticked when its stretch is closed")
	expect(Rules.ticked([2, 1], [1, 1, 0, 0, 0, 0]) == [false, false], "not while it could grow")
	expect(Rules.ticked([2, 1], [0, 0, 0, 0, 2, 1]) == [false, true], "the last from the other end")
	expect(Rules.ticked([2, 1], [1, 1, 0, 0, 1, 0]) == [true, true], "all when the line is right")
	expect(Rules.ticked([1, 1], [0, 1, 2, 0, 0]) == [false, false], "a stretch after an open square may be another number")
	expect(Rules.ticked([], [0, 0, 0]) == [], "a line of zero has nothing to tick")
