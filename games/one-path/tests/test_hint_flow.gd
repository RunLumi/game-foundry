extends "res://tests/base.gd"
## The hint key on the real scene: the first press shows and says, the second makes the step; from a
## path that cannot be finished it leads back; every step can be undone.


func run() -> void:
	var g := await open_game()
	g.open_board(HOUSE)
	g._hint()
	expect(say(g).begins_with("Two dots have an odd number") and g.plate.hint_cells.size() == 1 and g.state["path"].is_empty(), "the first press only shows")
	g._hint()
	expect(g.state["path"].size() == 1 and say(g).begins_with("Good.") and g.why_text().begins_with("Two dots"), "the second starts there; the reason stays in the sheet")
	var guard := 0
	while not g.is_solved() and guard < 100:
		guard += 1
		g._hint()
	expect(g.is_solved() and say(g).begins_with("Solved with"), "hints alone light the sign, and are counted")
	g.open_board(STUCK)
	Qa.draw(g, Qa.stuck_path(g.level))
	var stuck: Array = g.state["path"].duplicate()
	g._hint()
	expect(say(g).begins_with("From here some lines stay dark") and g.state["path"] == stuck and g.plate.hint_cells.size() == 1, "a dead end: the hint shows how far to go back")
	g._hint()
	expect(g.state["path"].size() < stuck.size() and Rules.can_finish(g.level, g.state["path"]), "the second press goes there")
	g._undo()
	expect(g.state["path"] == stuck, "and Undo takes that back")
	g.open_board(HOUSE)
	g._restart()
	var even: int = range(g.level["points"].size()).filter(func(v: int) -> bool: return not v in Rules.odd_dots(g.level))[0]
	g.reach(even)
	g._hint()
	expect(say(g).begins_with("This start cannot"), "a wrong start is named")
	g._hint()
	expect(g.state["path"].is_empty(), "and cleared")
	Qa.show(g, "wait440")
	expect(not g.plate.crossed.is_empty() and say(g).begins_with("Lines with a cross have to wait"), "lines that have to wait are crossed out")
	var dot: int = g.plate.hint_cells[0]
	g.reach(dot)
	expect(g.plate.crossed.is_empty() and g.plate.hint_cells.is_empty(), "the next step clears the signs")
	await close_game(g)
