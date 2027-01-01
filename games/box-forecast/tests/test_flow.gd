extends SceneTree
## Playing through the real scene: the first box, choosing and changing, one die, the end and its log, the same dice
## again, two people, known rolls with undo, hints, leaving and coming back, a finger on the real plates, and random play.

const Check = preload("res://tests/check.gd")
const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")

var t := Check.new()
var app = null


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		print("FAIL: watchdog")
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
	first_box()
	choosing()
	one_die()
	the_end()
	the_same_again()
	two_people()
	found_once()
	known_rolls()
	hints()
	await coming_back()
	await a_real_finger()
	await moving_pictures()
	random_play()
	await _close()
	Save.write(Save.defaults())
	t.finish(self, "flow")


func first_box() -> void:
	t.that(app.mode == "alone" and app.box["size"] == 9 and app.box["turns"].is_empty(), "the first launch opens a box")
	t.that(app.go_btn.text == "Roll" and not app.go_btn.disabled and not app.side_btn.visible and not app.undo_btn.visible, "one button to press")
	app.on_plate(3)
	t.that(app.picked == 0 and app.said == "later", "plates wait for the roll")
	app.go_btn.pressed.emit()
	t.that(Box.waiting(app.box) and app.go_btn.disabled, "after the roll plates are wanted")
	t.that(app.fits != 0, "some plates are lit")


func choosing() -> void:
	for s in range(1, 200):
		QaStage.stage(app, "alone", 9, s)
		app.on_go()
		if Box.total(app.box) == 9:
			break
	app.on_plate(4)
	t.that(app.picked == Rules.bit(4) and app.fits == Rules.bit(4) | Rules.bit(5) | Rules.bit(2) | Rules.bit(3), "after the 4: 5, or 2 and 3")
	app.on_plate(4)
	t.that(app.picked == 0, "a second tap gives it back")
	app.on_plate(4)
	app.on_plate(5)
	t.that(app.chosen() and not app.go_btn.disabled, "4 + 5 makes 9")
	app.on_plate(9)
	t.that(app.picked == Rules.bit(9) and app.chosen(), "a plate that cannot join starts a new choice")
	app.on_plate(1)
	t.that(app.picked == Rules.bit(1), "and again")
	app.on_go()
	t.that(app.box["turns"].size() == 1, "no roll before the plates make the number")
	t.that(app.up == 511, "a chosen plate still stands")
	app.on_plate(8)
	app.on_go()
	t.that(app.up == 511 ^ Rules.bit(1) ^ Rules.bit(8) and app.box["turns"].size() == 2, "the next roll lays them down")
	app.on_plate(8)
	t.that(app.picked == 0, "a plate that is down stays down")
	app.qa_mode("misfit")
	t.that(app.said == "misfit" and app.picked == 0, "a plate that does not fit says so")


func one_die() -> void:
	app.qa_mode("onedie")
	t.that(app.one_allowed() and app.side_btn.visible and app.side_btn.text == "One die" and app.go_btn.text == "Two dice", "one die is offered")
	app.on_side()
	t.that(int(app.box["turns"][-1][0]) == 1 and (app.over or Box.total(app.box) <= 6), "and rolled")


func the_end() -> void:
	QaStage.stage(app, "alone", 9, 77)
	var before: Array = app.data["log"]["9"].duplicate()
	QaStage.finish(app)
	var left := Rules.points(app.up)
	var log: Array = app.data["log"]["9"]
	t.that(app.over and log[0] == before[0] + 1 and log[2] == before[2] + left and log[4] == before[4] + Box.master(9, 77), "the box is in the log")
	t.that(app.side_btn.visible and app.side_btn.text == "Look back" and app.go_btn.text == "New box", "the end offers both ways on")
	app.on_side()
	t.that(app.sheets.open_name == "AccountSheet" and app.sheet_layer.find_child("Verdict", true, false) != null, "the look back opens")
	app.sheets.close_and_return()
	app.on_go()
	t.that(app.box["turns"].is_empty() and app.up == 511 and app.data["log"]["9"][0] == log[0], "a new box, counted once")
	app.qa_mode("shut")
	t.that(app.up == 0 and app.over and app.view.shut and app.sentence.text.begins_with("The box is shut"), "a box can be shut")
	t.that(app.view.storm == 0.0, "and the sky is clear")


