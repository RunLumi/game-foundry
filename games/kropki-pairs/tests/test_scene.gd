extends "res://tests/base.gd"
## The real scene: tapping, pulling, knots, faults, undo, start again, hints, moving between boards,
## restart of the app, keyboard, and whole boards by the Hint key alone.


func run() -> void:
	await _first_board()
	await _pulling()
	await _knots()
	await _faults()
	await _hints()
	await _between_boards()
	await _keyboard()


func _first_board() -> void:
	var g := await open_game()
	expect(say(g) == "Tap a bead." and not g.next_button.visible, "the first line says what to do")
	var pair := loose_pair(g)
	tap(g, pair[0])
	expect(g.board.selected == pair[0] and say(g).begins_with("Now tap another bead"), "then what comes next (%s)" % say(g))
	tap(g, pair[0])
	expect(g.board.selected == -1, "a second tap puts the bead down")
	tap(g, pair[0])
	var before: Array = g.state["entries"].duplicate()
	tap(g, pair[1])
	expect(g.state["entries"][pair[0]] == before[pair[1]] and g.state["entries"][pair[1]] == before[pair[0]] and g.state["moves"] == 1, "two beads of a row swap")
	expect(g.board.selected == -1 and say(g).begins_with("A white pearl joins"), "and the page teaches the pearls (%s)" % say(g))
	tap(g, pair[0])
	tap(g, (pair[0] + 4) % 16)
	expect(g.state["moves"] == 1 and g.board.selected == (pair[0] + 4) % 16, "a tap in another row takes up that bead")
	g._undo()
	expect(g.state["entries"] == before and g.state["moves"] == 0, "Undo brings beads and count back")
	solve_by_taps(g)
	await settle(2)
	expect(g.is_solved() and g.next_button.visible and g.next_button.text == "Next" and not g.hint_button.visible, "solved: Next is there")
	var least := Rules.fewest(g.level, g.level["start"], g.solution)
	expect(say(g) == "Every bead is clear.\nSwaps: %d. Shortest way: %d." % [least, least], "the swaps are told: %s" % say(g))
	expect(Milestones.solved_count() == 1 and Progress.is_done(g.state, 0), "the board counts once")
	tap(g, pair[0])
	expect(g.board.selected == -1, "a finished board takes no stray tap")
	g._undo()
	g._undo()
	solve_by_taps(g)
	expect(Milestones.solved_count() == 1, "solving it again does not count twice")
	g._next()
	expect(int(g.state["level"]) == 1, "Next opens board 2")
	await close_game(g)


func _finger(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e, true)


## Real events through the viewport, as a finger makes them.
func _pulling() -> void:
	clean()
	var g := await open_game(Vector2i(414, 896))
	g.open_board(210)
	await create_timer(0.5).timeout  # the board has slid in
	var n: int = g.level["size"]
	var row := 0
	while range(row * n, row * n + n).any(g.board.is_tied):
		row += 1
	var middle := func(cell: int) -> Vector2: return g.board.get_global_transform_with_canvas() * g.board.rect_of(cell).get_center()
	var from: int = row * n + 1
	var before: Array = g.state["entries"].duplicate()
	_finger(middle.call(from), true)
	for k in 5:
		_move(middle.call(from).lerp(middle.call(from + 2), (k + 1) / 5.0))
	expect(g.board._pulling and g.board.target() == from + 2, "a pulled bead hangs over the place under the finger")
	_finger(middle.call(from + 2), false)
	await settle(2)
	expect(g.state["entries"][from + 2] == before[from] and g.state["entries"][from] == before[from + 2] and g.state["moves"] == 1, "let go, the two have swapped")
	expect(g.board.selected == -1 and not g.board._pulling, "and nothing stays chosen")
	before = g.state["entries"].duplicate()
	_finger(middle.call(from), true)
	_move(middle.call(from) + Vector2(20, 0))
	_finger(middle.call(from) + Vector2(20, 0), false)
	await settle(2)
	expect(g.state["entries"] == before and g.board.selected == from, "an unsteady tap is a tap")
	_finger(middle.call(from + 1), true)
	_move(middle.call(from + 1) + Vector2(25, 0))
	_finger(middle.call(from + 1) + Vector2(25, 0), false)
	await settle(2)
	expect(g.state["entries"][from] == before[from + 1] and g.state["moves"] == 2 and g.board.selected == -1, "also the second one: the two swap")
	g._undo()
	g.board.selected = -1
	g._refresh()
	_finger(middle.call(from), true)
	_finger(middle.call(from), false)
	await settle(2)
	expect(g.board.selected == from and g.board.places[from].button_pressed, "a steady one too, and a screen reader knows the chosen bead")
	g.board.selected = from + 1
	g._tie()
	_finger(middle.call(from), true)
	_move(middle.call(from + 1))
	_finger(middle.call(from + 1), false)
	await settle(2)
	expect(say(g).begins_with("A knot") and g.state["moves"] == 1, "a tied bead says why it does not swap: %s" % say(g))
	g._undo()
	_finger(middle.call(from), true)
	for k in 5:
		_move(middle.call(from) + Vector2(-400 * k, 0))
	expect(g.board.target() == row * n, "a bead never leaves its string")
	_finger(Vector2(2, 2), false)
	await settle(2)
	expect(g.state["moves"] == 2, "let go far outside, it drops at the end")
	await close_game(g)


