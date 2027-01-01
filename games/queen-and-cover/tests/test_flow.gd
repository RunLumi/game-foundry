extends SceneTree
## The game as it is played on the real scene: the first tap is a real stroke; touch slides the striker and turns the
## line; the hint's words come true; taking back; a board is counted once; two players; alone; everything survives
## closing, also in the middle of a stroke; moving pictures end where the sums do; and 600 random moves.

const Save = preload("res://scripts/save.gd")
const Table = preload("res://scripts/table.gd")
const Sim = preload("res://scripts/sim.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	run.call_deferred()


func _frames(n: int = 2) -> void:
	for _k in n:
		await process_frame


func _start(d: Dictionary) -> void:
	if app != null:
		app.queue_free()
		await _frames()
	d["lang"] = "en"
	Save.write(d)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(4)


func run() -> void:
	root.size = Vector2i(390, 844)
	Display.clear_saved()
	await first_minute()
	await touch()
	await other_way_round()
	hints_come_true()
	taking_back()
	await counting()
	await two_players()
	alone()
	await closing()
	await settings_meanwhile()
	await moving_pictures()
	await random_moves()
	app.queue_free()
	await _frames()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func first_minute() -> void:
	await _start(Save.defaults())
	expect(app.is_mine() and app.table.strokes == 0 and app.table.is_cream(0) and not app.go_btn.disabled, "the first board begins with the player")
	expect(app.sentence.text == "Drag on the board to aim. Then tap Shoot.", "and says how")
	app.on_go()
	expect(app.table.strokes >= 1 and app.data["back"].size() == 1, "one tap is a real stroke")
	expect(app.is_mine() or app.phase == "over", "and it is the player's turn again")
	var n := 0
	while app.phase != "over" and n < 200:
		app.on_hint()
		app.on_go()
		n += 1
	expect(app.phase == "over" and app.data["boards"] == 1, "following the hint the board comes to an end (%d strokes)" % n)


func _tap(at: Vector2, to: Vector2) -> void:
	var b = app.board
	for e in [[true, at], [false, to]]:
		if not e[0]:
			var m := InputEventMouseMotion.new()
			m.position = b.origin() + to * b.unit()
			b._gui_input(m)
		var c := InputEventMouseButton.new()
		c.button_index = MOUSE_BUTTON_LEFT
		c.pressed = e[0]
		c.position = b.origin() + e[1] * b.unit()
		b._gui_input(c)


func touch() -> void:
	app.qa_mode("mid")
	await _frames(4)
	_tap(Vector2(app.x, Sim.BASE), Vector2(25, 50))
	expect(absf(app.x - 25.0) < 5.5 and app.table.sim.is_free(Vector2(app.x, Sim.BASE), Sim.STRIKER), "the striker follows the finger along its line (%.1f)" % app.x)
	_tap(Vector2(60, 20), Vector2(50, 10))
	var way := Vector2(0, -1).rotated(app.angle)
	expect(way.dot((Vector2(50, 10) - Vector2(app.x, Sim.BASE)).normalized()) > 0.9999, "the line goes where the finger is")
	var before: float = app.angle
	app.right_btn.pressed.emit()
	expect(absf(app.angle - before - deg_to_rad(0.5)) < 0.0001, "and half a degree to the right")
	app.left_btn.pressed.emit()
	expect(absf(app.angle - before) < 0.0001, "and back")
	app.strength.value = 40
	expect(absf(app.power - 0.4) < 0.001, "the slider sets the strength")
	_tap(Vector2(app.x, Sim.BASE), Vector2(-40, 90))
	expect(app.x >= Sim.LEFT, "not past the end of the line")
	app.qa_mode("think")
	var x: float = app.x
	_tap(Vector2(37, Sim.BASE), Vector2(20, 60))
	app.on_aim(1.0)
	expect(app.x == x and app.angle == 0.0 and app.go_btn.disabled and app.hint_btn.disabled, "hands off while the other one thinks")


## In Arabic the page runs from right to left, but left on the board is still left.
func other_way_round() -> void:
	app.data["lang"] = "ar"
	app.rebuild()
	await _frames(4)
	expect(app.is_layout_rtl() and app.left_btn.global_position.x < app.right_btn.global_position.x, "the button for left stands on the left")
	expect(not app.strength.is_layout_rtl(), "the slider fills up to the right, as it is drawn")
	app.data["lang"] = "en"
	app.rebuild()
	await _frames(2)


## Press Shoot after a hint without touching anything: what was said happens.
func hints_come_true() -> void:
	var seen := {}
	for seed_ in 7:
		app.qa_reset(seed_)
		if app.is_mine():  # another opening each time, so that these are different boards
			app.on_slide(22.0 + seed_ * 4.0)
			app.on_aim(0.3 - seed_ * 0.1)
			app.on_go()
		for _k in 14:
			if not app.is_mine():
				break
			app.on_hint()
			var said: String = app.said
			seen[said] = seen.get(said, 0) + 1
			var t = Table.from_dict(app.table.to_dict())
			t.strike(app._to_board(app.x), app.angle, app.power)
			t.sim.finish()
			t.settle()
			var d: Dictionary = t.last
			var ok := false
			match said:
				"win":
					ok = t.over and t.winner == 0
				"cover":
					ok = d["queen"] == "covered"
				"queen":
					ok = d["queen"] == "up"
				"two":
					ok = d["own"] >= 2
				"bank", "in":
					ok = d["own"] == 1 and d["again"]
				"break", "none":
					ok = d["own"] == 0 or d["foul"] or d["kept"]
			expect(ok, "the hint said %s and the stroke did %s" % [said, str(d)])
			if not app.board.goal.is_empty():
				expect(t.sim.fell.is_empty() or app.board.goal[0] in t.sim.fell, "the ring is round a piece that goes down")
			app.on_go()
	print("hints: ", seen)
	expect(seen.get("in", 0) > 10 and seen.has("queen") and seen.has("cover"), "many kinds of hints")


func taking_back() -> void:
	app.qa_mode("mid")
	expect(app.back_btn.disabled, "nothing to take back")
	app.on_slide(30.0)
	app.on_aim(0.3)
	app.on_strength(70.0)
	var was: Dictionary = app.table.to_dict()
	var line := [app.x, app.angle, app.power]
	app.on_go()
	if not app.is_mine():
		app.qa_mode("mid")
		return
	expect(app.table.to_dict() != was, "something has happened")
	app.on_back()
	expect(app.table.to_dict() == was and [app.x, app.angle, app.power] == line, "everything lies where it lay, with the same line and strength")
	expect(not app.board.tracks.is_empty() and app.board.tracks[0][0] == 0, "the lines of the player's stroke are in the powder")
	expect(app.sentence.text.begins_with("All back"), "and it is said")
	app.on_go()
	var once: Dictionary = app.table.to_dict()
	app.on_back()
	app.on_go()
	expect(app.table.to_dict() == once, "the same stroke again does the same, and so does the answer")
	for _k in 20:
		if app.is_mine():
			app.on_hint()
			app.on_go()
	expect(app.data["back"].size() <= app.KEEP, "no more than %d are kept" % app.KEEP)


func counting() -> void:
	app.qa_mode("won")
	var t = app.table
	expect(app.data["points"] == [5 + t.points, 3] and app.data["boards"] == 32, "the board is added")
	app._count_up()
	expect(app.data["points"] == [5 + t.points, 3], "only once")
	app.persist()
	var saved := Save.read()
	expect(saved["counted"] and saved["points"] == [5 + t.points, 3], "and saved")
	await _start(saved)
	expect(app.phase == "over" and app.data["points"] == [5 + t.points, 3] and app.data["boards"] == 32 and app.go_btn.text == "Result", "after closing it is still counted once")
	expect(app.back_btn.disabled, "a board that counts cannot be taken back")
	app.on_go()
	expect(app.sheets.open_name == "BoardSheet" and get_nodes_in_group("worth_row").size() == 2, "what it was worth is shown")
	app.sheet_layer.find_child("NextButton", true, false).pressed.emit()
	await _frames()
	expect(app.table.strokes <= 200 and app.data["points"] == [5 + t.points, 3] and not app.data["counted"], "the next board")
	app.qa_mode("matchend")
	expect(app.is_match_over() and app.data["record"]["homi"] == [7, 12], "twelve points: the match is over and in the record")
	app.sheet_layer.find_child("NextButton", true, false).pressed.emit()
	await _frames()
	expect(app.data["points"] == [0, 0] and app.data["record"]["homi"] == [7, 12] and (app.table.breaker == 0), "a new match from nothing")


func two_players() -> void:
	app.qa_mode("mid")
	app.data["next_who"] = "two"
	app.data["next_target"] = 1
	app.new_match()
	expect(app.is_mine() and not app.board.turned and app.sentence.text.begins_with("Player 1 plays."), "player 1 begins")
	app.on_aim(0.0)
	app.on_strength(0.0)
	app.on_go()
	expect(app.table.turn == 1 and app.is_mine() and app.board.turned, "then the board is turned round for player 2")
	app.on_slide(20.0)
	app.on_aim(0.2)
	app.on_strength(80.0)
	var see: Vector2 = app.board.guide["line"][1]
	app.on_go()
	var track: PackedVector2Array = app.board.tracks[0][1]
	var struck := Vector2(74, 74) - see
	var near := INF
	for p in track:
		near = minf(near, p.distance_to(struck))
	expect(near < 2.5, "player 2's striker went where the line went (%.1f)" % near)
	await _start(Save.read())
	expect(app.is_two(), "and it goes on after closing")
	for _k in 12:
		if app.phase == "over":
			break
		app.on_hint()
		var goal: Array = app.board.goal.duplicate()
		if not goal.is_empty():
			var t2 = Table.from_dict(app.table.to_dict())
			t2.strike(app._to_board(app.x), app.angle, app.power)
			t2.sim.finish()
			expect(goal[0] in t2.sim.fell and t2.sim.pos[goal[0]].distance_to(Sim.pockets()[goal[1]]) < 0.1, "side %d: the ringed piece goes to the ringed corner" % app.table.turn)
		app.on_go()
	if app.can_go_back():
		var who: int = app.data["back"][-1]["board"]["turn"]
		app.on_back()
		expect(app.table.turn == who and app.sentence.text.begins_with("Player %d plays." % (who + 1)), "taking back says whose stroke it is")


func alone() -> void:
	app.qa_mode("alone")
	var strokes: int = app.table.strokes
	app.on_aim(0.05)
	app.on_go()
	app.on_back()
	expect(app.table.strokes == strokes + 1, "alone a stroke that is taken back still counts")
	app.data["best"] = 0
	var n := 0
	while app.phase != "over" and n < 300:
		app.on_hint()
		app.on_go()
		n += 1
	expect(app.phase == "over" and app.data["best"] == app.table.strokes, "alone: cleared, and the strokes are the best so far (%d)" % app.table.strokes)
	expect(app.sentence.text == "The board is clear. Strokes: %d." % app.table.strokes, "and said")


## The app is closed while the discs are moving: no way out of a bad stroke, and no stroke is lost.
func closing() -> void:
	app.qa_mode("mid")
	app.on_aim(-0.4)
	var t = Table.from_dict(app.table.to_dict())
	t.strike(app.x, app.angle, app.power)
	t.sim.finish()
	t.settle()
	app.instant = false
	app.on_go()
	await _frames(3)
	expect(app.phase == "roll", "the discs are moving")
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var saved := Save.read()
	expect(saved["shot"].size() == 3 and saved["board"]["strokes"] == t.strokes - 1, "the stroke was saved before it was played")
	await _start(saved)
	expect(app.table.strokes >= t.strokes and app.data["shot"].is_empty(), "it has been played to its end")
	if t.last["again"]:
		expect(app.table.to_dict() == t.to_dict(), "exactly as it would have been")
	else:
		app.on_back()
		expect(app.table.strokes == t.strokes - 1, "and can be taken back")


## Settings may be changed while discs are moving: the save keeps the board from before the stroke.
func settings_meanwhile() -> void:
	app.qa_mode("hintqueen")
	var was: Dictionary = app.table.to_dict()
	var t = Table.from_dict(was)
	t.strike(Save.exact(app.x), Save.exact(app.angle), Save.exact(app.power))
	t.sim.finish()
	t.settle()
	expect(t.last["queen"] == "up", "a stroke that takes the queen")
	app.instant = false
	app.on_go()
	var until := Time.get_ticks_msec() + 9000
	while not Sim.QUEEN in app.table.sim.fell and app.phase == "roll" and Time.get_ticks_msec() < until:
		await process_frame
	app.sheets._choose("guide", "short", "Guide_short")
	app.sheets._set_look("night")
	expect(app.phase == "roll", "the discs are still moving")
	var saved := Save.read()
	expect(saved["board"] == was and saved["shot"].size() == 3 and saved["guide"] == "short" and saved["points"] == [5, 3], "the board from before, the stroke and the new settings")
	await _start(saved)
	expect(app.table.to_dict() == t.to_dict(), "and the stroke ends as it would have")
	app.data["guide"] = "long"
	app.instant = false
	app.on_hint()
	app.on_slide(20.0)
	app.on_aim(1.0)
	app.on_strength(10.0)
	for _k in 120:
		await process_frame
	expect(app.angle == 1.0 and absf(app.power - 0.1) < 0.001 and app.said == "", "a hint that comes late changes nothing")
	app.instant = true


func moving_pictures() -> void:
	app.qa_mode("mid")
	app.on_hint()
	var t = Table.from_dict(app.table.to_dict())
	t.strike(app.x, app.angle, app.power)
	t.sim.finish()
	t.settle()
	app.instant = false
	app.on_go()
	app.on_go()
	expect(app.data["back"].size() == 1, "a second tap in a hurry does nothing")
	var until := Time.get_ticks_msec() + 20000
	while app.phase == "roll" and Time.get_ticks_msec() < until:
		await process_frame
	expect(app.table.to_dict() == t.to_dict(), "what is seen ends where the sums end")
	until = Time.get_ticks_msec() + 30000
	while not app.is_mine() and app.phase != "over" and Time.get_ticks_msec() < until:
		await process_frame
	expect(app.is_mine() or app.phase == "over", "and the other one answers in time")
	app.instant = true
	app._run += 1


func random_moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	app.qa_reset(3)
	var boards := 0
	for n in 600:
		if app.phase == "over":
			boards += 1
			if app.is_match_over():
				app.data["next_who"] = Save.WHO[rng.randi_range(0, 4)]
				app.data["next_target"] = Save.TARGETS[rng.randi_range(0, 2)]
				app.new_match()
			else:
				app.next_board()
			continue
		match rng.randi_range(0, 9):
			0:
				app.on_slide(rng.randf_range(0, 74))
			1:
				app.on_aim(rng.randf_range(-3.2, 3.2))
			2:
				app.on_back()
			3:
				app.on_strength(rng.randf_range(0, 100))
			4:
				app.on_go()
			_:
				app.on_hint()
				app.on_go()
		if n % 15 == 0:
			var saved := Save.read()
			expect(app.phase == "over" or app.is_mine(), "move %d: it is somebody's turn" % n)
			expect(Table.from_dict(app.table.to_dict()) != null, "move %d: a board that can be saved" % n)
			expect(saved["points"] == app.data["points"] and saved["who"] == app.data["who"], "move %d: what is saved is what is played" % n)
	expect(boards >= 8, "many boards were played (%d)" % boards)
