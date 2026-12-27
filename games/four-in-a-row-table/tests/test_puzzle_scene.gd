extends SceneTree
## Puzzles on the real scene: the table game waits and comes back, a wrong try is refused and
## explained, solving marks and moves on, and closing the game in the middle loses nothing.
const R = preload("res://scripts/rules.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _done(label: String) -> void:
	print("%s: %d checks, %d failures" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func _clean() -> void:
	for p in ["user://four_in_a_row_v1.json", "user://four_in_a_row_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _button(scene: Node, text: String) -> Button:
	for b in scene.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).text == text:
			return b
	return null


func _press(scene: Node, text: String) -> void:
	var b := _button(scene, text)
	expect(b != null and not b.disabled, "the button '%s' is on the screen" % text)
	if b != null:
		b.pressed.emit()
	await _settle()


func _run() -> void:
	_clean()
	root.size = Vector2i(375, 667)
	var s := _fresh()
	await _settle(5)
	s.tap_column(3)
	s.tap_column(2)
	var table := R.key(s.st)
	var marks: Array = s.marks.duplicate()
	expect((s.st["moves"] as Array).size() == 4, "a table game is under way")
	s.menu_btn.pressed.emit()
	await _settle()
	await _press(s, "Puzzles")
	await _press(s, "Play puzzle 1")
	expect(s.mode == "puzzle" and s.title_sub.text == "Puzzle 1 · Win in 2" and not s.sheets.is_open(), "puzzle 1 is on the table")
	expect(s.status.text == "Win in 2 moves. Tap a column.", "the status says the goal: %s" % s.status.text)
	expect(not s.seat_counts[0].visible, "the table score is out of the way")
	expect(not s.can_undo(), "the set-up discs cannot be undone")
	var key := Puzzles.best(s.st, 2)
	var before := R.key(s.st)
	for c in 7:
		if c != key and R.can_drop(s.st, c):
			s.board.buttons[c].pressed.emit()
			var tried: Array = s.board.ghosts
			var after := R.drop(R.drop(s.st, c), tried[1][1])
			expect(tried.size() == 2 and tried[0][1] == c and after["grid"][tried[0][0] * 7 + c] == 1 and after["grid"][tried[1][0] * 7 + tried[1][1]] == 2,
				"the board shows the try and the answer where they would land")
			expect(R.key(s.st) == before and s.status.text.begins_with("No"), "a wrong try is explained and not played: %s" % s.status.text)
	s.hint_btn.pressed.emit()
	expect(s.board.ghosts.is_empty(), "the hint clears the faint discs")
	expect(s.hint_col == key and s.why_text != "" and s.status.text == "Try the lit column.", "the hint shows the winning column")
	s.board.buttons[key].pressed.emit()
	await _settle()
	expect((s.st["moves"] as Array).size() == Puzzles.base_moves(1).size() + 2 and s.status.text == "Win on this move.", "the computer has answered, one move is left: %s" % s.status.text)
	# Close in the middle and come back.
	var middle := R.key(s.st)
	s.queue_free()
	await _settle()
	s = _fresh()
	await _settle(5)
	expect(s.mode == "puzzle" and s.desk.n == 1 and R.key(s.st) == middle and s.can_undo(), "the puzzle resumes in the middle, with undo")
	s.undo_btn.pressed.emit()
	expect(R.key(s.st) == before, "undo goes back to the start of the puzzle")
	for i in 2:
		s.board.buttons[Puzzles.best(s.st, s.desk.left())].pressed.emit()
	await _settle()
	expect(s.st["winner"] == 1 and s.desk.solved.has(1), "the puzzle is solved and marked")
	expect(s.scores == [0, 0] and s.games_played == 0 and s.streak == 0, "puzzles do not count as games against the computer")
	expect(not s.sheets.is_open() and s.key_btn.visible and s.key_btn.text == "Next puzzle", "one tap leads to the next puzzle")
	s.board.buttons[0].pressed.emit()
	expect(s.status.text == "You win with four in a row." or s.note == "Solved. Tap Next puzzle.", "tapping the solved board says what to do")
	# (closing on a half-played puzzle is above; leaving for the table and coming back is below)
	# Close on the solved board.
	s.queue_free()
	await _settle()
	s = _fresh()
	await _settle(5)
	expect(s.mode == "puzzle" and s.st["over"] and s.desk.solved.has(1) and s.key_btn.visible, "a solved board is still there after a restart")
	s.key_btn.pressed.emit()
	await _settle()
	expect(s.desk.n == 2 and not s.st["over"], "Next puzzle opens puzzle 2")
	# Back to the table through the menu.
	s.menu_btn.pressed.emit()
	await _settle()
	await _press(s, "Easy")
	expect(s.mode == "cpu" and R.key(s.st) == table and s.marks == marks, "the table game is back as it was left, undo steps too")
	expect(s.seat_counts[0].visible, "the score is back")
	s.sheets.close_sheets()
	s.desk.open(60)
	s.board.buttons[Puzzles.best(s.st, s.desk.left())].pressed.emit()
	var half := R.key(s.st)
	expect((s.st["moves"] as Array).size() == Puzzles.base_moves(60).size() + 2, "a longer puzzle is half played")
	s.sheets.more.open_puzzles()
	await _press(s, "Play puzzle 60")
	expect(R.key(s.st) == half and s.can_undo(), "the list goes on with the open puzzle instead of starting it again")
	s.desk.leave()
	s.persist()
	s.queue_free()
	await _settle()
	s = _fresh()
	await _settle(5)
	expect(s.mode == "cpu" and R.key(s.st) == table, "the table game was out when the game closed")
	s.desk.open(60)
	expect(R.key(s.st) == half, "the half-played puzzle survives the table game and a restart")
	s.desk.open(61)
	expect(R.key(s.st) == R.key(Puzzles.start(61)), "another puzzle starts at its start")
	s.desk.open(150)
	s.desk.solved[150] = true
	expect(s.desk.next_unsolved() == 2, "after the last puzzle the next unsolved one follows")
	for i in Puzzles.count():
		s.desk.solved[i + 1] = true
	s.desk.next()
	expect(s.desk.n == 1, "with all solved, Next goes round")
	s.new_game()
	expect(s.mode == "cpu" and (s.st["moves"] as Array).size() <= 1, "New game leaves the puzzles")
	s.queue_free()
	await _settle()
	# Damaged puzzle data in a save.
	for bad in ['{"mode":"puzzle"}', '{"mode":"puzzle","puzzle":999,"solved":7,"puzzle_moves":"x"}', '{"mode":"puzzle","puzzle":3,"puzzle_moves":[9,9]}',
			'{"mode":"puzzle","puzzle":3,"puzzle_moves":[0,0,0,0,0,0],"table_mode":4,"game":{"number":2,"moves":[3,"x"]}}']:
		var f := FileAccess.open("user://four_in_a_row_v1.json", FileAccess.WRITE)
		f.store_string('{"version":1,"state":%s}' % bad)
		f.close()
		s = _fresh()
		await _settle(4)
		expect(s.mode == "puzzle" and R.key(s.st) == R.key(Puzzles.start(s.desk.n)), "a damaged save opens a fresh puzzle: %s" % bad)
		s.desk.leave()
		expect(s.mode == "cpu" and not s.st.is_empty(), "and still has a table to go back to")
		s.queue_free()
		await _settle()
	_clean()
	_done("puzzle scene")
