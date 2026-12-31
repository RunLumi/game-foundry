extends "res://tests/base.gd"
## Playing on the real scene: the first board and its pointer, drawing, Undo, Start again, moving
## between boards, the page after a restart, and a finished book.


func run() -> void:
	clean()
	var g := await open_game()
	expect(int(g.state["level"]) == 0 and g.sea.isles.size() == 5, "a new player is on board 1 at once")
	expect(not g.sheets.is_open() and not g.next_button.visible, "with nothing in the way")
	expect(g.sea.coach_edge >= 0 and say(g) == "Draw a finger from one island to the next.", "a pointer rests on a bridge of the solution")
	var coach: int = g.sea.coach_edge
	var a := int(g.level["edges"][coach][0])
	g._join(coach)
	expect(int(g.state["entries"][coach]) == 1 and say(g) == "The number says how many bridges an island gets.", "the first bridge brings the next sentence")
	g._undo()
	expect(int(g.state["entries"][coach]) == 0 and g.undo_button.disabled, "Undo takes it back")
	var want := 2 if mini(int(g.level["clues"][a]), int(g.level["clues"][int(g.level["edges"][coach][1])])) > 1 else 0
	g._join(coach)
	g._join(coach)
	expect(int(g.state["entries"][coach]) == want, "the second tap gives two bridges, or none where an island shows 1")
	if want == 2:
		g._restart()
		expect(g.state["entries"] == Rules.blank(g.level) and g.restart_button.disabled, "Start again empties the board")
		g._undo()
		expect(int(g.state["entries"][coach]) == want, "Undo takes even that back")
		g._undo()
		expect(int(g.state["entries"][coach]) == 1, "and every step before it")
		g._undo()
		expect(g.state["entries"] == Rules.blank(g.level) and g.undo_button.disabled, "and the first press is taken back too")
		expect(a >= 0, "the pointer names an island")
	solve_by_drawing(g)
	await settle(2)
	expect(g.is_solved() and g.next_button.visible and not g.hint_button.visible, "a solved board offers Next")
	expect(g.progress_label.text == "Every island is joined", "and says so")
	expect(Progress.is_done(g.state, 0) and Milestones.solved_count() == 1, "it counts once")
	var rounds: int = g._review.completions()
	g._undo()
	expect(not g.is_solved() and g.hint_button.visible, "Undo brings the board back")
	solve_by_drawing(g)
	expect(Milestones.solved_count() == 1 and g._review.completions() == rounds, "solving it again counts no second time")
	g._next()
	await settle(2)
	expect(int(g.state["level"]) == 1 and say(g) == "", "Next opens board 2, without lessons")

	# Moving between boards, and what the page remembers.
	for index in [479, 0, 250]:
		g.open_board(index)
		expect(int(g.state["level"]) == index, "board %d opens although nothing before it is done" % (index + 1))
	var free := free_edge(g.level, g.state["entries"])
	g._join(free)
	g.open_board(251)
	expect(g.mark_of(250) == "begun" and g.mark_of(251) == "here_open", "the row of stars shows what was begun")
	g.open_board(250)
	expect(int(g.state["entries"][free]) == 1, "its mark is still there")
	var entries: Array = g.state["entries"].duplicate()
	await close_game(g)
	g = await open_game()
	expect(int(g.state["level"]) == 250 and g.state["entries"] == entries, "after a restart everything is as it was")
	g.open_board(0)
	g._restart()
	g.open_board(250)
	await close_game(g)

	# The last board of a book leads to the books.
	g = await open_game()
	for i in range(0, Boards.FIRST[1]):
		if i != 0:
			Milestones.record(str(i), Boards.COUNT)
	g.open_board(0)
	g._restart()
	solve_by_drawing(g)
	expect(g.next_button.text == "Books", "a finished book leads to the books")
	g._next()
	expect(g.sheets.page == "books", "and opens them")
	await close_game(g)
