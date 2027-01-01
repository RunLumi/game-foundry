extends "res://tests/base.gd"
## Boards on the real scene: Next, a finished board played again, Start again (asks after more than 20
## slides), each board keeping its tiles and steps back, today's board, and a day board of another
## date that is not shown open.


func run() -> void:
	var g := await open_game()
	await _next_and_reopen(g)
	await _start_again(g)
	await close_game(g)
	await _keeps_steps()
	await _today()
	await _midnight()


func _next_and_reopen(g: Node) -> void:
	g.open_board(0)
	await settle(4)
	await solve_by_route(g)
	expect(g.is_solved() and g.state["done"].has("0"), "board 1 is solved and done")
	var expected: int = Save.next_open(g.state, 0)
	expect(expected == 1, "the next board not done after board 1 is board 2 (%d)" % expected)
	g.next_button.pressed.emit()
	await settle(4)
	expect(g.index() == expected, "Next opens the next board that is not done (opened %d)" % g.index())
	g.open_board(0)
	await settle(4)
	expect(not g.is_solved() and int(g.part["moves"]) == 0 and g.state["done"].has("0"),
		"a finished board opened again starts again and stays done")


func _start_again(g: Node) -> void:
	g.open_board(200)
	await settle(4)
	var guard := 0
	while int(g.part["moves"]) <= 20 and not g.is_solved() and guard < 300:
		guard += 1
		var route: Dictionary = Guide.route(g.tray["n"], g.part["entries"], g.tray["goal"])
		for cell in route["pushes"]:
			tap(g, cell)
	var moved: Array = g.part["entries"].duplicate()
	expect(int(g.part["moves"]) > 20 and not g.is_solved(), "board 201 has more than 20 slides (%d)" % int(g.part["moves"]))
	g.sheets.open_menu()
	(sheet_node(g, "RestartKey") as Button).pressed.emit()
	expect(g.sheets.page == "confirm" and sheet_node(g, "RestartYes") != null, "Start again asks first after more than 20 slides")
	expect(g.part["entries"] == moved, "nothing changes until the player says yes")
	(sheet_node(g, "RestartYes") as Button).pressed.emit()
	await settle(2)
	expect(not g.sheets.is_open() and g.part["entries"] == g.tray["start"], "the yes restarts the board")
	g.hint_button.pressed.emit()
	tap(g, legal_cells(g)[0])
	await settle(2)
	g.sheets.open_menu()
	(sheet_node(g, "RestartKey") as Button).pressed.emit()
	expect(not g.sheets.is_open() and g.part["entries"] == g.tray["start"], "with 20 slides or fewer Start again does not ask")


## Each board keeps its tiles and its steps back when another board is opened, and after the scene is
## closed and opened again. A board keeps every step it has made (a long game can go back all the way).
func _keeps_steps() -> void:
	var g := await open_game()
	g.open_board(2)
	await settle(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	await random_pushes(g, 3, rng)
	var tiles: Array = g.part["entries"].duplicate()
	var back: Array = g.part["back"].duplicate()
	g.open_board(3)
	await settle(4)
	g.open_board(2)
	await settle(4)
	expect(g.part["entries"] == tiles and g.part["back"] == back, "a board keeps its tiles and steps back when another is opened")
	await close_game(g)
	g = await open_game()
	g.open_board(2)
	await settle(4)
	expect(g.part["entries"] == tiles and g.part["back"] == back, "a board keeps its tiles and steps back after the scene is opened again")
	g.open_board(505)
	await settle(4)
	await random_pushes(g, 120, rng)
	var kept: int = g.part["back"].size()
	g.open_board(506)
	await settle(4)
	g.open_board(505)
	await settle(4)
	expect(g.part["back"].size() == kept, "a board keeps all %d of its steps back when another is opened (%d kept)" % [kept, g.part["back"].size()])
	await close_game(g)


func _today() -> void:
	var g := await open_game()
	g.open_daily()
	await settle(4)
	expect(g.in_daily(), "today's board opens")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	await random_pushes(g, 4, rng)
	var played: Array = g.part["entries"].duplicate()
	g.close_daily()
	await settle(2)
	expect(not g.in_daily(), "closing today's board shows the books' board again")
	g.open_daily()
	await settle(4)
	expect(g.part["entries"] == played, "today's board keeps its tiles when closed and opened")
	await solve_by_route(g)
	await settle(4)
	expect(g.is_solved() and Daily.is_solved(Daily.today()), "today's board is solved and counted for the day")
	expect(g.status_label.accessibility_name.begins_with(Daily.status_text(Daily.today())), "the status says today's board is solved")
	await close_game(g)


## A day board saved for another date is not shown open; today's is.
func _midnight() -> void:
	var board := Trays.day("2020-02-02")
	var state := Save.defaults()
	state["day"] = {"date": "2020-02-02", "entries": board["start"].duplicate(), "moves": 0, "back": [], "open": true}
	Save.write(state)
	var g := await open_game()
	expect(not g.in_daily() and not g.state["day"]["open"], "a day board of another date is not shown open")
	await close_game(g)
	state["day"] = {"date": Daily.today(), "entries": Trays.day(Daily.today())["start"].duplicate(), "moves": 0, "back": [], "open": true}
	Save.write(state)
	g = await open_game()
	expect(g.in_daily(), "today's day board is shown open when it was open")
	await close_game(g)
