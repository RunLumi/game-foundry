extends SceneTree
## Playing through main.gd's own moves: the first garden, choosing and rolling, walking, undo, starting over, a stuck
## pumpkin, the hint, the end, the way through the farm, leaving and coming back, a finger on the real squares, the
## worker thread, the picture, and random play that must never break a rule.

const Save = preload("res://scripts/save.gd")
const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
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
	create_timer(150.0).timeout.connect(func() -> void:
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
	choosing()
	walking()
	undo_and_over()
	stuck()
	hints()
	the_end()
	through_the_farm()
	await coming_back()
	await a_real_finger()
	await picture_and_thread()
	random_play()
	gardens_with_the_hint()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _tap(bit: int) -> void:
	app.garden_view.buttons[bit].pressed.emit()


func first_launch() -> void:
	expect(app.index == 0 and app.past.is_empty() and not app.solved, "the first garden, untouched")
	expect(app.sentence.text.begins_with("Drag the pumpkin"), "it says what to do")
	_tap(app.garden["start"])
	expect(app.picked == app.garden["start"] and app.trips.has(app.garden["goals"]), "a tap chooses the pumpkin")
	_tap(app.garden["goals"])
	expect(app.solved and app.next_btn.visible, "a second one, and it is in the cellar")
	expect(app.data["done"] == {"0": 2}, "done without the hint")
	app.on_next()
	await process_frame
	expect(app.index == 1 and not app.solved, "the next garden opens")


func choosing() -> void:
	QaStage.stage(app, 64, 0)
	QaStage.enter(app, "pick")
	var first: int = app.picked
	expect(first and not app.trips.is_empty() and app.said == "picked", "chosen")
	_tap(first)
	expect(app.picked == 0 and app.trips.is_empty() and app.said == "", "a second tap lets go")
	_tap(first)
	var others: Array = Garden.each(app.boxes & ~first).filter(func(b: int) -> bool: return not Garden.trips(app.garden, app.boxes, app.man, b).is_empty())
	_tap(others[0])
	expect(app.picked == others[0], "a tap on another chooses that one")
	QaStage.enter(app, "held")
	expect(app.said == "held" and app.picked == 0, "one that cannot move says so")
	QaStage.enter(app, "no")
	expect(app.said == "no" and app.picked == 0 and app.past.is_empty(), "a square it cannot go to")
	app.sheets.open_menu()
	expect(app.picked == 0, "nothing stays chosen behind a sheet")
	app.sheets.close_sheets()


func walking() -> void:
	QaStage.stage(app, 64, 0)
	var boxes: int = app.boxes
	var free: Array = Garden.each(Garden.reach(app.garden, app.boxes, app.man) & ~app.man)
	_tap(free[-1])
	expect(app.man == free[-1] and app.boxes == boxes and app.past.is_empty(), "the badger walks, which is no move to undo")
	_tap(app.man)
	expect(app.said == "badger", "a tap on the badger explains")
	QaStage.enter(app, "far")
	expect(app.said == "far", "where it cannot walk it says so")


func undo_and_over() -> void:
	QaStage.stage(app, 64, 0)
	expect(app.undo_btn.disabled and app.over_btn.disabled, "nothing to undo yet")
	var start := [app.boxes, app.man]
	QaStage.stage(app, 64, 3)
	expect(app.past.size() == 3 and app.past[0] == start, "three trips")
	var now := [app.boxes, app.man]
	app.on_over()
	expect([app.boxes, app.man] == start and app.past.size() == 4, "over from the beginning")
	app.on_undo()
	expect([app.boxes, app.man] == now, "also that can be undone")
	for _k in 9:
		app.on_undo()
	expect([app.boxes, app.man] == start and app.undo_btn.disabled, "back to the beginning and no further")


func stuck() -> void:
	QaStage.enter(app, "stuck")
	expect(Garden.stuck(app.garden, app.boxes) != 0 and app.sentence.text.begins_with("This pumpkin cannot"), "a stuck pumpkin is named: %s" % app.sentence.text)
	expect(app.garden_view.trouble != 0, "and has a mark")
	app.on_undo()
	expect(Garden.stuck(app.garden, app.boxes) == 0 and app.garden_view.trouble == 0, "undo helps")


func hints() -> void:
	QaStage.stage(app, 64, 0)
	var before := [app.boxes, app.man]
	app.on_hint()
	expect(app.said == "which" and app.ring().size() == 1 and app.ring()[0] & app.boxes, "first only which pumpkin")
	app.on_hint()
	expect(app.said == "where" and app.ring().size() == 2 and [app.boxes, app.man] == before and app.data["helped"].has("64"), "then where to")
	var to: int = app.ring()[1]
	app.on_hint()
	expect(app.boxes & to and app.data["helped"].has("64") and app.past.size() == 1, "then the badger does it")
	app.on_undo()
	expect([app.boxes, app.man] == before, "which can be undone")
	app.on_hint()
	app.on_hint()
	var goal: int = app.ring()[1]
	_tap(app.ring()[0])
	expect(app.picked == app.hint["from"] and app.said == "where" and app.ring().size() == 2 and app.garden_view.buttons[goal].accessibility_name.contains("Hint"), "who takes the pumpkin of the hint still sees the ring")
	_tap(goal)
	expect(app.boxes & goal and app.hint.is_empty(), "and can roll it there by hand")
	app.on_undo()
	app.on_hint()
	_tap(Garden.each(Garden.reach(app.garden, app.boxes, app.man) & ~app.man)[0])
	expect(app.hint.is_empty() and app.ring().is_empty(), "a move ends the hint")
	QaStage.enter(app, "back")
	expect(app.said == "back" and app.ring().is_empty(), "a garden that cannot be finished says so")
	var left: int = app.past.size()
	app.on_hint()
	expect(app.past.size() < left and not Garden.stuck(app.garden, app.boxes), "and the hint goes back")
	expect(app.data["helped"].has("64"), "a hint is a hint")
	app.on_over()
	expect(not app.data["helped"].has("64"), "from the beginning it counts afresh")
	QaStage.stage(app, 64, 1)
	QaStage.spoil(app)
	expect(app.garden_view.buttons[Garden.stuck(app.garden, app.boxes) & -Garden.stuck(app.garden, app.boxes)].accessibility_name.contains("stuck"), "a stuck pumpkin is called that")
	app.on_over()
	QaStage.play(app, 2)
	QaStage.spoil(app)
	var steps: int = app.past.size()
	app.on_hint()
	app.on_hint()
	expect(app.past.size() == steps - 1, "after Start over the hint still goes back only as far as needed (%d of %d)" % [app.past.size(), steps])


func the_end() -> void:
	QaStage.stage(app, 64, 99)
	expect(app.solved and app.next_btn.visible and app.hint_btn.disabled and app.undo_btn.disabled, "done")
	var now := [app.boxes, app.man]
	for bit in Garden.each(app.garden["floor"]):
		_tap(bit)
	app.on_hint()
	app.on_undo()
	app.on_pull(app.boxes & -app.boxes, app.garden["start"] & -app.garden["start"])
	expect([app.boxes, app.man] == now, "a finished garden holds still")
	app.on_over()
	expect(app.boxes == app.garden["start"] and not app.solved and app.past.is_empty(), "and can be played again")
	var finished: int = app.data["finished"]
	for _k in 200:
		app.on_hint()
	expect(app.solved and app.data["done"]["64"] == 2 and app.data["finished"] == finished + 1 and app.data["helped"].is_empty(), "with the hint later: the small pumpkin stays")


func through_the_farm() -> void:
	QaStage.stage(app, 5, 99)
	app.data["done"] = {}
	for i in Gardens.count():
		app.data["done"][str(i)] = 2
	app.data["done"].erase("3")
	app.render()
	expect(app.next_garden() == 3 and app.next_btn.text == "Next garden", "after the last one, the one that was left out")
	app.data["done"]["3"] = 1
	app.render()
	expect(app.next_btn.text == "All gardens", "when everything is done, the farm")
	app.on_next()
	expect(app.sheets.open_name == "GardensSheet", "opens")
	app.sheets.close_sheets()


func coming_back() -> void:
	QaStage.stage(app, 40, 0)
	QaStage.play(app, 1)
	var first := [app.boxes, app.man]
	app.open_garden(100)
	QaStage.play(app, 2)
	var there := [app.boxes, app.man]
	await _close()
	await _open()
	expect(app.index == 100 and [app.boxes, app.man] == there and app.past.size() == 2, "after a restart the same garden, and undo still works")
	app.on_undo()
	app.on_undo()
	expect(app.boxes == app.garden["start"] and app.undo_btn.disabled, "all the way back")
	app.open_garden(40)
	expect([app.boxes, app.man] == first and app.past.size() == 1, "the other garden as it was left, with its own way back")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "first")
	app.persist()
	expect(app.adopt_backup(backup) and app.index == 40 and [app.boxes, app.man] == first, "a backup brings it back")
	expect(not app.adopt_backup("not a backup") and app.index == 40, "other text changes nothing")


