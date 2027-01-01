extends "res://tests/base.gd"
## What test_daily.gd leaves out: hints of today's board are counted for the day only, today's bridges
## come back when one returns to it, leaving it stays left after a restart, and a board saved on
## another date is never used.


func run() -> void:
	var today := Daily.today()
	var g := await open_game()
	g.open_daily()
	while g.state["entries"] == Rules.blank(g.level):
		g.hint_button.pressed.emit()
	expect(HintLog.used(Daily.level_key(today)) == 1, "a hint on today's board counts for the day")
	expect(HintLog.used("0") == 0, "and not for the board of the books")
	var entries: Array = g.state["entries"].duplicate()
	expect(entries != Rules.blank(g.level), "the hint made its step")
	g.close_daily()
	expect(not DailyBoard.was_open(today), "leaving today's board is remembered")
	await close_game(g)

	g = await open_game()
	expect(not g.in_daily() and int(g.state["level"]) == 0, "the next start opens the books")
	g.open_daily()
	expect(g.state["entries"] == entries, "today's bridges are still there")
	g.close_daily()
	await close_game(g)

	var index := Boards.day_index(today)
	var other := Rules.blank(Boards.make(index))
	other[0] = 1
	DailyBoard.save("2000-01-01", true, {"version": Progress.VERSION, "level": index, "unlocked": 1, "entries": other})
	g = await open_game()
	expect(not g.in_daily(), "a board of another date does not open at the start")
	g.open_daily()
	expect(g.state["entries"] == Rules.blank(g.level), "and its bridges are not used for today")
	g.close_daily()
	await close_game(g)
	DailyBoard.clear_all()
