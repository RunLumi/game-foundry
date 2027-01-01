extends "res://tests/base.gd"
## With a finger on the real scene: close up on a large canvas, and how a picture is finished.


func _spot(g: Node, cell: int) -> Vector2:
	return g.easel.global_position + g.easel.square(cell).get_center()


func run() -> void:
	var g := await open_game()
	await _close_up(g)
	await _finish(g)
	await close_game(g)


func _close_up(g: Node) -> void:
	g.open_board(240)
	await settle(26)
	expect(g.easel.close_up and g.easel.is_windowed() and g.closer_button.chosen, "a large canvas on a small phone opens close up")
	expect(g.easel._cell >= g.easel.TOUCH - 0.5, "with squares of %.1f" % g.easel._cell)
	g._restart()
	var view: Rect2 = g.easel.corner_view()
	expect(view.size.x >= 44.0, "the small picture can be touched (%.0f)" % view.size.x)
	await finger(g.easel.global_position + view.end - Vector2(2, 2), 1)
	await finger(g.easel.global_position + view.end - Vector2(2, 2), 0)
	expect(g.easel.window == Vector2i(15, 15) - g.easel._shown and Rules.is_blank(g.state["marks"]), "pulling it looks at the other corner and paints nothing")
	await finger(g.easel.global_position + view.position + Vector2(2, 2), 1)
	await finger(g.easel.global_position + view.position + Vector2(2, 2), 0)
	expect(g.easel.window == Vector2i.ZERO, "and back")
	# A stroke along a whole row: the window follows the finger at its edge.
	await finger(_spot(g, 15), 1)
	var edge: Vector2 = g.easel.global_position + g.easel._grid + Vector2(g.easel._shown.x * g.easel._cell + 9.0, g.easel._cell * 1.5)
	await finger(edge, 2)
	for i in 240:
		if g.easel.window.x == 15 - g.easel._shown.x:
			break
		await create_timer(0.03).timeout
	await finger(edge, 0)
	expect(g.state["marks"].slice(15, 30).count(1) == 15 and g.state["marks"].count(1) == 15, "a stroke past the edge goes on to the end of the row (%d)" % g.state["marks"].count(1))
	expect(g.history.size() >= 1, "as one step")
	g.closer_button.pressed.emit()
	await settle(2)
	expect(not g.easel.is_windowed() and g.close_choice == 0, "the key shows the whole canvas")
	g.open_board(241)
	await settle(26)
	expect(not g.easel.close_up, "and the choice is kept for the next")
	g.closer_button.pressed.emit()
	g._restart()
	for k in 60:
		if g.is_solved():
			break
		g._hint()
		if not g.is_solved() and not g.easel.hint_cells.is_empty():
			var area := Rect2(Vector2.ZERO, g.easel.size)
			expect(g.easel.hint_cells.any(func(c: int) -> bool: return area.encloses(g.easel.square(c)) and g.easel.cells[c].modulate.a > 0.0), "close up, a hint is brought into view")
		g._hint()
	g.close_choice = -1


func _finish(g: Node) -> void:
	g.open_board(200)
	await settle(26)
	solve_by_strokes(g)
	expect(g.is_solved() and g.easel.is_processing() and g.easel.solved, "the colors begin to run")
	await create_timer(g.easel._flood_length() + g.easel.HANG_S + 0.4).timeout
	expect(not g.easel.is_processing() and g.easel._flood == INF, "and come to rest")
	g._undo()
	g.set_reduced_motion(true)
	g._hint()
	g._hint()
	await settle(2)
	expect(g.is_solved() and not g.easel.is_processing(), "with Reduce motion the picture is there at once")
	g.set_reduced_motion(false)
	g.open_board(290)
	await settle(26)
	solve_by_strokes(g)
	expect(g.next_button.text == "See the mural", "a panel leads to its mural")
	g._next()
	await settle(2)
	expect(g.sheets.page == "mural" and sheet_node(g, "Panel5").picture == 290, "where it hangs")
	(sheet_node(g, "NextPanelKey") as Button).pressed.emit()
	expect(int(g.state["level"]) == 291 and not g.sheets.is_open(), "and on to the next panel")
