extends SceneTree
## Playing through main.gd's own moves: the first room, taps and pulls, undo, starting over, the hint, the end, the way
## through the house, leaving and coming back, a finger on the real buttons, and random moves that must never break a rule.

const Save = preload("res://scripts/save.gd")
const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	_run.call_deferred()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _k in 5:
		await process_frame


func _close() -> void:
	app.queue_free()
	await process_frame


func _run() -> void:
	Display.clear_saved()
	if FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(390, 844)
	await _open()
	await first_launch()
	taps_and_pulls()
	undo_and_over()
	hints()
	the_end()
	through_the_house()
	await coming_back()
	await a_real_finger()
	await light_that_runs()
	random_moves()
	every_room_with_the_hint()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _wrong_square() -> Vector2i:
	for at in Room.squares(app.room, ["."]):
		if not Room.answer(app.room).has(at) and not app.mirrors.has(at):
			return at
	return Vector2i(-1, -1)


func first_launch() -> void:
	expect(app.index == 0 and app.mirrors.is_empty() and not app.solved, "the first room, empty")
	expect(app.sentence.text.begins_with("Tap a square"), "it says what to do")
	var at: Vector2i = Room.answer(app.room).keys()[0]
	expect(app.lit.has(at), "the right square lies in the light")
	for _k in 2:
		if not app.solved:
			app.room_view.buttons[at].pressed.emit()
	expect(app.solved and app.next_btn.visible and not app.tray.visible, "one or two taps, and the cat is awake")
	expect(app.sentence.text.contains("cat"), app.sentence.text)
	app.on_next()
	await process_frame
	expect(app.index == 1 and app.data["done"] == {"0": 2}, "the next room opens")


func taps_and_pulls() -> void:
	QaStage.stage(app, 40, 0)
	var at := _wrong_square()
	app.on_square(at)
	expect(app.mirrors == {at: Room.SLASH}, "a tap puts a mirror")
	app.on_square(at)
	expect(app.mirrors == {at: Room.BACK}, "another turns it")
	app.on_square(at)
	expect(app.mirrors.is_empty(), "a third takes it back")
	for what in ["#", "C", "F"]:
		var things := Room.squares(app.room, [what])
		if not things.is_empty():
			app.on_square(things[0])
			expect(app.mirrors.is_empty() and app.said == "about " + what and app.sentence.text.length() > 10, "a tap on %s explains it: %s" % [what, app.sentence.text])
	QaStage.enter(app, "full")
	var before: Dictionary = app.mirrors
	expect(app.mirrors.size() == app.room["n"] and app.said == "full", "with an empty hand nothing more is put")
	var from: Vector2i = app.mirrors.keys()[0]
	var to := _wrong_square()
	app.on_pull(from, to)
	expect(app.mirrors.size() == before.size() and app.mirrors.has(to) and not app.mirrors.has(from) and app.mirrors[to] == before[from], "but one can be pulled over")
	var other: Vector2i = app.mirrors.keys().filter(func(p: Vector2i) -> bool: return p != to)[0]
	app.on_square(other)
	var kinds: Array = [app.mirrors.get(to), app.mirrors.get(other)]
	app.on_pull(to, other)
	expect([app.mirrors.get(other), app.mirrors.get(to)] == kinds, "pulled onto another, they change places")
	var now: Dictionary = app.mirrors
	app.on_pull(to, Room.squares(app.room, ["C"])[0])
	app.on_pull(_wrong_square(), to)
	app.on_pull(to, to)
	expect(app.mirrors == now, "not onto the cat, and not out of nothing")


func undo_and_over() -> void:
	QaStage.stage(app, 40, 0)
	expect(app.undo_btn.disabled and app.clear_btn.disabled, "nothing to undo yet")
	var at := _wrong_square()
	app.on_square(at)
	app.on_square(at)
	app.on_clear()
	expect(app.mirrors.is_empty(), "all mirrors back in the hand")
	app.on_undo()
	expect(app.mirrors == {at: Room.BACK}, "also that can be undone")
	app.on_undo()
	app.on_undo()
	expect(app.mirrors.is_empty() and app.undo_btn.disabled, "back to the beginning")
	app.on_undo()
	expect(app.mirrors.is_empty(), "and no further")


