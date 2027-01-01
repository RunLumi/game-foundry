extends "res://tests/base.gd"
## Playing on the real scene with a finger: the first board, every size on both phones, notes, Undo,
## moving between boards, restarting the app.


func _spot(g: Node, cell: int) -> Vector2:
	return g.easel.global_position + g.easel.square(cell).get_center()


func _paint(g: Node, from: int, to: int, off: Vector2 = Vector2.ZERO) -> void:
	await finger(_spot(g, from) + off, 1)
	if from != to:
		await finger((_spot(g, from) + _spot(g, to)) * 0.5 + off, 2)
		await finger(_spot(g, to) + off, 2)
	await finger(_spot(g, to) + off, 0)


func run() -> void:
	var g := await open_game()
	await _first_board(g)
	await _every_size(g)
	await _notes(g)
	await _moving(g)


func _first_board(g: Node) -> void:
	expect(int(g.state["level"]) == 0 and g.easel.cells.size() == 25, "a new player is at the first board at once")
	expect(not g.sheets.is_open() and not g.next_button.visible and g.easel.coach_row == 1, "a pointer shows the row of five")
	expect(say(g).begins_with("The 5 means"), "and one sentence says what the 5 means")
	await _paint(g, 5, 9)
	expect(g.state["marks"].count(1) == 5 and say(g).begins_with("Good."), "one stroke paints it")
	expect(g.easel.coach_row == -1 and Progress.load_saved()["marks"] == g.state["marks"], "the pointer leaves, the stroke is saved")
	expect(g.history.size() == 1, "a stroke is one step")
	for way in stretches(g.board):
		if way != [5, 9]:
			await _paint(g, way[0], way[1])
	expect(g.is_solved() and g.next_button.visible and not g.hint_button.visible and say(g).begins_with("The picture is done."), "all lines: the board offers Next")
	expect(Progress.is_done(g.state, 0) and Milestones.solved_count() == 1, "it counts once")
	await finger(_spot(g, 7), 1)
	await finger(_spot(g, 7), 0)
	expect(g.is_solved(), "a finger does not spoil a finished picture")
	var rounds: int = g._review.completions()
	g._undo()
	expect(not g.is_solved() and g.hint_button.visible and not g.easel.solved, "Undo opens it again")
	g._hint()
	g._hint()
	expect(g.is_solved() and g._review.completions() == rounds, "finishing it again is no second round")
	g._next()
	await settle(24)
	expect(int(g.state["level"]) == 130 and say(g) == "", "Next goes to the pictures, without words")


## Strokes a quarter of a square off the middle.
func _every_size(g: Node) -> void:
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		for index in [0, 129, 131, 225, 226, 285, 290, 357]:
			g.open_board(index)
			g.close_choice = 0
			await settle(26)
			g._settle_close_up()
			g._restart()
			for way in stretches(g.board):
				await _paint(g, way[0], way[1], Vector2(0.25, -0.25) * g.easel._cell)
			expect(g.is_solved(), "%s: board %d is done by finger" % [size, index])
			var canvas := Rect2(g.easel._grid - g.easel._gutter, g.easel._gutter + Vector2(g.easel._shown) * g.easel._cell)
			expect(Rect2(Vector2.ZERO, g.easel.size).grow(1.0).encloses(canvas), "%s: board %d: squares and numbers are inside (%s in %s)" % [size, index, canvas, g.easel.size])
	g.close_choice = -1
	root.size = Vector2i(375, 667)


func _notes(g: Node) -> void:
	g.open_board(150)
	await settle(26)
	g._restart()
	g.history.clear()
	g.note_button.pressed.emit()
	expect(g.tool == Rules.MARK and g.note_button.chosen and not g.brush_button.chosen, "the cross is chosen")
	await _paint(g, 0, 3)
	expect(g.state["marks"].slice(0, 4) == [2, 2, 2, 2] and g.state["marks"].count(1) == 0, "it notes squares")
	g.brush_button.pressed.emit()
	await _paint(g, 0, 40)
	expect(g.state["marks"][0] == 1 and g.state["marks"][10] == 0, "a stroke that begins on a note changes only notes")
	await finger(_spot(g, 50), 1)
	await finger(_spot(g, 55), 2)
	expect(say(g) == "6", "while painting, the line counts the squares (%s)" % say(g))
	await finger(_spot(g, 52), 2)
	expect(g.state["marks"].slice(50, 60).count(1) == 3, "sliding back gives squares back")
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(Progress.load_saved()["marks"] == g.state["marks"] and g._stroke.is_empty(), "a stroke is saved when the app is put away under the finger")
	await finger(_spot(g, 52), 0)
	var now: Array = g.state["marks"]
	for i in 3:
		g._undo()
	expect(Rules.is_blank(g.state["marks"]) and g.undo_button.disabled, "three steps, three times Undo")
	g._replace(now)
	await finger(_spot(g, 20), 1)
	await finger(_spot(g, 24), 2)
	g.set_tool(Rules.MARK)
	await finger(_spot(g, 23), 2)
	await finger(_spot(g, 23), 0)
	expect(g.state["marks"].slice(20, 25) == [1, 1, 1, 1, 1], "choosing the other tool ends the stroke and keeps it")
	g.set_tool(Rules.PAINT)
	g._undo()
	await finger(_spot(g, 20), 1)
	await finger(_spot(g, 24), 2)
	g.easel.cells[90].pressed.emit()
	await finger(_spot(g, 24), 0)
	g._undo()
	g._undo()
	expect(g.state["marks"] == now, "a key pressed while a finger paints is a step of its own")
	g._restart()
	g._undo()
	expect(g.state["marks"] == now, "Start again can be undone")
	g.easel.cells[70].pressed.emit()
	expect(g.state["marks"][70] == 1, "the keyboard paints as a tap does")
	expect(g.easel.cells[70].accessibility_name.begins_with("Painted. Row 8, column 1. Numbers of the row: "), "a screen reader says what, where and the numbers (%s)" % g.easel.cells[70].accessibility_name)


func _moving(g: Node) -> void:
	for index in [357, 1, 170]:
		g.open_board(index)
		expect(int(g.state["level"]) == index, "board %d opens although nothing before it is done" % index)
	g._restart()
	stroke(g, 0, 4)
	var marks: Array = g.state["marks"]
	g.open_board(171)
	expect(g.mark_of(170) == "begun" and g.mark_of(171) == "here_open", "the shelf knows what was begun")
	g.open_board(170)
	expect(g.state["marks"] == marks, "its squares are still there")
	g._restart()
	g.open_board(171)
	g.open_board(170)
	g._undo()
	expect(g.state["marks"] == marks, "Undo takes back Start again after a look at another board")
	await close_game(g)
	var again := await open_game()
	expect(int(again.state["level"]) == 170 and again.state["marks"] == marks, "after a restart everything is as it was")
	for i in range(130, 226):
		if i != 170:
			Milestones.record(str(i), Boards.COUNT)
	solve_by_strokes(again)
	expect(again.next_button.text == "Books", "a finished shelf leads to the books")
	again._next()
	expect(again.sheets.page == "pictures", "and opens them")
	await close_game(again)
