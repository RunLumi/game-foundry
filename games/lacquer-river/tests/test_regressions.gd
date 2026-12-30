extends SceneTree
## Moments where a board game of ours has failed before, each as a player meets it.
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
	await _menu_from_a_crossing()
	await _facing_generals()
	await _drags()
	await _mate_marks()
	await _long_sentences()
	await _result_survives_a_new_look()
	await _messages()
	await _crossing_says_where_it_stands()
	await _spoken()
	await _result_once()
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _put(st: Dictionary) -> void:
	app.st = st
	app.clear_marks()
	app.render()


func _generals(turn: int, extra: Dictionary = {}) -> Dictionary:
	var b := []
	b.resize(R.POINTS)
	b.fill(0)
	b[85] = R.GENERAL
	b[3] = R.GENERAL | 16
	for p in extra:
		b[p] = extra[p]
	return R.from_position(b, turn)


## Choosing what is already chosen, from a crossing, starts or resumes that game.
func _menu_from_a_crossing() -> void:
	await _fresh()
	expect(app.in_position(), "the first launch is a crossing")
	app.set_up({"level": "gentle", "two": false}, false, "Level_gentle")
	expect(not app.in_position(), "Pearl in the menu starts a game with Pearl")
	app.tap_point(R.from_of(R.legal_moves(app.st)[0]))
	app.tap_point(app.targets[0])
	var log: Array = app.data["log"].duplicate()
	app.open_position(3)
	app.set_up({"head": 0}, false, "Head_0")
	expect(not app.in_position() and not log.is_empty() and app.data["log"] == log, "and goes back to one in progress")


## Uncovering the file between the generals is refused with its own sentence.
func _facing_generals() -> void:
	await _fresh({"mode": "game", "two": true})
	_put(_generals(0, {84: R.GENERAL, 85: 0, 48: R.HORSE}))
	app.tap_point(48)
	app.tap_point(29)
	expect(app.warn == "The generals would face each other.", "facing generals are explained: " + app.warn)
	expect((app.st["log"] as Array).is_empty(), "and the move is not made")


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


## A drag ends on the board or not at all, and only the mover's own pieces can be dragged.
func _drags() -> void:
	await _fresh({"mode": "game", "two": true})
	_put(_generals(0, {45: R.ROOK}))
	var b = app.board
	_drag(b.at(45), b.at(53) + Vector2(400, 0))
	expect((app.st["log"] as Array).is_empty() and app.sel == -1, "a drag let go off the board moves nothing")
	app.tap_point(45)
	_drag(b.at(3), b.at(48))
	expect((app.st["log"] as Array).is_empty(), "dragging their general does not move your rook")
	app.clear_marks()
	_drag(b.at(45), b.at(50))
	expect((app.st["log"] as Array).size() == 1 and int(app.st["board"][50]) == R.ROOK, "a drag to a point moves there")
	for p in R.POINTS:
		expect(b.nearest(b.at(p) + Vector2(b.unit, -b.unit) * 0.4) == p, "a tap near point %d finds it" % p)


## The first crossing is two taps, and only covered points are marked.
func _mate_marks() -> void:
	await _fresh()
	var m: int = Problems.hint(0, app.st)
	app.tap_point(R.from_of(m))
	app.tap_point(R.to_of(m))
	expect(app.position_solved, "the first crossing is solved by two taps")
	expect(not app.reasons.is_empty(), "and the board says why")
	for r in app.reasons:
		if r["kind"] == "covered":
			expect(int(r["p"]) >= 0 and not (r["by"] as Array).is_empty(), "a marked point is on the board and says who covers it")


## The longest sentences fit their lines, also in Larger text.
func _long_sentences() -> void:
	await _fresh()
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(app)
		for text in ["Checkmate in one move. The cannon needs a piece to jump over.", "Cannon: moves straight. It takes by jumping over one piece.",
				"The generals face each other. Step aside or put a piece between.", "This is the move that works here. Play it and see how they answer."]:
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
	_put(_generals(0, {9: R.ROOK, 26: R.ROOK}))
	app.tap_point(26)
	app.tap_point(8)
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
	_put(_generals(0, {45: R.ROOK}))
	app.tap_point(50)
	expect(app.warn != "", "an empty point is refused")
	app.tap_point(45)
	expect(app.sentence.text.begins_with("Rook"), "then the rook says how it moves")
	_put(_generals(0, {40: R.ROOK | 16}))
	app.note = "Something was taken."
	app.render()
	expect(app.sentence.text.begins_with("Check"), "check is said first: " + app.sentence.text)


## The first crossing has two rooks: the board points at the right one, and keeps doing so while it
## is lifted. A dead or solved line says so, also after a new look, and nothing can be lifted there.
func _crossing_says_where_it_stands() -> void:
	await _fresh()
	expect(app.hint_m == Problems.hint(0, app.st), "the first crossing shows its move")
	app.tap_point(R.from_of(app.hint_m))
	expect(app.hint_m >= 0 and app.sel >= 0, "and keeps showing it while the rook is lifted")
	app.flow.put_down()
	app.tap_point(9)
	app.tap_point(0)
	expect(app.pos_play.state() == "failed", "the other rook's check does not work")
	app.rebuild()
	expect(app.sentence.text == "This line is over. Undo takes it back.", "a new look still says that: " + app.sentence.text)
	app.tap_point(53)
	expect(app.sel == -1, "nothing is lifted in a dead line")
	app.on_undo()
	expect(app.hint_m >= 0, "after Undo the move is shown again")
	app.tap_point(53)
	app.tap_point(8)
	expect(app.position_solved, "the shown move solves it")
	var g := R.general_point(app.st["board"], 1)
	expect(not app.can_lift(g), "a beaten general cannot be dragged")
	app.tap_point(g)
	expect(app.sel == -1, "or lifted")


## What only the board shows is also said: where a lifted piece can go, and the other side's move.
func _spoken() -> void:
	await _fresh({"mode": "game", "level": "gentle"})
	expect(app.sentence.accessibility_live != 0, "the sentence is read out when it changes")
	app.tap_point(64)
	expect(app.board.spoken(64).ends_with("selected"), "the lifted piece is called selected")
	expect(app.board.spoken(app.targets[0]).ends_with("can go here"), "a target says so")
	app.tap_point(app.targets[0])
	expect(app.sentence.accessibility_name.contains("Pearl: "), "Pearl's move is said: " + app.sentence.accessibility_name)


## A result asked for early does not come a second time.
func _result_once() -> void:
	await _fresh({"mode": "game", "two": true})
	app.instant = false
	_put(_generals(0, {9: R.ROOK, 26: R.ROOK}))
	app.tap_point(26)
	app.tap_point(8)
	app.on_last()
	app.sheets.close_and_return()
	app.ending.skip()
	app.ending._show(app.epoch)
	expect(app.sheet_layer.get_child_count() == 0, "the result is shown once")
	app.instant = true