func hints() -> void:
	QaStage.stage(app, 52, 0)
	app.on_hint()
	expect(app.said in ["row", "column"] and app.mirrors.is_empty() and app.data["helped"].is_empty(), "first only where to look")
	var right := Room.answer(app.room)
	var ring: Dictionary = app._ring()
	expect(right.keys()[0].y == ring.get("row", right.keys()[0].y) and right.keys()[0].x == ring.get("column", right.keys()[0].x), "and it is true")
	app.on_hint()
	expect(app.said == "put" and app._ring()["at"] == right.keys()[0] and app.mirrors.is_empty(), "then the square")
	app.on_hint()
	expect(app.mirrors == {right.keys()[0]: right.values()[0]} and app.data["helped"].has("52"), "then the mirror stands there")
	app.on_undo()
	expect(app.mirrors.is_empty(), "which can be undone")
	var at := _wrong_square()
	app.on_square(at)
	app.on_hint()
	expect(app.said == "take" and app._ring()["at"] == at, "a mirror in a wrong square is named first")
	app.on_hint()
	expect(app.mirrors.is_empty(), "and taken back when asked again")
	QaStage.enter(app, "turn")
	expect(app.said == "turn", "a mirror the wrong way round is named (%s)" % app.said)
	app.on_square(_wrong_square())
	expect(app.hint.is_empty() and app.said == "", "a move ends the hint")


func the_end() -> void:
	QaStage.stage(app, 52, 99)
	expect(app.solved and app.next_btn.visible and app.hint_btn.disabled, "done")
	var now: Dictionary = app.mirrors
	app.on_square(now.keys()[0])
	app.on_hint()
	app.on_undo()
	expect(app.mirrors == now, "a finished room holds still")
	app.on_clear()
	expect(app.mirrors.is_empty() and not app.solved and app.tray.visible, "and can be played again")
	QaStage.stage(app, 52, 0)
	var finished: int = app.data["finished"]
	var right := Room.answer(app.room)
	for at in right:
		app._change(app.mirrors.merged({at: right[at]}), at)
	expect(app.data["done"]["52"] == 2 and app.data["finished"] == finished + 1, "done alone, counted once")
	app.on_clear()
	for _k in 40:
		app.on_hint()
	expect(app.solved and app.data["done"]["52"] == 2 and app.data["finished"] == finished + 2 and app.data["helped"].is_empty(), "with the hint later: the sun stays")


func through_the_house() -> void:
	QaStage.stage(app, 5, 99)
	app.data["done"] = {}
	for i in Rooms.count():
		app.data["done"][str(i)] = 2
	app.data["done"].erase("3")
	app.render()
	expect(app.next_room() == 3 and app.next_btn.text == "Next room", "after the last one, the one that was left out")
	app.data["done"]["3"] = 1
	app.render()
	expect(app.next_btn.text == "All rooms", "when everything is done, the house")
	app.on_next()
	expect(app.sheets.open_name == "RoomsSheet", "opens")
	app.sheets.close_sheets()


func coming_back() -> void:
	QaStage.stage(app, 40, 0)
	var at := _wrong_square()
	app.on_square(at)
	app.open_room(100)
	app.on_square(_wrong_square())
	var there: Dictionary = app.mirrors
	await _close()
	await _open()
	expect(app.index == 100 and app.mirrors == there, "after a restart the same room with its mirrors")
	app.open_room(40)
	expect(app.mirrors == {at: Room.SLASH}, "and the other room as it was left")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "first")
	app.persist()
	expect(app.adopt_backup(backup) and app.index == 40 and app.mirrors == {at: Room.SLASH}, "a backup brings it back")
	expect(not app.adopt_backup("not a backup") and app.index == 40, "other text changes nothing")


func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e)


func _on_screen(at: Vector2i) -> Vector2:
	return app.room_view.get_global_transform_with_canvas() * app.room_view.middle(at)


