extends SceneTree
## The play screen in the real scene (scenes/main.tscn, scripts/main.gd, table_view.gd, sheets.gd): first launch
## shows table 0 and its sentence; no finger, no time; a finger makes time pass and lifting it stops time and
## saves; a mouse press, drag and release steer the near bird 5 units ahead of the finger; two fingers drive two
## birds, a third on a used half is ignored and a finger that wanders over the middle keeps its bird; a goal is
## served to the side that conceded and can be replayed without touching the rally; a win lights a lamp, saves
## it and offers the next table; a loss says Play again and keeps the lamps, and two in a row mention the
## helping hand; settings change the game in progress; a half-played table comes back exactly; a new screen
## resumes the exact rally; a sheet stops time; pausing releases the fingers and saves.
## Prints checks=N failures=M; exits 1 on any failure.

const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	I18n.apply("en")
	Save.write(_english())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	await test_first_launch()
	await test_finger_and_let_go()
	await test_mouse_steers()
	await test_two_players()
	await test_goal_and_replay()
	await test_win_lights_lamp()
	await test_loss_keeps_lamps_and_helping_hand()
	await test_settings_change_game()
	await test_replay_of_a_finished_game()
	await test_first_tap_on_a_sheet()
	await test_soft_hits_stay_soft()
	await test_leave_and_come_back()
	await test_quit_and_resume()
	await test_sheet_stops_time()
	await test_pause_releases_and_saves()
	Save.write(_english())
	Display.clear_saved()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _english() -> Dictionary:
	var d := Save.defaults()
	d["lang"] = "en"
	return d


## A new screen that has loaded the saved data (written first, unless `fresh` is false).
func _app(extra: Dictionary = {}, fresh: bool = true) -> Node:
	if fresh:
		var d := _english()
		for k in extra.keys():
			d[k] = extra[k]
		Save.write(d)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _i in 6:
		await process_frame
	app.instant = true
	return app


func _done(app: Node) -> void:
	app.queue_free()
	await process_frame


## Plays at 60 frames a second until the test is true, or the frames run out.
func _until(app: Node, pred: Callable, frames: int) -> bool:
	for _i in frames:
		if pred.call():
			return true
		app.run(1.0 / 60.0)
	return pred.call()


## A finger parked near the middle of the near half, so the near bird stays out of the way.
func _park(app: Node) -> void:
	app.view.at[0] = Vector2(10, 134)


## Starts a puck through the far goal's mouth, away from the parked finger and the far bird's home.
func _shoot_far(app: Node) -> void:
	app.sim.puck = Vector2(32, 30)
	app.sim.vel = Vector2(0, -170)


## Starts a puck through the near goal's mouth, away from the parked finger.
func _shoot_near(app: Node) -> void:
	app.sim.puck = Vector2(32, 120)
	app.sim.vel = Vector2(0, 170)


func _global(app: Node, units: Vector2) -> Vector2:
	return app.view.get_global_transform_with_canvas() * app.view.to_px(units)


