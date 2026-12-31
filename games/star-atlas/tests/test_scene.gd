extends "res://tests/base.gd"
## Playing on the real scene: the first board and its pointer, taps, strokes, clashes, Undo, small
## crosses, solving, moving between boards, restarting the app.


func run() -> void:
	var g := await open_game()
	await _first_board(g)
	_clashes(g)
	_undo(g)
	await _stroke(g)
	_auto_cross(g)
	await _moving(g)


func _first_board(g: Node) -> void:
	expect(int(g.state["level"]) == 0 and g.cells.size() == 25, "a new player is on board 1 at once")
	expect(not g.sheets.is_open() and not g.next_button.visible, "with nothing in the way")
	expect(g.plate.coach_cell in g.solution and say(g) == "Tap a square.", "a pointer rests on a square of the solution")
	var first: int = g.plate.coach_cell
	g.cells[first].pressed.emit()
	expect(int(g.state["entries"][first]) == Rules.CROSS and say(g).begins_with("A cross means"), "the first tap makes a cross and says what it is")
	g.cells[first].pressed.emit()
	expect(int(g.state["entries"][first]) == Rules.QUEEN and say(g).begins_with("One queen in every row"), "the second tap brings the queen and the first rule")
	expect(g.plate.coach_cell == -1, "the pointer leaves")
	g._set_entry(g.solution[1], 1)
	expect(say(g).begins_with("Queens never touch"), "the second queen brings the second rule")
	g._set_entry(g.solution[2], 1)
	expect(say(g).begins_with("Draw a finger"), "the third brings the stroke")
	g.cells[first].pressed.emit()
	expect(int(g.state["entries"][first]) == 0, "a third tap clears the square")
	solve_by_taps(g)
	await settle(2)
	expect(g.is_solved() and g.next_button.visible and not g.hint_button.visible, "a solved board offers Next")
	expect(g.progress_label.text == "Every queen is in place", "and says so")
	expect(g.plate.solved, "night falls on the board")
	expect(Progress.is_done(g.state, 0) and Milestones.solved_count() == 1, "it counts once")
	g.cells[g.solution[2]].pressed.emit()
	expect(g.is_solved(), "a tap does not break a finished board")
	var rounds: int = g._review.completions()
	g._undo()
	expect(not g.is_solved() and not g.plate.solved and g.hint_button.visible, "Undo brings the day back")
	solve_by_taps(g)
	expect(Milestones.solved_count() == 1 and g._review.completions() == rounds, "solving it again counts no second time")
	g._next()
	await settle(2)
	expect(int(g.state["level"]) == 1 and say(g) == "", "Next opens board 2, without lessons")


func _clashes(g: Node) -> void:
	g.open_board(0)
	var n := int(g.level["size"])
	var cases := {"row": "Two queens stand in the same row.", "column": "Two queens stand in the same column.",
		"region": "Two queens stand on the same color.", "touch": "Two queens touch."}
	for a in n * n:
		for b in range(a + 1, n * n):
			var kind := Rules.clash_kind(g.level, a, b)
			if not cases.has(kind):
				continue
			g._restart()
			g._set_entry(a, 1)
			g._set_entry(b, 1)
			expect(say(g) == cases[kind], "a clash of kind %s is said in one line" % kind)
			expect(g.plate._clashes.size() == 1 and g.cells[a].accessibility_name.contains("clashes"), "and drawn, and heard")
			cases.erase(kind)
	expect(cases.is_empty(), "all four kinds were tried")
	g._restart()


func _undo(g: Node) -> void:
	var before: Array = g.state["entries"].duplicate()
	g._tap(3)
	g._tap(3)
	g._restart()
	expect(g.state["entries"] == Rules.blank(g.level), "Start again empties the board")
	g._undo()
	expect(int(g.state["entries"][3]) == Rules.QUEEN, "Undo takes back even that")
	g._undo()
	g._undo()
	expect(g.state["entries"] == before, "and every tap before it")


func _mouse(g: Node, at: Vector2, pressed: int) -> void:
	var event: InputEventMouse
	if pressed == 2:
		event = InputEventMouseMotion.new()
		event.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed == 1
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed == 1 else 0
	event.position = at
	event.global_position = at
	root.push_input(event, true)
	await settle(1)


func _spot(g: Node, index: int) -> Vector2:
	return g.plate.global_position + g.plate.square_rect(index).get_center()


