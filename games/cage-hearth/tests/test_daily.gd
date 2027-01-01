extends "res://tests/base.gd"
## Today's board on the real scene: a state of its own, resumed after a restart, counted for the day
## it was opened, never mixed with the books.


func run() -> void:
	var today := Daily.today()
	var g := await open_game()
	g.open_board(140)
	press(g, 3, 1)
	var books: Dictionary = g.state.duplicate(true)
	g.sheets.open_menu()
	(sheet_node(g, "DailyKey") as Button).pressed.emit()
	await settle(2)
	expect(g.in_daily() and int(g.state["level"]) == Boards.day_index(today) and int(g.state["level"]) >= Boards.COUNT, "the menu opens today's board, which is in no book")
	expect(g.round_label.text.begins_with("Today's board · ") and g.trail.marks.is_empty(), "the page says so (%s)" % g.round_label.text)
	press(g, 7, 2)
	g._toggle_notes()
	press(g, 8, 3)
	expect(g.journey_state == books and Progress.load_saved() == books, "the books are untouched")
	var entries: Array = g.state["entries"].duplicate()
	var notes: Array = g.state["notes"].duplicate()
	await close_game(g)

	g = await open_game()
	expect(g.in_daily() and g.state["entries"] == entries and g.state["notes"] == notes and notes[8] == 4, "after a restart it is open again as it was")
	g._restart()
	solve_by_keys(g)
	expect(Daily.is_solved(today) and say(g).begins_with("Today's board is solved."), "solving it counts for the day")
	expect(Milestones.solved_count() == 0 and g.next_button.text == "Back to the boards", "not for the badges; Next leads back")
	g._next()
	await settle(2)
	expect(not g.in_daily() and int(g.state["level"]) == 140 and int(g.state["entries"][3]) == 1, "to the board and its numbers")
	await close_game(g)

	Daily.clear_all()
	DailyBoard.clear_all()
	g = await open_game()
	g.open_daily()
	g.daily_date = "2026-01-05"
	g._restart()
	solve_by_keys(g)
	expect(Daily.is_solved("2026-01-05") and not Daily.is_solved(today), "a board finished after midnight counts for its own day")
	g.close_daily()
	# a day board of version 1.0, which chose among the 4x4 boards, is not taken for today's
	DailyBoard.save(today, true, {"version": 1, "level": 12, "unlocked": 1, "entries": Rules.blank(Boards.make(12))})
	g.open_daily()
	expect(int(g.state["level"]) == Boards.day_index(today) and g.state["entries"] == Rules.blank(g.level), "an old day board gives way to today's")
	g.close_daily()
	await close_game(g)
