extends "res://tests/base.gd"
## The hint key on the real scene: the first press shows and says, the second draws; a wrong track is
## led back; every step can be undone; hints alone finish boards of every book.


func run() -> void:
	var g := await open_game()
	g._hint()
	var empty: Array = g.state["lines"]
	expect(say(g).begins_with("Line ") and g.town.hint_cells.size() == 1 and g.state["lines"] == Rules.blank(g.level), "the first press only shows (%s)" % say(g))
	var reason := say(g)
	g._hint()
	expect(g.state["lines"] != empty and g.why_text() == reason, "the second draws; the reason stays in the sheet")
	g._undo()
	expect(g.state["lines"] == empty, "Undo takes it back")
	for index in [Boards.START, 250, 400, 600, 50]:
		g.open_board(index)
		g._restart()
		for press in 400:
			if g.is_solved():
				break
			g._hint()
		expect(g.is_solved() and say(g).contains("Solved with"), "board %d: hints alone finish it, and are counted" % index)
	g.open_board(420)
	g._restart()
	Qa.stroke(g, g.level["answer"][0])
	var right: Array = g.state["lines"]
	expect(not Qa.wrong_step(g).is_empty(), "a track goes wrong")
	var wrong: Array = g.state["lines"]
	g._hint()
	expect(say(g).contains("goes wrong after the ring") and g.state["lines"] == wrong, "the hint shows from where")
	g._hint()
	expect(g.state["lines"] == right, "the second press leads back")
	g._undo()
	expect(g.state["lines"] == wrong, "and Undo takes that back")
	Qa.show(g, "cross420")
	expect(not g.town.crossed.is_empty() and say(g).begins_with("Any other way"), "ways that will not do are crossed out")
	g.drag(0)
	Qa.stroke(g, g.level["answer"][0].slice(0, 2))
	expect(g.town.crossed.is_empty() and g.town.hint_cells.is_empty(), "the next stroke clears the signs")
	await close_game(g)