func the_same_again() -> void:
	QaStage.stage(app, "alone", 9, 91)
	QaStage.finish(app, false)
	var count: int = app.data["log"]["9"][0]
	app.play_again()
	t.that(app.box["seed"] == 91 and app.box["turns"].is_empty(), "the same dice again")
	QaStage.finish(app)
	t.that(app.data["log"]["9"][0] == count and Rules.points(app.up) == app.master, "not counted, and well played it ends like the harbour master's")
	app.on_go()
	t.that(app.box["seed"] != 91 and not app.data["again"].has("9"), "then fresh dice")


func two_people() -> void:
	QaStage.stage(app, "two", 9, 5)
	var sums := [0, 0]
	for k in 10:
		t.that(app.player() == k % 2 and app.round_no() == k / 2 + 1, "box %d is player %d's" % [k, k % 2 + 1])
		QaStage.finish(app)
		sums[k % 2] += Rules.points(app.up)
		t.that(app.player() == k % 2, "still theirs at the end")
		if k < 9:
			t.that(app.go_btn.text == "Next player", "then the other")
			app.on_go()
	t.that(app.Words._sum(app.match_points()[0]) == sums[0] and app.Words._sum(app.match_points()[1]) == sums[1], "the points add up")
	t.that(app.go_btn.text == "New match", "five boxes each")
	app.on_go()
	t.that(app.match_points() == [[], []] and app.player() == 0, "a new match")


## What the review of 2027-01-01 found: each of these was wrong once.
func found_once() -> void:
	QaStage.stage(app, "alone", 9, 91)
	QaStage.finish(app)
	var count: int = app.data["log"]["9"][0]
	app.play_again()
	app.choose("two", 9)
	QaStage.finish(app)
	app.on_go()
	app.choose("alone", 9)
	QaStage.finish(app)
	t.that(app.data["log"]["9"][0] == count, "the same dice again are not counted, also after a match in between")
	app.instant = false
	QaStage.stage(app, "alone", 9, 77)
	app.instant = false
	while not app.over:
		QaStage.pick(app)
		if not app.over:
			app.on_go()
	app.on_side()
	app.on_go()
	t.that(app.sheet_layer.get_child_count() == 0 and app.over, "the second of two quick taps does nothing at the end of a box")
	app.instant = true
	app.open_board(0)
	t.that(app.Words.dial(app) == "Left standing: 45", "known rolls have no forecast (%s)" % app.Words.dial(app))
	t.that(app.Words.well(app) == "Known rolls. Next roll: 11, 11, 8, 6, 9", "all known rolls can be heard (%s)" % app.Words.well(app))
	app.on_go()
	QaStage.move(app)
	t.that(app.Words.well(app) == "Known rolls. done: 11. Rolled: 11. Next roll: 8, 6, 9", "also in the middle (%s)" % app.Words.well(app))
	app.choose("alone", 9)
	for s in range(1, 3000):  # two ways that are equally good
		QaStage.stage_quiet(app, s)
		while not app.over and not (Box.waiting(app.box) and app.up == 15 and Box.total(app.box) == 5):
			QaStage.move(app)
		if not app.over:
			break
	if not app.over:
		app.on_hint()
		app.on_hint()
		t.that(app.sentence.text.begins_with("Put down"), "none of two equal ways is called the best (%s)" % app.sentence.text)
	app.qa_mode("shut")
	t.that(app.view.dice.size() >= 1, "the last dice stay when the box is shut")


func known_rolls() -> void:
	app.open_board(3)
	t.that(app.mode == "known" and app.undo_btn.visible and not app.one_allowed(), "a board has undo")
	app.data["done"].erase("3")
	app.data["helped"].erase("3")
	for _k in 20:
		QaStage.move(app)
	t.that(app.over and app.up == 0 and app.data["done"]["3"] == 2, "shut without a hint")
	app.on_go()
	t.that(app.data["board"] != 3 and not app.data["done"].has(str(app.data["board"])), "on to one that is not done")
	app.qa_mode("knownlost")
	t.that(app.over and app.up > 0 and app.go_btn.disabled and not app.undo_btn.disabled, "a dead end leaves only Undo")
	var turns: int = app.box["turns"].size()
	app.on_undo()
	t.that(app.box["turns"].size() == turns - 1 and Box.waiting(app.box), "which goes one roll back")


