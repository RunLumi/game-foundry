extends "res://tests/base.gd"
## The real scene: numbers, notes, faults, undo, start again, hints, moving between boards, restart
## of the app, keyboard, and a whole 7x7 board by the Hint key alone.
const Kiln = preload("res://scripts/kiln.gd")


func run() -> void:
	await _first_board()
	await _notes()
	await _faults()
	await _hints()
	await _between_boards()
	await _keyboard()


func _first_board() -> void:
	var g := await open_game()
	expect(say(g) == "Tap a square." and g.next_button.visible == false, "the first line says what to do")
	g.number_keys[0].pressed.emit()
	expect(say(g) == "Tap a square first." and g.state["entries"] == Rules.blank(g.level), "a number without a square asks for one")
	g.kiln.squares[0].pressed.emit()
	expect(say(g).begins_with("The clue 6+: the numbers in this cage add up to 6."), "then what the clue means (%s)" % say(g))
	press(g, 0, int(g.solution[0]))
	expect(say(g).begins_with("No number may repeat"), "then the second rule")
	var cage: int = g.kiln.cage_at(0)
	expect(not g.kiln.is_fired(cage), "half a cage is clay")
	press(g, 4, int(g.solution[4]))
	expect(g.kiln.is_fired(cage), "a cage that makes its clue is fired")
	g._undo()
	expect(not g.kiln.is_fired(cage) and int(g.state["entries"][4]) == 0 and g.kiln.selected == 4, "Undo brings the clay and the chosen square back")
	press(g, 4, int(g.solution[4]))
	press(g, 4, int(g.solution[4]))
	expect(int(g.state["entries"][4]) == 0, "the same number again takes it out")
	solve_by_keys(g)
	await settle(2)
	expect(g.is_solved() and g.next_button.visible and g.next_button.text == "Next" and not g.hint_button.visible, "solved: Next is there")
	expect(Milestones.solved_count() == 1 and Progress.is_done(g.state, 0), "the board counts once")
	press(g, 0, 1)
	expect(g.is_solved(), "a finished board is not changed by a stray tap")
	g._undo()
	g._undo()
	solve_by_keys(g)
	expect(Milestones.solved_count() == 1, "solving it again does not count twice")
	g._next()
	expect(int(g.state["level"]) == 1, "Next opens board 2")
	await close_game(g)


func _notes() -> void:
	var g := await open_game()
	g.open_board(Boards.FIRST[2])
	g.notes_button.pressed.emit()
	expect(g.noting and g.notes_button.on and g.notes_button.accessibility_name == "Notes: on", "Notes says that it is on")
	for d in [2, 5]:
		press(g, 0, d)
	press(g, 1, 2)
	press(g, 7, 2)
	expect(g.state["notes"][0] == 0b10010 and g.state["entries"][0] == 0, "two notes in a square")
	press(g, 0, 5)
	expect(g.state["notes"][0] == 0b10, "a second press takes a note away")
	expect(g.kiln.squares[0].accessibility_name.contains("Notes: 2"), "a screen reader hears them")
	g.notes_button.pressed.emit()
	press(g, 6, 2)
	expect(g.state["notes"][0] == 0 and g.state["notes"][7] == 0 and g.state["notes"][1] == 2, "a number tidies its row and column, nothing else")
	g._undo()
	expect(g.state["notes"][0] == 2 and g.state["notes"][7] == 2 and g.state["entries"][6] == 0, "one Undo brings them all back")
	press(g, 1, 0)
	expect(g.state["notes"][1] == 0, "Erase clears notes")
	expect(say(g).contains("·") or g.level["cages"][g.kiln.cage_at(1)]["cells"].size() == 1, "the chosen cage shows its sets: %s" % say(g))
	g.set_show_sets(false)
	expect(say(g) == "", "switched off, it does not")
	g.set_show_sets(true)
	g._restart()
	expect(g.state["notes"] == Rules.blank(g.level) and not g.can_restart(), "Start again clears notes too")
	g._undo()
	expect(g.state["notes"][0] == 2, "and can be undone")
	await close_game(g)
	g = await open_game()
	expect(int(g.state["level"]) == Boards.FIRST[2] and g.state["notes"][0] == 2, "notes are there after a restart")
	g._restart()
	await close_game(g)


