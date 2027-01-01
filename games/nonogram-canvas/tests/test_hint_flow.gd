extends "res://tests/base.gd"
## The hint key on the real scene: the first press shows and says, the second paints; wrong squares are
## ringed, then cleared; every step can be undone; hints alone finish a board of every shelf.


func run() -> void:
	var g := await open_game()
	g.open_board(180)
	g._hint()
	expect(Rules.is_blank(g.state["marks"]) and not g.easel.hint_cells.is_empty() and g.easel.hint_line.x >= 0, "the first press only shows (%s)" % say(g))
	var reason := say(g)
	expect(reason.begins_with("Row ") or reason.begins_with("Column "), "and names the line")
	expect(g.easel.cells[g.easel.hint_cells[0]].accessibility_name.ends_with("The hint means this square"), "a screen reader finds the squares")
	g._hint()
	expect(not Rules.is_blank(g.state["marks"]) and g.why_text() == reason and say(g).contains("Go on from here."), "the second does it; the reason stays in the sheet")
	g._undo()
	expect(Rules.is_blank(g.state["marks"]), "Undo takes it back")
	for index in [0, 100, 131, 230, 300]:
		g.open_board(index)
		g._restart()
		for press in 400:
			if g.is_solved():
				break
			g._hint()
		expect(g.is_solved() and say(g).contains("Solved with"), "board %d: hints alone finish it, and are counted (%s)" % [index, say(g)])
	g.open_board(181)
	g._restart()
	var wrong: int = g.board["answer"].find(0)
	stroke(g, wrong, wrong)
	var before: Array = g.state["marks"]
	g._hint()
	expect(g.easel.hint_cells == [wrong] and g.state["marks"] == before and say(g).contains("not right"), "a wrong square is ringed first")
	g._hint()
	expect(g.state["marks"][wrong] == 0, "then cleared")
	expect(g.why_text() == "", "and no reason is left to read")
	g._undo()
	expect(g.state["marks"] == before, "and Undo takes that back")
	g._hint()
	stroke(g, 5, 5)
	expect(g.easel.hint_cells.is_empty() and g.easel.hint_line.x < 0, "the next stroke clears the signs")
	g.open_board(0)
	g._restart()
	solve_by_strokes(g)
	expect(not say(g).contains("Solved with"), "after Start again, hints of the round before do not count (%s)" % say(g))
	await close_game(g)
