extends "res://tests/base.gd"
## Today's board on the real scene: a state of its own, resumed after a restart, counted for the day
## it was opened, never mixed with the books.


func run() -> void:
	var today := Daily.today()
	var g := await open_game()
	g.open_board(340)
	Qa.draw(g, g.level["path"].slice(0, 3))
	var books: Dictionary = g.state.duplicate(true)
	g.sheets.open_menu()
	(sheet_node(g, "DailyKey") as Button).pressed.emit()
	await settle(2)
	expect(g.in_daily() and int(g.state["level"]) == Boards.day_index(today), "the menu opens today's board")
	expect(int(g.state["level"]) >= Boards.COUNT, "which is in none of the books")
	expect(g.round_label.text.begins_with("Today's board · ") and g.trail.marks.is_empty(), "the page says so (%s)" % g.round_label.text)
	Qa.draw(g, g.level["path"].slice(0, 4))
	expect(g.journey_state == books and Progress.load_saved() == books, "the books are untouched")
	var path: Array = g.state["path"].duplicate()
	await close_game(g)

	g = await open_game()
	expect(g.in_daily() and g.state["path"] == path, "after a restart it is open again with its path")
	solve_by_taps(g)
	expect(Daily.is_solved(today) and say(g).begins_with("Today's board is solved."), "solving it counts for the day")
	expect(Milestones.solved_count() == 0, "and not for the badges")
	expect(g.next_button.text == "Back to the boards", "Next leads back")
	g._next()
	await settle(2)
	expect(not g.in_daily() and g.state == books, "to the board and its path")
	await close_game(g)

	# Finished after midnight: counts for the day it was opened, and is not the new day's board.
	Daily.clear_all()
	DailyBoard.clear_all()
	g = await open_game()
	g.open_daily()
	g.daily_date = "2026-01-05"
	solve_by_taps(g)
	expect(Daily.is_solved("2026-01-05") and not Daily.is_solved(today), "a board finished after midnight counts for its own day")
	g.sheets.open_menu()
	var fresh := sheet_node(g, "DailyKey") as Button
	expect(fresh != null, "after midnight the menu offers the new board")
	fresh.pressed.emit()
	expect(g.in_daily() and g.daily_date == today and not g.is_solved(), "and opens it")
	g.close_daily()
	for bad in [{"date": today, "open": "yes", "state": {"level": []}}, {"date": today, "open": true, "state": {"level": [], "path": 3}}, {"date": today, "open": true, "state": {}}]:
		var file := FileAccess.open(DailyBoard.PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(bad))
		file.close()
		await close_game(g)
		g = await open_game()
		expect(g.cells.size() > 0 and g.state["path"] is Array, "a damaged day board does no harm: %s" % str(bad))
		if g.in_daily():
			g.close_daily()
	# A board saved by version 1.0, which chose among its 190, is not taken for today's.
	DailyBoard.save(today, true, {"version": 1, "level": 12, "unlocked": 1, "path": [Boards.make(12)["path"][0]]})
	g.open_daily()
	expect(int(g.state["level"]) == Boards.day_index(today) and g.state["path"].is_empty(), "an old day board gives way to today's")
	g.close_daily()
	await close_game(g)
