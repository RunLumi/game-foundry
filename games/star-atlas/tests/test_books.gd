extends "res://tests/base.gd"
## The books on the real scene: five, all open; the marks; opening a board; what the page counts.


func run() -> void:
	Milestones.record("205", Boards.COUNT)
	var g := await open_game()
	g.trail.pressed.emit()
	await settle(3)
	expect(g.sheets.page == "books", "the row of stars opens the books")
	for book in 5:
		var key := sheet_node(g, "Book%d" % book) as Button
		expect(key != null and not key.disabled and key.size.y >= 44.0, "book %d can be opened" % book)
	(sheet_node(g, "Book2") as Button).pressed.emit()
	await settle(3)
	expect(g.sheets.page == "book", "a book shows its boards")
	var shown := 0
	for i in range(200, 300):
		var cell := sheet_node(g, "Board%d" % (i + 1)) as Button
		expect(cell != null and not cell.disabled and cell.text == str(i - 199), "board %d of the book is open" % (i - 199))
		expect(cell.size.x >= 44.0 and cell.size.y >= 44.0, "and large enough for a finger")
		shown += 1
	expect(sheet_node(g, "Board206").mark == "done" and sheet_node(g, "Board207").mark == "open", "a done board has its star")
	await _scrolls(g, "Board211")
	g.sheets.open_language()
	await settle(3)
	await _scrolls(g, "Lang_am")
	g.sheets.open_menu()
	await settle(3)
	await _scrolls(g, "AutoCrossToggle")
	var drawn := [0]
	g.plate.draw.connect(func() -> void: drawn[0] += 1)
	Display.set_high_contrast(true)
	g.sheets.close_all()
	await settle(3)
	expect(drawn[0] > 0, "High contrast reaches the board at once")
	Display.set_high_contrast(false)
	g.sheets.open_book(2)
	await settle(3)
	(sheet_node(g, "Board300") as Button).pressed.emit()
	await settle(2)
	expect(not g.sheets.is_open() and int(g.state["level"]) == 299 and g.round_label.text == "Medium · Board 100", "the last board opens at once (%s)" % g.round_label.text)
	for size in [Vector2i(375, 667), Vector2i(414, 896), Vector2i(1024, 1366)]:
		root.size = size
		for index in [0, 30, 110, 260, 499]:
			g.open_board(index)
			await settle(4)
			var n := int(g.level["size"])
			var view: Vector2 = root.get_visible_rect().size
			var last: Rect2 = g.cells[n * n - 1].get_global_rect()
			expect(g.cells[0].get_global_rect().position.x >= 0.0 and last.end.x <= view.x, "%s: board %d stays inside" % [size, index])
			var least := 44.0 if n < 9 else 39.0
			expect(last.size.x >= least and last.size.y >= least, "%s: squares of %dx%d are %d or more (%d)" % [size, n, n, least, last.size.x])
			var keys: Rect2 = g.undo_button.get_global_rect()
			expect(keys.end.y <= view.y + 0.5 and last.end.y <= g.progress_label.get_global_rect().position.y + 1.0, "%s: board %d and all keys are on one screen (%d of %d)" % [size, index, keys.end.y, view.y])
	await close_game(g)


## A finger that starts on a key moves the sheet and does not press the key.
func _scrolls(g: Node, name: String) -> void:
	Input.emulate_touch_from_mouse = true  # makes the scrolling frame behave as on a phone
	var scroll: ScrollContainer = g.sheets._scroll
	var key := sheet_node(g, name) as Button
	scroll.scroll_vertical = 0
	await settle(3)
	var page: String = g.sheets.page
	var at := key.get_global_rect().get_center()
	await _finger(at, 1)
	for step in 10:
		at.y -= 20.0
		await _finger(at, 2)
	await _finger(at, 0)
	await settle(3)
	expect(scroll.scroll_vertical > 60, "a swipe that starts on %s moves the sheet (%d)" % [name, scroll.scroll_vertical])
	expect(g.sheets.page == page, "and does not press it")
	scroll.scroll_vertical = 0
	Input.emulate_touch_from_mouse = false


func _finger(at: Vector2, phase: int) -> void:
	var event: InputEventMouse
	if phase == 2:
		event = InputEventMouseMotion.new()
		event.relative = Vector2(0, -20)
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = phase == 1
	event.button_mask = 0 if phase == 0 else MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	root.push_input(event, true)
	await settle(1)