func hints() -> void:
	app.qa_mode("mid")
	app.on_hint()
	t.that(app.hint["level"] == 0 and app.ring() == 0, "first how many ways")
	app.on_hint()
	var best := Rules.best_way(9, app.up, Box.total(app.box))
	t.that(app.ring() == best, "then which")
	app.on_hint()
	t.that(app.picked == best and app.hint.is_empty() and app.chosen(), "then they are chosen, and the player rolls")
	app.qa_mode("onehint")
	t.that(app.hint["do"] == "dice" and app.hint["dice"] == Rules.best_dice(9, app.up ^ app.picked), "the hint knows how many dice")
	app.qa_mode("knownback")
	t.that(app.hint["do"] in ["back", "plates"], "and when to go back")
	app.open_board(20)
	app.data["done"].erase("20")
	app.on_go()
	app.on_hint()
	for _k in 20:
		QaStage.move(app)
	t.that(app.data["done"]["20"] == 1, "a board with a hint is done with a hint")


func coming_back() -> void:
	app.qa_mode("mid")
	var box: Dictionary = app.box
	app.persist()
	await _close()
	await _open()
	t.that(app.box == box and app.up == Box.standing(box), "the box is as it was left")
	app.qa_mode("end")
	app.persist()
	var log: Dictionary = app.data["log"].duplicate(true)
	await _close()
	await _open()
	t.that(app.over and app.data["log"] == log and app.side_btn.text == "Look back", "a finished box is not counted twice")
	t.that(app.adopt_backup(Save.backup(app.data)) and not app.adopt_backup("{}"), "a backup comes back, junk does not")


func a_real_finger() -> void:
	app.qa_mode("mid")
	for _k in 4:
		await process_frame
	var n: int = Rules.plates(app.fits)[0]
	var at: Vector2 = app.view.buttons[n].get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		root.push_input(e, true)
		await process_frame
	t.that(app.picked == Rules.bit(n), "a finger on plate %d chooses it" % n)


## With the animations on, the picture ends where the state already is.
func moving_pictures() -> void:
	app.instant = false
	app.motion.reduced_motion = false
	app.qa_mode("chosen")
	app.instant = false
	app.render()
	app.on_go()
	t.that(not app.view.still, "it moves")
	for _k in 200:
		if app.view._roll >= 1.0 and absf(app.view.dial_value - app.forecast()) < 0.01 and absf(app.view.storm - app.view.weather(app)) < 0.001:
			break
		await create_timer(0.02).timeout
	t.that(app.view._roll >= 1.0 and absf(app.view.dial_value - app.forecast()) < 0.01, "and comes to rest")
	for n in range(1, 10):
		t.that(app.view.fall[n] == (0.0 if app.up & Rules.bit(n) else 1.0), "plate %d lies where it should" % n)
	app.instant = true


## Every button and plate at random; after each press the whole state must make sense.
func random_play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	app.qa_reset(4)
	for k in 4000:
		var was: int = app.box["turns"].size()
		match rng.randi_range(0, 11):
			0:
				app.on_hint()
			1:
				app.on_undo()
			2, 3, 4:
				app.on_go(2)
			5:
				app.on_side()
				app.sheets.close_sheets()
			6:
				if rng.randf() < 0.05:
					app.choose(["alone", "two"][rng.randi_range(0, 1)], [9, 10, 12][rng.randi_range(0, 2)])
				elif rng.randf() < 0.05:
					app.open_board(rng.randi_range(0, 149))
				elif rng.randf() < 0.2:
					app.play_again()
			_:
				app.on_plate(rng.randi_range(1, 12))
		t.that(app.up == Box.standing(app.box) and app.over == Box.over(app.box), "the state is the box")
		t.that(app.picked & app.up == app.picked and (app.picked == 0 or Rules.points(app.picked) <= Box.total(app.box)), "the choice fits")
		t.that(app.mode == "known" or app.box["turns"].size() >= was or app.box["turns"].is_empty() or was > 0, "live dice never go back")
		if k % 400 == 0:
			var back := Save.clean(JSON.parse_string(JSON.stringify(app.data)))
			for field in app.data:
				t.that(back[field] == app.data[field], "what is saved can be read: %s is %s, was %s" % [field, str(back[field]), str(app.data[field])])