func _touch(app: Node, index: int, units: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = _global(app, units)
	ev.pressed = down
	root.push_input(ev, true)


func _drag_touch(app: Node, index: int, units: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = _global(app, units)
	root.push_input(ev, true)


func _mouse(app: Node, units: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = _global(app, units)
	root.push_input(ev, true)


func _mouse_move(app: Node, units: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = _global(app, units)
	root.push_input(ev, true)


func test_first_launch() -> void:
	var app = await _app()
	expect(app.data["table"] == 0 and not app.two(), "first launch shows table 0 for one person")
	expect(app.sentence.text.begins_with("Put a finger"), "the first sentence asks for a finger: %s" % app.sentence.text)
	var t0: int = app.sim.ticks
	for _i in 60:
		await process_frame
	expect(app.sim.ticks == t0 and not app.view.live(), "with no finger, 60 frames change nothing")
	await _done(app)


func test_finger_and_let_go() -> void:
	var app = await _app()
	app.view.at[0] = Vector2(30, 100)
	var t0: int = app.sim.ticks
	for _i in 60:
		app.run(0.05)
	expect(app.sim.ticks > t0, "a finger on the table makes time pass (%d steps)" % (app.sim.ticks - t0))
	app.view.let_go()
	app.run(0.05)
	var t1: int = app.sim.ticks
	for _i in 60:
		app.run(0.05)
	expect(app.sim.ticks == t1, "lifting the finger stops time")
	var started: bool = app.started()
	var saved: Dictionary = Save.read()["open"]
	expect(saved.has("one0") == started, "lifting the finger saves the rally when it has started (started %s)" % str(started))
	await _done(app)


func test_mouse_steers() -> void:
	var app = await _app()
	_mouse(app, Vector2(40, 120), true)
	expect(app.view.live(), "a mouse press on the table puts a finger down")
	expect(app.view.at[0].distance_to(Vector2(40, 115)) < 0.2, "the near bird stands 5 units ahead of the press (%s)" % str(app.view.at[0]))
	_mouse_move(app, Vector2(60, 100))
	expect(app.view.at[0].distance_to(Vector2(60, 95)) < 0.2, "a drag moves the bird 5 units ahead of the finger (%s)" % str(app.view.at[0]))
	for _i in 30:
		app.run(0.05)
	expect(app.sim.target[0].distance_to(app.view.at[0]) < 0.01, "the mouse sets the near bird's target")
	_mouse(app, Vector2(60, 100), false)
	app.run(0.05)
	var t0: int = app.sim.ticks
	for _i in 30:
		app.run(0.05)
	expect(not app.view.live() and app.sim.ticks == t0, "releasing the mouse stops play")
	await _done(app)


func test_two_players() -> void:
	var app = await _app()
	app.open_table(0, true, true)
	expect(app.two(), "two players are on the table")
	_touch(app, 0, Vector2(50, 120), true)
	_touch(app, 1, Vector2(50, 30), true)
	expect(app.view.at.has(0) and app.view.at.has(1), "two fingers, one on each half, take both birds")
	expect(app.view.at[0].distance_to(Vector2(50, 115)) < 0.2 and app.view.at[1].distance_to(Vector2(50, 35)) < 0.2,
		"each bird stands 5 units ahead of its finger")
	_touch(app, 2, Vector2(50, 110), true)
	expect(not app.view.fingers.has(2) and app.view.at[0].distance_to(Vector2(50, 115)) < 0.2, "a third finger on a used half is ignored")
	_drag_touch(app, 0, Vector2(50, 60))
	expect(app.view.fingers[0] == 0 and app.view.at[0].distance_to(Vector2(50, 55)) < 0.2, "a finger that wanders over the middle keeps its bird")
	for _i in 30:
		app.run(0.05)
	expect(app.sim.target[0].distance_to(app.view.at[0]) < 0.01 and app.sim.target[1].distance_to(app.view.at[1]) < 0.01,
		"both birds are steered in two-player mode")
	_touch(app, 0, Vector2(50, 55), false)
	expect(not app.view.live(), "lifting one of two fingers stops the table")
	_touch(app, 1, Vector2(50, 35), false)
	expect(not app.view.live(), "lifting both fingers stops the table")
	await _done(app)


func test_goal_and_replay() -> void:
	var app = await _app()
	app.open_table(0, true, true)  # two players: the far bird is a finger, parked clear of the shot
	app.sim.mallet = [Vector2(10, 134), Vector2(90, 26)]
	app.sim.target = app.sim.mallet.duplicate()
	app.view.at[0] = Vector2(10, 134)
	app.view.at[1] = Vector2(90, 26)
	app.sim.puck = Vector2(50, 30)
	app.sim.vel = Vector2(0, -170)
	var scored := _until(app, func() -> bool: return app.sim.goals[0] == 1, 240)
	expect(scored and app.sim.goals == [1, 0], "a puck through the far goal scores for the near side (%s)" % str(app.sim.goals))
	expect(app.sim.served == 1, "the serve goes to the side that conceded")
	expect(app.sentence.text.begins_with("Near side scores"), "the goal is said on the screen: %s" % app.sentence.text)
	expect(app.view.path.size() > 0 and not app.again_btn.disabled, "the chalk path and Replay are there after a goal")
	var before: Dictionary = app.sim.pack()
	app.on_replay()
	expect(app.phase == app.REPLAY, "Replay shows the last goal")
	var back := _until(app, func() -> bool: return app.phase == app.PLAY, 400)
	expect(back and app.sim.pack() == before, "the replay returns to play and leaves the rally untouched")
	await _done(app)


func test_win_lights_lamp() -> void:
	var app = await _app()
	_park(app)
	app.sim.goals = [5, 0]
	app._hear([["goal0", Vector2(50, 150), 1.0]])  # the event sim.gd emits for a goal
	var over: bool = app.phase == app.OVER
	expect(over and app.is_won(0), "a win lights the lamp of the table")
	expect(Save.read()["won"].has("0"), "the lamp is saved")
	expect(app.next_btn.visible and app.next_btn.text == "Next table", "a win offers Next table (%s)" % app.next_btn.text)
	app.on_next()
	expect(app.data["table"] == 1 and not app.is_won(1), "Next opens the first table without a lamp")
	await _done(app)


func test_loss_keeps_lamps_and_helping_hand() -> void:
	var app = await _app({"won": {"3": 2}})
	_park(app)
	app.sim.goals = [0, 5]
	app._hear([["goal1", Vector2(50, 0), 1.0]])
	var over: bool = app.phase == app.OVER
	expect(over and app.sim.goals == [0, 5], "a goal against the near side ends the game (%s)" % str(app.sim.goals))
	expect(app.next_btn.text == "Play again" and app.is_won(3), "a loss says Play again and keeps the lamps")
	app.on_next()
	app.sim.goals = [0, 5]
	app._hear([["goal1", Vector2(50, 0), 1.0]])
	over = app.phase == app.OVER
	expect(over and app.losses >= 2, "two losses in a row are counted (%d)" % app.losses)
	expect(app.sentence.text.contains("helping hand"), "two losses in a row mention the helping hand: %s" % app.sentence.text)
	await _done(app)


func test_settings_change_game() -> void:
	var app = await _app()
	var t0: int = app.sim.ticks
	app.data["pace"] = "brisk"
	app.settings_changed()
	expect(app.sim.top_speed == 230.0 and app.sim.ticks == t0, "a new pace counts in the game in progress")
	app.data["help_near"] = 2
	app.settings_changed()
	expect(is_equal_approx(app.sim.mallet_r[0], 11.0) and is_equal_approx(app.sim.goal_half[0], 14.0),
		"help counts in the game in progress (mallet %.1f, goal %.1f)" % [app.sim.mallet_r[0], app.sim.goal_half[0]])
	app.sim.goals = [4, 1]
	app.data["to_win"] = 3
	app.settings_changed()
	expect(app.phase == app.PLAY and app.to_win() == 5, "lowering the goals below the score asks for one more goal (%d)" % app.to_win())
	app.sim.goals = [5, 1]
	app._hear([["goal0", Vector2(50, 0), 1.0]])
	expect(app.phase == app.OVER and app.is_won(0), "that goal ends the game")
	app.again()
	expect(app.to_win() == 3, "the next game is played to the new number")
	await _done(app)


## Found by the review of 2026-12-31: a win was saved as unfinished while its last goal was shown again.
func test_replay_of_a_finished_game() -> void:
	var app = await _app()
	_park(app)
	app.tape.record(app.sim)
	app.tape.record(app.sim)
	app.sim.goals = [5, 0]
	app._hear([["goal0", Vector2(50, 0), 1.0]])
	app.on_replay()
	expect(app.phase == app.REPLAY, "a finished game can be shown again")
	app.persist()
	expect(not Save.read()["open"].has("one0"), "a finished game is not saved as unfinished during Replay")
	app.on_next()
	expect(app.data["table"] == 1 and app.phase == app.PLAY, "Next works during Replay")
	app.open_table(0)
	expect(app.sim.goals == [0, 0], "the won table starts from nothing")
	await _done(app)


## Found by the same review: the first tap on a sheet's button over the table was swallowed.
func test_first_tap_on_a_sheet() -> void:
	var app = await _app()
	app.sheets.open_menu()
	expect(not app.view.enabled, "no finger reaches the table under a sheet")
	for _i in 6:
		await process_frame
	var b := app.sheet_layer.find_child("TwoPlayers", true, false) as Button
	var c: Vector2 = b.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = c
		e.global_position = c
		e.device = InputEvent.DEVICE_ID_EMULATION
		root.push_input(e, true)
		await process_frame
	expect(app.two(), "the first tap on a sheet's button works")
	await _done(app)


## A slow push makes a slow puck, however many steps fall into one frame.
func test_soft_hits_stay_soft() -> void:
	for fps in [30.0, 60.0, 120.0]:
		var app = await _app()
		app.ease_in = 1.0
		app.view.at[0] = Vector2(50, 135)
		app.advance(0.1)
		var fastest := 0.0
		for k in int(0.5 * fps):
			app.view.at[0] = Vector2(50, 135.0 - 60.0 * (k + 1) / fps)
			app.advance(1.0 / fps)
			fastest = maxf(fastest, app.sim.vel.length())
		expect(fastest > 60.0 and fastest < 150.0, "a finger at 60 units a second at %d pictures a second sends the puck at %.0f" % [int(fps), fastest])
		await _done(app)


func test_leave_and_come_back() -> void:
	var app = await _app()
	app.view.at[0] = Vector2(40, 100)
	for _i in 20:
		app.run(0.05)
	app.view.let_go()
	app.sim.goals = [1, 2]
	app.open_table(3, false, false)
	expect(app.data["table"] == 3, "another table opens")
	app.open_table(0, false, false)
	expect(app.sim.goals == [1, 2], "a half-played table comes back with its score (%s)" % str(app.sim.goals))
	await _done(app)


func test_quit_and_resume() -> void:
	var app = await _app()
	app.sim.goals = [1, 0]
	app.view.at[0] = Vector2(40, 100)
	for _i in 120:
		app.run(0.05)
	app.view.let_go()
	app.persist()
	var before: Dictionary = app.sim.pack()
	await _done(app)
	var again = await _app({}, false)
	expect(again.sim.pack() == before, "a new screen resumes the exact rally")
	await _done(again)


func test_sheet_stops_time() -> void:
	var app = await _app()
	app.view.at[0] = Vector2(40, 100)
	app.sheets.open_help()  # opening a sheet lifts every finger (sheets.gd)
	var t0: int = app.sim.ticks
	for _i in 30:
		app.run(0.05)
	expect(app.sim.ticks == t0 and app.view.at.is_empty(), "an open sheet stops time and lifts the fingers")
	app.sheets.close_sheets()
	await process_frame
	app.view.at[0] = Vector2(40, 100)
	for _i in 30:
		app.run(0.05)
	expect(app.sim.ticks > t0, "closing the sheet lets time run again")
	await _done(app)


func test_pause_releases_and_saves() -> void:
	var app = await _app()
	app.view.at[0] = Vector2(40, 100)
	app.data["finished"] = 7
	app.notification(NOTIFICATION_APPLICATION_PAUSED)
	expect(app.view.at.is_empty(), "pausing releases the fingers")
	expect(Save.read()["finished"] == 7, "pausing saves the game")
	await _done(app)
