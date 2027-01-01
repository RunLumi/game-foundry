extends "res://tests/base.gd"
## The pictures on the real scene: all open, the marks, murals, sheets that scroll, and every kind of board
## on one screen with all keys.


func run() -> void:
	Milestones.record("135", Boards.COUNT)
	Milestones.record("286", Boards.COUNT)
	var g := await open_game()
	g.board_button.pressed.emit()
	await settle(3)
	expect(g.sheets.page == "pictures", "the name of the board opens the pictures")
	for shelf in 3:
		var key := sheet_node(g, "Book%d" % shelf) as Button
		expect(key != null and not key.disabled and key.size.y >= 44.0, "shelf %d can be opened" % shelf)
	for mural in 6:
		var key := sheet_node(g, "Mural%d" % mural) as Button
		expect(key != null and key.text == ("1/12" if mural == 0 else "0/12"), "mural %d shows how far it is" % mural)
	(sheet_node(g, "Book1") as Button).pressed.emit()
	await settle(3)
	for i in range(130, 226):
		var key := sheet_node(g, "Board%d" % (i + 1)) as Button
		expect(key != null and not key.disabled and key.text == str(i - 129) and key.size.x >= 44.0 and key.size.y >= 44.0, "picture %d is open and large enough for a finger" % (i - 129))
	expect(sheet_node(g, "Board136").mark == "done" and sheet_node(g, "Board137").mark == "open", "a done one shows it")
	await _scrolls(g, "Board142")
	g.sheets.open_language()
	await settle(3)
	await _scrolls(g, "Lang_")
	g.sheets.open_menu()
	await settle(3)
	await _scrolls(g, "ReduceMotionToggle")
	g.sheets.open_mural(0, null, true)
	await settle(3)
	expect(sheet_node(g, "Panel1").picture == 286 and sheet_node(g, "Panel2").picture == -1, "a mural shows the panels that are done")
	for i in 12:
		var panel := sheet_node(g, "Panel%d" % (i + 1)) as Button
		expect(panel.size.x >= 44.0 and is_equal_approx(panel.size.x, panel.size.y), "panel %d is square and can be touched (%s)" % [i + 1, panel.size])
	(sheet_node(g, "Panel12") as Button).pressed.emit()
	await settle(2)
	expect(not g.sheets.is_open() and g.board_button.text == "Lighthouse · 12", "the last panel opens at once (%s)" % g.board_button.text)
	var drawn := [0]
	g.easel.draw.connect(func() -> void: drawn[0] += 1)
	g.sheets.open_menu()
	Display.set_high_contrast(true)
	g.sheets.close_all()
	await settle(3)
	expect(drawn[0] > 0, "High contrast reaches the canvas at once")
	Display.set_high_contrast(false)
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(g)
		for size in [Vector2i(375, 667), Vector2i(414, 896), Vector2i(1024, 1366)]:
			root.size = size
			for index in [0, 129, 131, 226, 285, 357]:
				g.open_board(index)
				await settle(5)
				var view: Vector2 = root.get_visible_rect().size
				var easel: Rect2 = g.easel.get_global_rect()
				var canvas := Rect2(g.easel._grid - g.easel._gutter, g.easel._gutter + Vector2(g.easel._shown) * g.easel._cell)
				var tag := "%s%s: board %d" % [size, " large" if large else "", index]
				expect(Rect2(Vector2.ZERO, g.easel.size).grow(0.5).encloses(canvas), "%s: squares and numbers are inside (%s in %s)" % [tag, canvas, g.easel.size])
				expect(g.easel._cell >= g.SMALL_SQUARE, "%s: squares of %.1f" % [tag, g.easel._cell])
				expect(g.easel._px >= 16, "%s: numbers of %d" % [tag, g.easel._px])
				expect(easel.position.x >= 0.0 and easel.end.x <= view.x and g.undo_button.get_global_rect().end.y <= view.y + 0.5 and easel.end.y <= g.status_label.get_global_rect().position.y + 1.0,
					"%s and all keys are on one screen" % tag)
	Display.set_large_text(false)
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
