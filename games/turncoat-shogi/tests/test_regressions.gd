extends SceneTree
## Faults found by review before the first release, each as a player meets it.
## Prints checks=N failures=M.

const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Problems = preload("res://scripts/problems.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var app: Node


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _fresh(change: Dictionary = {}) -> void:
	if app != null:
		root.remove_child(app)
		app.free()
	var d := Save.defaults()
	d.merge(change, true)
	Save.write(d)
	Display.clear_saved()
	root.size = Vector2i(375, 667)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(4)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	await _two_players_drop()
	await _menu_from_a_knot()
	await _drags()
	await _mate_marks()
	await _long_sentences()
	await _result_survives_a_new_look()
	await _messages()
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _put(st: Dictionary) -> void:
	app.st = st
	app.clear_marks()
	app.render()


func _kings(turn: int, mine: Array, theirs: Array, extra: Dictionary = {}) -> Dictionary:
	var b := []
	b.resize(25)
	b.fill(0)
	b[22] = 8
	b[2] = 8 | 16
	for p in extra:
		b[p] = extra[p]
	return R.from_position(5, b, mine, theirs, turn)


## Charcoal can put a taken piece back, and nobody can lift from the other pocket.
func _two_players_drop() -> void:
	await _fresh({"mode": "game", "two": true})
	_put(_kings(1, [0, 0, 0, 0, 1, 0, 0, 0], [0, 0, 0, 0, 1, 0, 0, 0]))
	app.my_pocket.picked.emit(4)
	expect(app.sel == -1 and app.warn != "", "Camel's pocket is not Charcoal's")
	app.their_pocket.picked.emit(4)
	expect(app.sel == 85 and not app.targets.is_empty(), "Charcoal lifts a silver from the pocket")
	app.tap_point(12)
	expect(int(app.st["board"][12]) == 4 | 16, "and puts it on the board")


## Choosing what is already chosen, from a knot, starts or resumes that game.
func _menu_from_a_knot() -> void:
	await _fresh()
	expect(app.in_position(), "the first launch is a knot")
	app.set_up({"level": "gentle", "two": false}, false, "Level_gentle")
	expect(not app.in_position(), "Mabel in the menu starts a game with Mabel")
	app.tap_point(R.from_of(R.legal_moves(app.st)[0]))
	app.tap_point(app.targets[0])
	if not app.pending_turn.is_empty():
		app.choose_turn(false)
	var log: Array = app.data["log"].duplicate()
	app.open_position(3)
	app.set_up({"small": true}, false, "Table_small")
	expect(not app.in_position() and not log.is_empty() and app.data["log"] == log, "and goes back to one in progress")


func _mouse(pos: Vector2, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = pressed
	e.position = pos
	app.board._gui_input(e)


func _drag(from: Vector2, to: Vector2) -> void:
	_mouse(from, true)
	for f in [0.3, 0.7, 1.0]:
		var m := InputEventMouseMotion.new()
		m.position = from.lerp(to, f)
		app.board._gui_input(m)
	_mouse(to, false)


## A drag ends on the board or not at all, and only the mover's own coats can be dragged.
func _drags() -> void:
	await _fresh({"mode": "game", "two": true})
	_put(_kings(0, [0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0], {10: 7}))
	var b = app.board
	_drag(b.at(10), b.at(14) + Vector2(400, 0))
	expect((app.st["log"] as Array).is_empty() and app.sel == -1, "a drag let go off the board moves nothing")
	app.tap_point(10)
	_drag(b.at(2), b.at(13))
	expect((app.st["log"] as Array).is_empty(), "dragging their king does not move your rook")
	app.clear_marks()
	_drag(b.at(10), b.at(13))
	expect((app.st["log"] as Array).size() == 1 and int(app.st["board"][13]) == 7, "a drag to a square moves there")


## Lines and crosses are for squares that a piece covers; nothing is drawn off the board.
func _mate_marks() -> void:
	await _fresh()
	app.pick_pocket(5)
	app.tap_point(7)
	expect(app.position_solved, "the first knot is solved by two taps")
	var source := FileAccess.get_file_as_string("res://scripts/board_art.gd")
	expect(source.contains('if r["kind"] != "covered":'), "only covered squares are marked")
	for r in app.reasons:
		if r["kind"] == "covered":
			expect(int(r["p"]) >= 0 and not (r["by"] as Array).is_empty(), "a marked square is on the board and says who covers it")


## The longest sentences fit their lines, also in Larger text.
func _long_sentences() -> void:
	await _fresh()
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(app)
		for text in ["Checkmate in one move. Only a piece from your pocket does it.", "Turned over bishop: any distance diagonally, and one step straight.",
				"A pawn may not be put down to give checkmate at once.", "This is the move that works here. Play it and see how they answer."]:
			app.warn = text
			app.render()
			await _frames(3)
			var l: Label = app.sentence
			expect(l.get_visible_line_count() >= l.get_line_count(), "fits (larger %s): %s" % [large, text])
			expect(l.get_theme_font_size("font_size") >= 16, "and is at least 16 px")
	Display.set_large_text(false)


## Changing the look while the mate lines are drawn does not lose the result.
func _result_survives_a_new_look() -> void:
	await _fresh({"mode": "game", "two": true})
	app.instant = false
	_put(_kings(0, [0, 0, 0, 0, 0, 1, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0], {12: 1}))
	app.pick_pocket(5, 0)
	app.tap_point(7)
	expect(app.over() and app.ending.running(), "mate, and its lines are being drawn")
	app.rebuild()
	app.instant = true
	for i in 90:
		await process_frame
		if app.sheet_layer.get_child_count() > 0:
			break
	expect(app.sheet_layer.find_child("ResultSheet", true, false) != null, "the result still comes")
	expect(int(app.data["two_played"]) == 1, "and the game is counted once")


## An old refusal never covers the next piece's sentence; check comes before what was taken.
func _messages() -> void:
	await _fresh({"mode": "game", "two": true})
	_put(_kings(0, [0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0], {10: 7}))
	app.tap_point(12)
	expect(app.warn != "", "an empty square is refused")
	app.tap_point(10)
	expect(app.sentence.text.begins_with("Rook"), "then the rook says how it moves")
	_put(_kings(0, [0, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0], {12: 7 | 16}))
	app.note = "Something was taken."
	app.render()
	expect(app.sentence.text.begins_with("Check"), "check is said first: " + app.sentence.text)
