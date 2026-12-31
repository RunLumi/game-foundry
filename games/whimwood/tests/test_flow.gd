extends SceneTree
## A picture from the first launch to the last piece through main.gd's own moves: choosing, tapping,
## dragging, wrong places, hints, drawers, the lid, a new cut, leaving and coming back.

const Save = preload("res://scripts/save.gd")
const Cut = preload("res://scripts/cut.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Sorting = preload("res://scripts/sorting.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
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
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	_run.call_deferred()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _k in 4:
		await process_frame


func _close() -> void:
	app.queue_free()
	await process_frame


func _home(id: int) -> Vector2:
	return app._cut["pieces"][id]["home"]


## A real press, stroke and release on the drawer.
func _touch(kind: int, at: Vector2) -> void:
	var e: InputEventMouse
	if kind == 1:
		e = InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
	else:
		e = InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = kind == 0
	e.position = at - app.drawer.global_position
	app.drawer._gui_input(e)


func _run() -> void:
	Display.clear_saved()
	if FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(390, 844)
	await _open()
	await first_launch()
	await tapping()
	await dragging()
	await hints_only()
	sorting()
	await coming_back()
	await lid()
	await every_picture()
	await review_findings()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func first_launch() -> void:
	expect(app.board.is_set.size() == Cut.count("small") - 8, "the first launch leaves eight pieces")
	expect(app.here == 1 and app.loose(1).size() == 3, "it opens on the figures")
	expect(app.sentence.text.begins_with("Tap a piece"), "it says how to play")
	for _k in 8:
		app.on_pick(app.loose(app.here)[0])
		app.on_board(_home(app.chosen))
	expect(app.is_done(), "eight pieces later it is finished")
	expect(app.times_done(0, "small") == 1 and app.data["finished"] == 1, "and counted once")
	expect(not app.drawer_row.visible and app.next_btn.visible, "the drawers leave, Next picture is offered")
	expect(app.sentence.text == Gallery.PICTURES[0]["line"], "the picture has the last word")
	var before: int = app.seed_no
	app.on_hint()
	expect(not app.is_done() and app.board.is_set.is_empty() and app.seed_no != before, "New cut saws the same picture again")
	expect(app.times_done(0, "small") == 1, "a new cut keeps the star")


func tapping() -> void:
	app.qa_reset(5)
	expect(app.board.is_set.is_empty() and app.here == 0, "a fresh picture starts with the rim")
	app.on_board(Vector2(150, 200))
	expect(app.said == "nothing" and app.board.is_set.is_empty(), "a tap without a piece asks for one")
	var id: int = app.loose(0)[0]
	app.on_pick(id)
	expect(app.chosen == id, "a tap chooses a piece")
	app.on_pick(id)
	expect(app.chosen == -1, "a second tap puts it down")
	app.on_pick(id)
	var h := _home(id)
	app.on_board(Vector2(fmod(h.x + 150.0, 300.0), fmod(h.y + 200.0, 400.0)))
	expect(app.said == "wrong" and app.board.is_set.is_empty() and app.chosen == id and id in app.loose(0), "a wrong place sends it back, still chosen")
	app.on_board(h)
	expect(app.board.is_set.has(id) and app.chosen == -1, "the right place takes it")
	app.set_piece(id)
	expect(app.board.is_set.size() == 1, "a piece is set once")
	# No piece can be set anywhere but at home, for every pair of pieces.
	var wrongs := 0
	for a in app._cut["pieces"].size():
		for b in app._cut["pieces"].size():
			if a != b and not app.board.is_set.has(a) and _home(a).distance_to(_home(b)) > 60.0:
				app.chosen = a
				app.on_board(_home(b))
				if app.board.is_set.has(a):
					wrongs += 1
	expect(wrongs == 0, "no piece fits another piece's place (%d did)" % wrongs)
	app._put_down()


func dragging() -> void:
	app.qa_reset(6)
	for _k in 3:
		await process_frame
	var id: int = app.drawer.ids[0]
	var from: Vector2 = app.drawer.spot(id)
	_touch(0, from)
	_touch(1, from + Vector2(2, -14))
	expect(app.hand.visible and app.chosen == id and app.drawer.gone == id, "an upward stroke takes the piece out")
	var goal: Vector2 = app.board.global_position + Vector2(7, 7) + _home(id) * app.board.unit - app.hand.ABOVE
	_touch(1, goal)
	expect(app.hand.global_position.distance_to(goal + app.hand.ABOVE) < 0.5, "the hand follows, above the finger")
	_touch(2, goal + Vector2(6, -5))
	expect(app.board.is_set.has(id) and not app.hand.visible, "dropped near its place it is set")
	id = app.drawer.ids[0]
	from = app.drawer.spot(id)
	_touch(0, from)
	_touch(1, from + Vector2(0, -20))
	_touch(2, Vector2(-500, -500))
	expect(not app.board.is_set.has(id) and id in app.loose(0) and not app.hand.visible and app.drawer.gone == -1, "dropped outside it is back in the drawer")
	_touch(0, from)
	_touch(1, from + Vector2(-60, 3))
	expect(app.drawer.offset > 40.0 and not app.hand.visible, "a sideways stroke pushes the drawer along")
	_touch(2, from + Vector2(-60, 3))
	var set_before: int = app.board.is_set.size()
	from = app.drawer.spot(id)
	_touch(0, from)
	app.drawer._process(0.4)
	expect(app.hand.visible, "holding still takes a piece out too")
	app.sheets.open_menu()
	expect(not app.hand.visible and app.drawer.gone == -1 and app.board.is_set.size() == set_before, "a sheet that opens puts it back")
	app.sheets.close_sheets()


func hints_only() -> void:
	app.qa_reset(7)
	app.on_hint()
	expect(app.board.marked >= 0 and app.board.is_set.is_empty(), "the first press only marks the place")
	var id: int = app.board.marked
	app.on_board(_home(id))
	expect(app.board.is_set.has(id) and app.board.marked == -1, "a marked place can be tapped")
	var presses := 0
	while not app.is_done() and presses < 500:
		app.on_hint()
		presses += 1
	expect(app.is_done() and presses == 2 * (Cut.count("middle") - 1), "a picture can be finished with Hint alone (%d presses)" % presses)


func sorting() -> void:
	for size_name in Cut.ORDER:
		QaStage.stage(app, "umbrellas", size_name, 12, 0)
		var seen := {}
		for d in Sorting.DRAWERS:
			for i in app.loose(d):
				expect(not seen.has(i), "piece %d lies in one drawer" % i)
				seen[i] = d
				var p: Dictionary = app._cut["pieces"][i]
				expect((d == 1) == (p["figure"] != "") and (d == 0) == (p["edge"] and p["figure"] == ""), "piece %d lies in the right drawer" % i)
		expect(seen.size() == Cut.count(size_name), size_name + ": every piece lies in a drawer")
		expect(app.loose(2).size() <= 8 and app.loose(3).size() <= 8 and app.loose(4).size() <= 8, "never more than eight in a tone drawer")
		app.open_drawer(4)
		expect(app.drawer.ids.size() == app.loose(4).size(), "the open drawer shows its pieces")


func coming_back() -> void:
	app.qa_reset(8)
	app.qa_play_moves(9)
	var set_: Array = app.board.is_set.keys()
	set_.sort()
	var cut := str(app._cut)
	app.open_picture(3, "large")
	app.qa_play_moves(2)
	app.open_picture(0, "middle")
	var again: Array = app.board.is_set.keys()
	again.sort()
	expect(again == set_ and str(app._cut) == cut, "another picture in between: the same cut, the same pieces")
	await _close()
	await _open()
	again = app.board.is_set.keys()
	again.sort()
	expect(again == set_ and str(app._cut) == cut, "after a restart too")
	var backup := Save.backup(app.data)
	app.on_hint()
	app.on_hint()
	expect(app.adopt_backup(backup) and app.board.is_set.size() == 9, "a backup brings it back")
	expect(not app.adopt_backup("not a backup") and app.board.is_set.size() == 9, "other text changes nothing")


func lid() -> void:
	app.qa_reset(9)
	app.on_picture()
	expect(app.board.peek, "Picture shows the lid")
	app.on_board(Vector2(10, 10))
	expect(not app.board.peek, "a tap takes it away")
	app.data["lid"] = false
	app.settings_changed()
	app.on_picture()
	expect(not app.board.peek and app.picture_btn.disabled, "title only: no picture to look at")
	app.sheets.open_shelf()
	var boxes: Array = app.sheet_layer.find_children("box_*", "Button", true, false)
	expect(boxes.size() == Gallery.count(), "the shelf has every picture")
	expect(boxes[1].tex == null, "title only: the lid of an unfinished picture is plain")
	app.sheets.close_sheets()
	app.data["lid"] = true


func every_picture() -> void:
	for i in Gallery.count():
		app.open_picture(i, "small", true)
		expect(app.board.tex != null and app.board.tex.get_width() == 1024 and app.board.tex.get_height() == 1365, "picture %d is there" % i)
		for s in Gallery.PICTURES[i]["shapes"]:
			expect(Cut.Figures.OUTLINES.has(s), "figure %s exists" % s)
		expect((Gallery.PICTURES[i]["shapes"] as Array).size() == 6, "six figures")
		app.on_hint()
		app.on_hint()
		expect(app.board.is_set.size() == 1, "picture %d can be played" % i)
	await process_frame


## What an independent review found on 2026-12-31, so that it stays fixed.
func review_findings() -> void:
	# Starting again asks first once a piece is set.
	QaStage.stage(app, "umbrellas", "middle", 4, 12)
	app.sheets.open_menu()
	_press("RestartButton")
	expect(app.board.is_set.size() == 12 and app.sheets.open_name == "RestartSheet", "starting again asks first")
	expect(app.sheets.back() and app.sheets.open_name == "MenuSheet", "Back goes to the menu")
	_press("RestartButton")
	_press("RestartYes")
	expect(app.board.is_set.is_empty() and app.sheet_layer.get_child_count() == 0, "and then starts again")
	# A hint's mark stays while its piece is tapped or carried.
	app.on_hint()
	var id: int = app.board.marked
	app.on_pick(id)
	expect(app.board.marked == id and app.chosen == id, "tapping the marked piece keeps the mark")
	for _k in 3:
		await process_frame
	var from: Vector2 = app.drawer.spot(id)
	_touch(0, from)
	_touch(1, from + Vector2(0, -30))
	expect(app.hand.visible and app.board.marked == id, "carrying the marked piece keeps the mark")
	_touch(2, app.board.global_position + Vector2(7, 7) + _home(id) * app.board.unit - app.hand.ABOVE)
	expect(app.board.is_set.has(id) and app.board.marked == -1, "set, the mark is gone")
	# A slow tap is a tap, and the drawer stays where it is.
	app.open_drawer(0)
	app.drawer.offset = 90.0
	app.drawer.queue_redraw()
	id = app.drawer.at(Vector2(100, 40))
	for wanted in [id, -1]:
		_touch(0, app.drawer.global_position + Vector2(100, 40))
		app.drawer._process(0.5)
		_touch(2, app.drawer.global_position + Vector2(103, 42))
		expect(app.chosen == wanted and app.drawer.offset == 90.0 and not app.hand.visible and app.said == "", "a slow tap chooses, a second one puts down (%d)" % wanted)
	app.open_drawer(0)
	expect(app.drawer.offset == 90.0, "tapping the open drawer's front does not move it")
	# The chosen piece stays in view when the drawer changes its size.
	app.on_pick(app.drawer.ids[0])
	app.drawer.offset = 200.0
	app.drawer._resized()
	expect(app.drawer.offset == 0.0, "the chosen piece is in view again after a new size (%d)" % app.drawer.offset)
	# A cut that has not been touched is not sawn again.
	QaStage.stage(app, "lock", "small", 77, 0)
	app.open_picture(app.index(), "small")
	expect(app.seed_no == 77, "an untouched cut stays")
	# Title only: the board shows no picture either.
	app.data["under"] = "faint"
	app.data["lid"] = false
	app.settings_changed()
	expect(app.board.under == "lines", "title only: no faint picture")
	app.data["under"] = "none"
	app.data["lid"] = true
	# Nothing is laid out again while nothing changes.
	for _k in 8:
		await process_frame
	var sorted := [0]
	app.page.sort_children.connect(func() -> void: sorted[0] += 1)
	for _k in 30:
		await process_frame
	expect(sorted[0] == 0, "a still screen is not laid out again (%d times)" % sorted[0])
	# A finished picture is still on the table after a restart.
	QaStage.stage(app, "umbrellas", "small", 4, Cut.count("small"))
	var cut := str(app._cut)
	await _close()
	await _open()
	expect(app.is_done() and str(app._cut) == cut and app.next_btn.visible, "a finished picture is still there after a restart")
	app.on_next()
	expect(not app.is_done() and app.index() != 0, "and Next picture goes on")
	# The nearly finished first picture comes only once.
	Save.write(Save.defaults())
	await _close()
	await _open()
	expect(app.board.is_set.size() == Cut.count("small") - 8, "a fresh start is nearly finished")
	app.open_picture(0, "small", true)
	await _close()
	await _open()
	expect(app.board.is_set.is_empty(), "started again, it does not finish itself at the next launch")


func _press(node_name: String) -> void:
	(app.sheet_layer.find_child(node_name, true, false) as Button).pressed.emit()