func _knots() -> void:
	clean()
	var g := await open_game()
	g.open_board(Boards.FIRST[2])
	g._tie()
	expect(say(g) == "Tap a bead first.", "a knot needs a bead")
	var pair := loose_pair(g)
	tap(g, pair[0])
	g.knot_button.pressed.emit()
	expect(g.state["knots"][pair[0]] == 1 and g.board.is_tied(pair[0]), "the bead is tied")
	expect(g.board.places[pair[0]].accessibility_name.contains("A knot"), "a screen reader hears it")
	tap(g, pair[1])
	tap(g, pair[0])
	expect(g.state["moves"] == 0 and g.board.selected == pair[0], "a tied bead does not swap, it is taken up alone")
	expect(g.knot_button.on and g.knot_button.accessibility_name == "Untie", "and the key offers to untie")
	g._undo()
	expect(not g.state["knots"].has(1) and g.board.selected == pair[0], "Undo unties, the bead is still chosen")
	g._tie()
	var silver: int = g.level["tied"].keys()[0]
	g.board.selected = silver
	g._tie()
	expect(say(g).begins_with("This bead has silver ends."), "silver ends stay: %s" % say(g))
	g.swap(silver, silver - 1 if silver % 6 else silver + 1)
	expect(g.state["moves"] == 0, "and do not move")
	await close_game(g)
	g = await open_game()
	expect(int(g.state["level"]) == Boards.FIRST[2] and g.state["knots"][pair[0]] == 1, "knots are there after a restart")
	g._restart()
	expect(not g.can_restart(), "Start again unties")
	g._undo()
	expect(g.state["knots"][pair[0]] == 1, "and can be undone")
	await close_game(g)


func _faults() -> void:
	clean()
	var g := await open_game()
	g.open_board(300)
	var seen := {}
	for cell in g.solution.size():
		g.board.selected = cell
		g._refresh()
		var line := say(g)
		expect((line == "") == g.board.is_lit(cell), "place %d: the page speaks when something is wrong (%s)" % [cell, line])
		for start in ["white pearl", "black pearl", "need a pearl", "twice"]:
			if line.contains(start):
				seen[start] = true
	expect(seen.size() >= 3, "each fault has its words: %s" % str(seen.keys()))
	await close_game(g)