## Real pointer events through the viewport, as a finger makes them.
func _stroke(g: Node) -> void:
	g.open_board(110)
	await settle(30)
	var n := int(g.level["size"])
	var steps: int = g.history.size()
	await _mouse(g, _spot(g, 0), 1)
	await _mouse(g, _spot(g, 0) + Vector2(3, 2), 2)
	await _mouse(g, _spot(g, 0), 0)
	await settle(2)
	expect(int(g.state["entries"][0]) == Rules.CROSS and g.history.size() == steps + 1, "a tap that trembles is a tap")
	g._undo()
	await _mouse(g, _spot(g, 0), 1)
	await _mouse(g, _spot(g, 1), 2)
	await _mouse(g, _spot(g, n - 1), 2)  # a quick finger: the squares between must not be missed
	await _mouse(g, _spot(g, n - 1), 0)
	await settle(2)
	expect(range(n).all(func(i: int) -> bool: return int(g.state["entries"][i]) == Rules.CROSS), "a stroke crosses out the whole row (%s)" % str(g.state["entries"].slice(0, n)))
	expect(g.history.size() == steps + 1, "a stroke is one step for Undo")
	expect(Progress.load_saved()["entries"] == g.state["entries"], "a stroke is saved")
	g._set_entry(n, 1)
	await _mouse(g, _spot(g, 0), 1)
	await _mouse(g, _spot(g, n), 2)
	await _mouse(g, _spot(g, n * 2), 2)
	await _mouse(g, _spot(g, n * 2), 0)
	await settle(2)
	expect(int(g.state["entries"][0]) == 0 and int(g.state["entries"][n]) == Rules.QUEEN and int(g.state["entries"][n * 2]) == 0, "from a cross a stroke wipes crosses and leaves queens")
	g._undo()
	expect(int(g.state["entries"][0]) == Rules.CROSS, "Undo brings the wiped crosses back")
	await _mouse(g, _spot(g, n * 2 + 1), 1)
	await _mouse(g, _spot(g, n * 2 + 2), 2)
	await _mouse(g, Vector2(5, 5), 2)
	await _mouse(g, Vector2(5, 5), 0)
	await settle(2)
	expect(g._stroke.is_empty() and not g.plate._stroking, "a finger that leaves the board ends its stroke")
	g._restart()
	await _mouse(g, _spot(g, 3), 1)
	await _mouse(g, _spot(g, 4), 2)
	g._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	expect(int(Progress.load_saved()["entries"][4]) == Rules.CROSS, "a stroke is saved when the app is put away under the finger")
	await _mouse(g, _spot(g, 4), 0)
	g._restart()


func _auto_cross(g: Node) -> void:
	g.set_auto_cross(true)
	g._set_entry(0, 1)
	expect(g.plate._out.has(1) and int(g.state["entries"][1]) == 0, "small crosses are shown, not written")
	g._tap(1)
	expect(int(g.state["entries"][1]) == Rules.QUEEN, "on a small cross the first tap brings the queen")
	g._undo()
	g._undo()
	expect(g.plate._out.is_empty(), "without the queen they are gone")
	g.set_auto_cross(false)
	g._set_entry(0, 1)
	expect(g.plate._out.is_empty(), "switched off, none are shown")
	g._restart()


func _moving(g: Node) -> void:
	for index in [499, 0, 250]:
		g.open_board(index)
		expect(int(g.state["level"]) == index, "board %d opens although nothing before it is done" % index)
	g._tap(7)
	g.open_board(251)
	expect(g.mark_of(250) == "begun" and g.mark_of(251) == "here_open", "the row of stars shows what was begun")
	g.open_board(250)
	expect(int(g.state["entries"][7]) == Rules.CROSS, "its mark is still there")
	g._restart()
	g.open_board(251)
	g.open_board(250)
	g._undo()
	expect(int(g.state["entries"][7]) == Rules.CROSS, "and Undo still takes back Start again after a look at another board")
	g._tap(7)
	var entries: Array = g.state["entries"].duplicate()
	var steps: int = g.history.size()
	g.open_board(250)
	expect(g.history.size() == steps, "choosing the present board keeps Undo")
	await close_game(g)
	var again := await open_game()
	expect(int(again.state["level"]) == 250 and again.state["entries"] == entries, "after a restart everything is as it was")
	again.set_auto_cross(true)
	await close_game(again)
	again = await open_game()
	expect(again.auto_cross, "the switch is remembered")
	# The last open board of a book leads to the books.
	for i in range(200, 300):
		if i != 250:
			Milestones.record(str(i), Boards.COUNT)
	again._restart()
	solve_by_taps(again)
	expect(again.next_button.text == "Books", "a finished book leads to the books")
	again._next()
	expect(again.sheets.page == "books", "and opens them")
	await close_game(again)