func a_real_finger() -> void:
	QaStage.stage(app, 40, 0)
	for _k in 3:
		await process_frame
	var at := _wrong_square()
	_mouse(_on_screen(at), true)
	_mouse(_on_screen(at), false)
	expect(app.mirrors == {at: Room.SLASH}, "a finger on a square puts a mirror (%s)" % str(app.mirrors))
	await process_frame
	var to := _wrong_square()
	_mouse(_on_screen(at), true)
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	move.position = _on_screen(to)
	move.global_position = move.position
	root.push_input(move)
	expect(app.room_view._finger != Vector2(-1, -1), "a mirror can be seen under the finger")
	_mouse(_on_screen(to), false)
	expect(app.mirrors == {to: Room.SLASH}, "and stands where it is let go (%s)" % str(app.mirrors))
	await process_frame
	_mouse(_on_screen(to), true)
	move.position = Vector2(200, 5)
	move.global_position = move.position
	root.push_input(move)
	_mouse(Vector2(200, 5), false)
	expect(app.mirrors == {to: Room.SLASH}, "let go outside the room, nothing happens (%s)" % str(app.mirrors))


## With animation: the light arrives, the room fills, and everything comes to rest.
func light_that_runs() -> void:
	app.instant = false
	QaStage.stage(app, 52, 0)
	var right := Room.answer(app.room)
	for at in right:
		app._change(app.mirrors.merged({at: right[at]}), at)
		await process_frame
	expect(app.solved and app.data["done"].has("52"), "the rules do not wait for the picture")
	var v = app.room_view
	for _k in 600:
		await process_frame
		if not v.is_processing():
			break
	expect(not v.is_processing() and v.glad == 1.0 and v.reach >= v.longest(), "the light has come to rest (%s, %.2f)" % [str(v.is_processing()), v.glad])
	app._guarded = Time.get_ticks_msec() + 10000
	app.on_next()
	expect(app.index == 52, "a second quick tap does not skip the finished room")
	app._guarded = 0
	app.on_next()
	expect(app.index != 52, "a slow one goes on")
	app.on_hint()
	await _close()
	await _open()
	app.instant = true
	expect(app.room_view.buttons.size() > 0, "closing while the light runs is safe")


func random_moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	QaStage.stage(app, 100, 0)
	var ends := 0
	for k in 3000:
		var at := Vector2i(rng.randi_range(0, app.room["w"] - 1), rng.randi_range(0, app.room["h"] - 1))
		var to := Vector2i(rng.randi_range(0, app.room["w"] - 1), rng.randi_range(0, app.room["h"] - 1))
		var roll := rng.randf()
		if app.solved and k % 4 == 0:
			ends += 1
			app.on_next()
			app.sheets.close_sheets()
		elif roll < 0.5:
			app.on_square(at)
		elif roll < 0.65:
			app.on_pull(at, to)
		elif roll < 0.75:
			app.on_undo()
		elif roll < 0.90:
			app.on_hint()
		elif roll < 0.93:
			app.qa_play_moves(3)
		elif roll < 0.95:
			app.on_clear()
		expect(app.mirrors.size() <= app.room["n"] and app.mirrors.keys().all(func(p: Vector2i) -> bool: return Room.is_floor(app.room, p)), "mirrors stand on the floor, and not too many")
		expect(app.solved == Room.is_done(app.room, app.mirrors) and app.solved == app.next_btn.visible, "the screen knows when it is done")
		expect(app.solved or not app.sentence.text.is_empty(), "there is always a sentence")
	expect(ends > 2, "rooms were done on the way (%d)" % ends)


func every_room_with_the_hint() -> void:
	for i in range(0, Rooms.count(), 7):
		QaStage.stage(app, i, 0)
		var n := 0
		while not app.solved and n < 40:
			app.on_hint()
			n += 1
		expect(app.solved and app.data["done"][str(i)] == 1 and n <= app.room["n"] * 3, "room %d is done by asking %d times" % [i, n])