func _hints() -> void:
	clean()
	var g := await open_game()
	for index in [0, 59, 60, 199, 300, 349, 449]:
		g.open_board(index)
		g._restart()
		var before: Array = g.state["entries"].duplicate()
		g.hint_button.pressed.emit()
		expect(g.state["entries"] == before and not g.state["knots"].has(1) and not g.board.hint_cells.is_empty() and g.why_text() != "", "board %d: the first press only talks" % index)
		var presses := 1
		while not g.is_solved() and presses < 900:
			var step: int = g._thought
			var total: int = g._thoughts.size()
			var had: int = g.state["knots"].count(1)
			g.hint_button.pressed.emit()
			presses += 1
			if step >= 0:
				expect(g.state["knots"].count(1) == had + (1 if step == total - 1 else 0), "board %d: only the last press ties a bead" % index)
		expect(g.is_solved() and g.state["entries"] == g.solution, "board %d: Hint alone finishes it (%d presses)" % [index, presses])
		expect(g._solved_line().contains("hint"), "board %d: the page says so" % index)
	# a knot in a wrong place is shown, then untied, uncounted
	g.open_board(131)
	g._restart()
	var wrong: int = range(25).filter(func(c: int) -> bool: return g.state["entries"][c] != g.solution[c])[0]
	tap(g, wrong)
	g._tie()
	g._hint()
	expect(g.board.hint_cells == [wrong] and say(g).begins_with("This bead cannot stay"), "a wrong knot is shown")
	g._hint()
	expect(g.state["knots"][wrong] == 0 and HintLog.used("131") == 0, "and untied by the second press")
	g._hint()
	tap(g, 5)
	expect(g.board.hint_cells.is_empty() and g._thought == -1 and g.why_text() != "", "choosing a bead puts the hint away, the reason stays in the ? sheet")
	g._hint()
	expect(g.board.places[g.board.hint_cells[0]].accessibility_name.contains("The hint means this place"), "a screen reader finds the place")
	g.open_board(1)
	while not g.can_restart():
		g._hint()
	g._restart()
	expect(HintLog.used("1") == 0, "Start again begins without hints")
	g._undo()
	expect(HintLog.used("1") == 1, "Undo brings the count back too")
	g._restart()
	solve_by_taps(g)
	expect(not say(g).contains("hint"), "a round without hints says none: %s" % say(g))
	expect(g.board.places[0].accessibility_name.contains("Clear"), "a clear bead is said")
	await close_game(g)


func _between_boards() -> void:
	clean()
	var g := await open_game()
	g.open_board(400)
	var pair := loose_pair(g)
	g.swap(pair[0], pair[1])
	var entries: Array = g.state["entries"].duplicate()
	g.open_board(200)
	expect(g.state["kept"].has("400") and Progress.is_begun(g.state, 400) and not Progress.is_begun(g.state, 200), "an unfinished board is kept")
	g.open_board(400)
	expect(g.state["entries"] == entries and g.state["moves"] == 1 and not g.state["kept"].has("400"), "and comes back")
	expect(g.history.size() == 1, "with its steps back")
	var ten: Array = g._ten_marks(400)
	expect(ten.size() == 10 and ten[0] == "here_begun", "the row of ten shows it (%s)" % str(ten))
	await close_game(g)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
	await settle(2)


func _keyboard() -> void:
	clean()
	var g := await open_game()
	g.open_board(70)
	await settle(2)
	var pair := loose_pair(g)
	var before: Array = g.state["entries"].duplicate()
	g.board.places[pair[0]].grab_focus()
	await _key(KEY_ENTER)
	expect(g.board.selected == pair[0], "Enter takes up the bead in focus")
	for i in pair[1] - pair[0]:
		await _key(KEY_RIGHT)
	expect(g.get_viewport().gui_get_focus_owner() == g.board.places[pair[1]], "arrow keys walk over the board")
	await _key(KEY_ENTER)
	expect(g.state["entries"][pair[0]] == before[pair[1]] and g.state["moves"] == 1, "Enter again swaps the two")
	await _key(KEY_K)
	expect(g.state["knots"][pair[1]] == 1, "K ties the bead in focus")
	await _key(KEY_Z)
	await _key(KEY_Z)
	expect(g.state["entries"] == before and not g.state["knots"].has(1), "Z takes steps back")
	await close_game(g)
