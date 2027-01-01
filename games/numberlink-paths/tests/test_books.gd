extends "res://tests/base.gd"
## The books on the real scene: all open, the marks, opening a board, sheets that scroll, and every
## kind of board on one screen with all keys.


func run() -> void:
	Milestones.record("365", Boards.COUNT)
	var g := await open_game()
	g.board_button.pressed.emit()
	await settle(3)
	expect(g.sheets.page == "books", "the name of the board opens the books")
	for book in Boards.SHELF.size():
		var key := sheet_node(g, "Book%d" % book) as Button
		expect(key != null and not key.disabled and key.size.y >= 44.0, "book %d can be opened" % book)
	(sheet_node(g, "Book2") as Button).pressed.emit()
	await settle(3)
	expect(g.sheets.page == "book", "a book shows its boards")
	for i in range(360, 510):
		var cell := sheet_node(g, "Board%d" % (i + 1)) as Button
		expect(cell != null and not cell.disabled and cell.text == str(i - 359), "board %d of the book is open" % (i - 359))
		expect(cell.size.x >= 44.0 and cell.size.y >= 44.0, "and large enough for a finger")
	expect(sheet_node(g, "Board366").mark == "done" and sheet_node(g, "Board367").mark == "open", "a done board shows it")
	await _scrolls(g, "Board372")
	g.sheets.open_language()
	await settle(3)
	await _scrolls(g, "Lang_")
	g.sheets.open_menu()
	await settle(3)
	await _scrolls(g, "ReduceMotionToggle")
	var drawn := [0]
	g.town.draw.connect(func() -> void: drawn[0] += 1)
	Display.set_high_contrast(true)
	g.sheets.close_all()
	await settle(3)
	expect(drawn[0] > 0, "High contrast reaches the town at once")
	Display.set_high_contrast(false)
	g.sheets.open_book(2)
	await settle(3)
	(sheet_node(g, "Board510") as Button).pressed.emit()
	await settle(2)
	expect(not g.sheets.is_open() and int(g.state["level"]) == 509 and g.board_button.text == "Hard · Board 150", "the last board opens at once (%s)" % g.board_button.text)
	for size in [Vector2i(375, 667), Vector2i(414, 896), Vector2i(1024, 1366)]:
		root.size = size
		for index in [110, 209, 360, 509, 659, 109]:
			g.open_board(index)
			await settle(4)
			var view: Vector2 = root.get_visible_rect().size
			var wall: Rect2 = g.town.get_global_rect()
			for i in g.cells.size():
				expect(wall.grow(-14.0).has_point(g.town.global_position + g.town.spot(i)), "%s: board %d: square %d is in the town" % [size, index, i])
			expect(g.town._side >= 42.0, "%s: board %d: squares of %.1f points" % [size, index, g.town._side])
			var keys: Rect2 = g.undo_button.get_global_rect()
			expect(wall.position.x >= 0.0 and wall.end.x <= view.x and keys.end.y <= view.y + 0.5 and wall.end.y <= g.strip.get_global_rect().position.y + 1.0, "%s: board %d and all keys are on one screen" % [size, index])
	await close_game(g)


## A finger that starts on a key moves the sheet and does not press the key.
func _scrolls(g: Node, name: String) -> void:
	Input.emulate_touch_from_mouse = true  # makes the scrolling frame behave as on a phone
	var scroll: ScrollContainer = g.sheets._scroll
	var key := sheet_node(g, name) as Button
	scroll.scroll_vertical = 0
	await settle(3)
	if scroll.get_child(0).size.y <= scroll.size.y + 80.0:
		Input.emulate_touch_from_mouse = false
		return  # nothing to scroll yet (one language)
	var page: String = g.sheets.page
	var at := key.get_global_rect().get_center()
	await finger(at, 1)
	for step in 10:
		at.y -= 20.0
		await finger(at, 2, Vector2(0, -20))
	await finger(at, 0)
	await settle(3)
	expect(scroll.scroll_vertical > 60, "a swipe that starts on %s moves the sheet (%d)" % [name, scroll.scroll_vertical])
	expect(g.sheets.page == page, "and does not press it")
	scroll.scroll_vertical = 0
	Input.emulate_touch_from_mouse = false
