extends SceneTree
## A room left unfinished keeps its moves: Next, the list of rooms and a restart of the app never throw
## them away, and Undo takes a restart of the room back. Also: a tap on the marked piece follows the
## arrow, music stops with the list and with the Sound switch, a clear is counted once, and a touch
## the system takes away is not a move. Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Guide = preload("res://scripts/guide.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("watchdog")
		quit(1))
	call_deferred("_run")


func _boot() -> void:
	if app != null:
		app.queue_free()
		await process_frame
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for i in 4:
		await process_frame


func _run() -> void:
	Save.write(Save.defaults())
	root.size = Vector2i(390, 844)
	await _boot()
	await test_unfinished_rooms()
	await test_restart_and_undo()
	await test_marked_piece()
	await test_music_ends()
	await test_counted_once()
	await test_cancelled_touch()
	test_open_in_save()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _press(button_name: String) -> void:
	(app.sheet_layer.find_child(button_name, true, false) as BaseButton).pressed.emit()


func test_unfinished_rooms() -> void:
	app.open_room(31, true)
	app.qa_play_moves(8)
	var moves: Array = app.moves.duplicate(true)
	var pos: PackedInt32Array = app.pos
	app.on_next()
	expect(app.room["i"] == 32 and app.moves.is_empty(), "Next opens the next room at its start")
	app.qa_play_moves(3)
	app.sheets.open_rooms()
	_press("Room31")
	expect(app.moves == moves and app.pos == pos, "a room left with 8 moves comes back with them")
	expect(app.can_undo(), "and they can be undone")
	await _boot()
	expect(app.room["i"] == 31 and app.moves == moves, "the open room survives a restart of the app")
	app.open_room(32)
	expect(app.moves.size() == 3, "so does a room that was not open")
	app.sheets.open_rooms()
	_press("Room32")
	expect(app.moves.size() == 3 and app.sheet_layer.get_child_count() == 0, "choosing the open room only closes the list")
	app.qa_play_moves(1000)
	expect(app.cleared(), "the room can be cleared")
	app.open_room(33)
	app.open_room(32)
	expect(app.moves.is_empty() and not app.cleared(), "a cleared room starts again when it is opened")


func test_restart_and_undo() -> void:
	app.open_room(20, true)
	app.qa_play_moves(5)
	var moves: Array = app.moves.duplicate(true)
	var pos: PackedInt32Array = app.pos
	app.restart()
	expect(app.moves.is_empty() and app.pos == app.room["start"], "a restart goes to the start")
	expect(not app.undo_btn.disabled, "Undo is offered after a restart")
	app.on_undo()
	expect(app.moves == moves and app.pos == pos, "Undo brings the moves back")
	for i in app.pos.size():
		expect(app.board.pieces[i].position.is_equal_approx(app.board.spot(app.pos[i])), "piece %d is drawn where it stands" % i)
	await process_frame


func test_marked_piece() -> void:
	for i in [2, 21, 36, 50]:
		app.open_room(i, true)
		app.on_hint()
		app.on_hint()
		var next := Guide.next(app.room, app.pos)
		expect(app.board.hint_piece() == next["piece"] and app.board.hint_target() == next["to"], "room %d: the arrow shows the next move" % i)
		expect(app.sentence.accessibility_name.length() > app.sentence.text.length(), "room %d: a screen reader hears where to" % i)
		app.tap_piece(next["piece"])
		expect(app.moves == [[next["piece"], next["to"]]], "room %d: a tap on the marked piece follows the arrow" % i)
		expect(app.board.hint_piece() == -1, "room %d: the arrow is gone after the move" % i)
	await process_frame


func test_music_ends() -> void:
	app.data["best"] = {"0": 3, "1": 3, "2": 3}
	app.sheets.open_rooms()
	app.play_piece(0)
	expect(app.music.playing, "a piece plays from the list")
	app.sheets.close_and_return()
	expect(not app.music.playing, "it ends with the list")
	app.play_piece(0)
	app.sheets.open_menu()
	await process_frame
	var sound := app.sheet_layer.find_child("FeedbackSoundToggle", true, false) as BaseButton
	sound.button_pressed = false
	expect(not app.music.playing, "it ends when Sound is switched off")
	sound.button_pressed = true
	app.sheets.close_sheets()


func test_counted_once() -> void:
	app.open_room(1, true)
	var before := int(app.data["finished"])
	app.qa_play_moves(1000)
	for _k in 4:
		app.on_undo()
		app.qa_play_moves(1000)
	expect(app.cleared() and int(app.data["finished"]) == before + 1, "undo and redo of the last move count as one clear")


func test_cancelled_touch() -> void:
	app.open_room(20, true)
	for i in app.pos.size():
		var to := R.reach(app.room, app.pos, i)
		if to.is_empty():
			continue
		var p = app.board.pieces[i]
		app.board._grab(p)
		app.board._drag(p, app.board.spot(to[0]) - app.board.spot(app.pos[i]))
		app.board._release(p, false)
		expect(app.moves.is_empty() and p.position.is_equal_approx(app.board.spot(app.pos[i])), "piece %d goes back when the touch is taken away" % i)
		app.board._grab(p)
		app.board._drag(p, app.board.spot(to[0]) - app.board.spot(app.pos[i]))
		app.board.stop()
		app.board._release(p, true)
		expect(app.moves.is_empty(), "piece %d: an interrupted drag is no move" % i)


func test_open_in_save() -> void:
	var d := Save.defaults()
	d["open"] = {"5": [[99, 1]], "x": [[1, 1]], "7": "junk", "900": []}
	expect((Save.clean(d)["open"] as Dictionary).is_empty(), "unfinished rooms with illegal moves are dropped")
	var next := Guide.next(R.room(5), R.room(5)["start"])
	d["open"]["5"] = [[float(next["piece"]), float(next["to"])]]
	expect(Save.clean(d)["open"] == {"5": [[next["piece"], next["to"]]]}, "legal ones are kept")