func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e)


func _move(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = at
	e.global_position = at
	root.push_input(e)


func _on_screen(bit: int) -> Vector2:
	return app.garden_view.get_global_transform_with_canvas() * app.garden_view.middle(bit)


func a_real_finger() -> void:
	QaStage.stage(app, 64, 0)
	for _k in 3:
		await process_frame
	QaStage.pick_best(app)
	var box: int = app.picked
	var to: int = app.trips.keys()[-1]
	_tap(box)
	_mouse(_on_screen(box), true)
	_move(_on_screen(box) + Vector2(4, 3))
	expect(app.picked == 0, "an unsteady finger has not dragged yet")
	_mouse(_on_screen(box) + Vector2(4, 3), false)
	await process_frame
	expect(app.picked == box, "it is a tap, and the pumpkin is chosen")
	_tap(box)
	_mouse(_on_screen(box), true)
	_move(_on_screen(box).lerp(_on_screen(to), 0.6))
	_move(_on_screen(to))
	expect(app.picked == box and app.garden_view._finger != Vector2(-1, -1) and app.garden_view.target_at(app.garden_view._finger) == to, "a pulled pumpkin is under the finger")
	_mouse(_on_screen(to), false)
	await process_frame
	expect(app.boxes & to and not app.boxes & box and app.past.size() == 1, "and the badger takes it where it is let go")
	expect(app.garden_view._finger == Vector2(-1, -1) and app.garden_view._from == 0, "nothing sticks to the finger")
	app.on_undo()
	_mouse(_on_screen(box), true)
	_move(_on_screen(to))
	_move(_on_screen(box) + Vector2(3, 0))
	_mouse(_on_screen(box) + Vector2(3, 0), false)
	await process_frame
	expect(app.boxes & box and app.past.is_empty() and app.said != "no", "put back on its own square, nothing is said (%s)" % app.said)
	app._quiet()
	_mouse(_on_screen(box), true)
	_move(Vector2(200, 5))
	_mouse(Vector2(200, 5), false)
	await process_frame
	expect(app.boxes & box and app.picked == 0 and app.past.is_empty(), "let go outside the garden, nothing moves")
	var free: int = Garden.each(Garden.reach(app.garden, app.boxes, app.man) & ~app.man)[0]
	_mouse(_on_screen(free), true)
	_mouse(_on_screen(free), false)
	await process_frame
	expect(app.man == free, "the next tap is heard at once")


## With animation and with the search in its thread: the rules do not wait, and everything comes to rest.
func picture_and_thread() -> void:
	app.instant = false
	QaStage.stage(app, 64, 0)
	app.on_hint()
	expect(app._task >= 0 and app.said == "think", "the badger thinks")
	app.on_hint()
	for _k in 2000:
		await process_frame
		if app._task < 0:
			break
	expect(app._task < 0 and app.said == "which", "and has an answer (%s)" % app.said)
	QaStage.stage(app, 64, 0)
	app.on_hint()
	QaStage.pick_best(app)
	var to: int = app.trips.keys()[-1]
	app.on_square(to)
	expect(app.boxes & to and app.garden_view.is_moving(), "one may go on while it thinks; the rules are ahead of the picture")
	app.render()
	for _k in 3000:
		await process_frame
		if app._task < 0 and not app.garden_view.is_processing():
			break
	expect(app._task < 0 and app.hint.is_empty() and app.said == "", "an answer to an old question is thrown away (%s)" % app.said)
	expect(not app.garden_view.is_moving() and app.garden_view._shown_boxes == app.boxes and app.garden_view._shown_man == app.man, "the picture has arrived")
	QaStage.pick_best(app)
	app.on_square(app.trips.keys()[0])
	await process_frame
	app.on_undo()
	expect(app.garden_view._shown_boxes == app.boxes and not app.garden_view.is_moving(), "undo in the middle of a trip")
	QaStage.stage(app, 5, 99)
	app._guarded = Time.get_ticks_msec() + 10000
	app.on_next()
	expect(app.index == 5, "a second quick tap does not skip the finished garden")
	for _k in 3000:
		await process_frame
		if not app.garden_view.is_processing():
			break
	expect(app.garden_view.evening == 1.0, "evening has come")
	app._guarded = 0
	app.on_next()
	expect(app.index != 5 and app.garden_view.evening == 0.0, "the next garden begins by day")
	app.on_hint()
	await _close()
	await _open()
	app.instant = true
	expect(app.garden_view.buttons.size() > 0, "closing while the badger thinks is safe")


func random_play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	QaStage.stage(app, 30, 0)
	app.persist()
	var ends := 0
	for k in 2500:
		var floor_ := Garden.each(app.garden["floor"])
		var bit: int = floor_[rng.randi_range(0, floor_.size() - 1)]
		var roll := rng.randf()
		if app.solved and k % 4 == 0:
			ends += 1
			app.on_next()
			app.sheets.close_sheets()
		elif roll < 0.55:
			app.on_square(bit)
		elif roll < 0.70 and app.picked:
			app.on_pull(app.picked, bit)
		elif roll < 0.76:
			app.on_undo()
		elif roll < 0.90:
			app.on_hint()
		elif roll < 0.97:
			app.qa_play_moves(3)
		elif roll < 0.975:
			app.on_over()
		expect(Garden.count(app.boxes) == Garden.count(app.garden["goals"]) and not app.boxes & ~int(app.garden["floor"]) and not app.man & app.boxes, "every pumpkin on the floor, the badger beside them")
		expect(app.solved == (app.boxes == app.garden["goals"]) and app.solved == app.next_btn.visible, "the screen knows when it is done")
		expect(not app.sentence.text.is_empty(), "there is always a sentence")
		if k % 50 == 0:
			expect(Save.read() == Save.clean(app.data), "what is saved is what is played")
	expect(ends > 2, "gardens were done on the way (%d)" % ends)


func gardens_with_the_hint() -> void:
	for i in range(0, Gardens.count(), 13):
		QaStage.stage(app, i, 0)
		var n := 0
		while not app.solved and n < 200:
			app.on_hint()
			n += 1
		expect(app.solved and app.data["done"][str(i)] == 1, "garden %d is done by asking %d times" % [i, n])