func _faults() -> void:
	var g := await open_game()
	g.open_board(0)
	g._restart()
	Milestones.clear_all()
	press(g, 0, 1)
	press(g, 1, 1)
	expect(say(g) == "The number 1 is twice in one row." and g.kiln._bad.has(0) and g.kiln._bad.has(1), "a repeat in a row is named: %s" % say(g))
	press(g, 1, 0)
	press(g, 4, 1)
	expect(say(g) == "The number 1 is twice in one column.", "and in a column")
	expect(not g.kiln.is_fired(g.kiln.cage_at(0)), "a cage with a repeat is never fired")
	press(g, 4, 3)
	expect(say(g) == "These numbers do not make 6+.", "and a wrong sum: %s" % say(g))
	await close_game(g)


func _hints() -> void:
	var g := await open_game()
	for index in [0, 129, 130, 229, 300, 379, 479]:
		g.open_board(index)
		g._restart()
		var before: Array = g.state["entries"].duplicate()
		g.hint_button.pressed.emit()
		expect(g.state["entries"] == before and not g.kiln.hint_cells.is_empty() and g.why_text() != "", "board %d: the first press only talks" % index)
		var presses := 1
		while not g.is_solved() and presses < 600:
			var step: int = g._thought
			var total: int = g._thoughts.size()
			var had: int = g.state["entries"].count(0)
			g.hint_button.pressed.emit()
			presses += 1
			if step >= 0 and step == total - 1:
				expect(g.state["entries"].count(0) == had - 1, "board %d: after the last thought one number goes in" % index)
			elif step >= 0:
				expect(g.state["entries"].count(0) == had, "board %d: a thought changes nothing" % index)
		expect(g.is_solved() and g.state["entries"] == g.solution, "board %d: Hint alone finishes it (%d presses)" % [index, presses])
		expect(say(g).contains("hint"), "board %d: the page says so" % index)
	# a wrong number is shown, then taken out, uncounted
	g.open_board(131)
	g._restart()
	var wrong := 1 if int(g.solution[3]) != 1 else 2
	press(g, 3, wrong)
	g._hint()
	expect(g.kiln.hint_cells == [3] and int(g.state["entries"][3]) == wrong, "a wrong number is shown")
	g._hint()
	expect(int(g.state["entries"][3]) == 0 and HintLog.used("131") == 0, "and taken out by the second press")
	g._hint()
	g.kiln.squares[5].pressed.emit()
	expect(g.kiln.hint_cells.is_empty() and g._thought == -1, "choosing a square puts the hint away")
	expect(g.why_text() != "", "but the reason stays in the ? sheet")
	g._hint()
	expect(g.kiln.squares[g.kiln.hint_cells[0]].accessibility_name.contains("The hint means this square"), "a screen reader finds the square")
	# the number of hints is that of this round
	g.open_board(1)
	while g.state["entries"] == Rules.blank(g.level):
		g._hint()
	g._restart()
	expect(HintLog.used("1") == 0, "Start again begins without hints")
	g._undo()
	expect(HintLog.used("1") == 1, "Undo brings the count back too")
	g._restart()
	solve_by_keys(g)
	expect(not say(g).contains("hint"), "a round without hints says none: %s" % say(g))
	expect(g.kiln.squares[0].accessibility_name.contains("Glazed"), "a glazed cage is said")
	await close_game(g)


func _between_boards() -> void:
	clean()
	var g := await open_game()
	g.open_board(400)
	press(g, 10, 3)
	g.open_board(200)
	expect(g.state["kept"].has("400") and Progress.is_begun(g.state, 400), "an unfinished board is kept")
	g.open_board(400)
	expect(int(g.state["entries"][10]) == 3 and not g.state["kept"].has("400"), "and comes back")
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
	g.kiln.squares[0].grab_focus()
	await _key(KEY_RIGHT)
	expect(g.get_viewport().gui_get_focus_owner() == g.kiln.squares[1], "arrow keys walk over the board")
	await _key(KEY_3)
	expect(int(g.state["entries"][1]) == 3, "a digit goes into the square in focus")
	await _key(KEY_BACKSPACE)
	expect(int(g.state["entries"][1]) == 0, "Backspace empties it")
	await _key(KEY_7)
	expect(int(g.state["entries"][1]) == 0, "7 means nothing on a 4x4 board")
	await _key(KEY_Z)
	expect(int(g.state["entries"][1]) == 3, "Z takes the last step back")
	await close_game(g)
