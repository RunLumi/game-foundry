extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Moving on a large board, with real input events on the real scene:
##   - squares are at least 44 px, larger with Larger text, and nothing leaves the screen;
##   - a drag moves the board and never digs, flags or chords, not even when it began as a hold;
##     a tap still digs, a hold still flags;
##   - the board stops at its edges; pinching changes the squares within limits and stays put;
##   - the map shows every square, a tap on it goes there without a dig, a hint leaves it;
##   - the first dig is laid out on a thread, taps wait for it, and leaving the board drops it;
##   - a small board does not move and has no map key;
##   - an old save with three board sizes loads; the size of the squares is kept.
const Display = preload("res://scripts/kit/display.gd")
const R = preload("res://scripts/rules.gd")
const SAVE := "user://mine_sweep_v1.json"
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(390, 844)]
var checks := 0
var failures := 0
var scene: Node = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: board moves watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _mouse(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e)


func _move(at: Vector2, by: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.relative = by
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(e)


func _touch(index: int, at: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.pressed = down
	e.position = at
	root.push_input(e)


func _slide(index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	root.push_input(e)


func _drag(from: Vector2, by: Vector2, steps: int = 6) -> void:
	_mouse(from, true)
	for k in steps:
		_move(from + by * (k + 1) / steps, by / steps)
	_mouse(from + by, false)


func _wipe() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _window() -> Rect2:
	return scene.board.root.get_global_rect()


## The middle of a hidden square well inside the window.
func _hidden_spot() -> int:
	var inner := _window().grow(-50.0)
	for i in scene.board.cells.size():
		if int(scene.st["cells"][i]) == R.HIDDEN and inner.has_point(scene.board.cell(i).get_global_rect().get_center()):
			return i
	return -1


func _run() -> void:
	Display.clear_saved()
	_wipe()
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	scene = load("res://scenes/main.tscn").instantiate()
	root.size = SIZES[0]
	root.add_child(scene)
	await _settle(5)
	await _fit()
	await _dragging()
	await _stopping()
	await _places()
	await _pinching()
	await _the_map()
	await _on_a_thread()
	await _endings()
	await _small_and_saves()
	scene.queue_free()
	await _settle()
	Display.clear_saved()
	_wipe()
	print("board moves checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _fit() -> void:
	for large_text in [false, true]:
		Display.set_large_text(large_text)
		for size in SIZES:
			root.size = size
			for mode in ["classic", "expert", "expert_map", "expert_drag"]:
				scene.qa_mode(mode)
				Display.apply(scene)
				await _settle(4)
				var tag := "%s %s%s" % [mode, size, " larger text" if large_text else ""]
				var view := Rect2(Vector2.ZERO, Vector2(size)).grow(0.6)
				var out: Array[String] = []
				for node in scene.page.find_children("*", "Control", true, false):
					var c := node as Control
					if c.is_visible_in_tree() and c.size.x > 0.0 and not scene.board.root.field.is_ancestor_of(c) and c != scene.board.root.field \
							and not view.encloses(c.get_global_rect()):
						out.append("%s %s" % [c.name, c.get_global_rect()])
				expect(out.is_empty(), "%s: every control on the screen: %s" % [tag, out.slice(0, 3)])
				expect(not scene.scroll.get_v_scroll_bar().visible, "%s: the page itself does not scroll" % tag)
				expect(scene.map_btn.visible and scene.map_btn.size.x >= 44.0 and scene.map_btn.size.y >= 44.0, "%s: the map key is there, 44 px" % tag)
				var px: float = scene.board.cs
				if mode == "expert_map":
					expect(_window().grow(1.0).encloses(scene.board.root.field.get_global_rect()), "%s: the map shows every square" % tag)
					expect(scene.board.root.open_sides().is_empty(), "%s: no arrow beside the whole board" % tag)
				else:
					expect(px >= (54.0 if large_text else 44.0), "%s: squares keep finger size (%.1f)" % [tag, px])
					expect(scene.board.root.can_move(), "%s: the board can move" % tag)
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = SIZES[0]
	await _settle(3)


func _dragging() -> void:
	scene.qa_mode("expert")
	scene.instant = true
	await _settle()
	var board = scene.board
	var before := R.key(scene.st)
	var at: Vector2 = board.root.field.position
	for by in [Vector2(-90, -60), Vector2(70, 110), Vector2(0, -200)]:
		_drag(_window().get_center(), by)
		await _settle(1)
	expect(R.key(scene.st) == before, "a drag changes no square")
	expect(board.root.field.position != at, "a drag moves the board")
	# A hold that turns into a drag flags nothing.
	var c = board.cell(_hidden_spot())
	var p: Vector2 = c.get_global_rect().get_center()
	_mouse(p, true)
	c.advance_hold(0.2)
	_move(p + Vector2(0, -30), Vector2(0, -30))
	c.advance_hold(1.0)
	_mouse(p + Vector2(0, -30), false)
	await _settle(1)
	expect(R.key(scene.st) == before, "a hold that turns into a drag flags nothing")
	# The edges hold.
	for by in [Vector2(3000, 3000), Vector2(-6000, -6000)]:
		_drag(_window().get_center(), by, 3)
		var f: Rect2 = board.root.field.get_global_rect()
		expect(f.position.x <= _window().position.x + 0.5 and f.end.x >= _window().end.x - 0.5
			and f.position.y <= _window().position.y + 0.5 and f.end.y >= _window().end.y - 0.5, "no empty space beside the board")
		expect(board.root.open_sides() == ([Vector2.RIGHT, Vector2.DOWN] if by.x > 0 else [Vector2.LEFT, Vector2.UP]), "arrows only where the board goes on (%s)" % str(board.root.open_sides()))
	expect(R.key(scene.st) == before, "long drags change no square")
	# Tap and hold still work after all that, a tap with a small tremble too.
	board.go_to(R.size(scene.st) / 2)
	await _settle(1)
	var i := _hidden_spot()
	p = board.cell(i).get_global_rect().get_center()
	_mouse(p, true)
	board.cell(i).advance_hold(0.5)
	_mouse(p, false)
	await _settle(1)
	expect(int(scene.st["cells"][i]) == R.FLAG, "a hold flags")
	_mouse(p, true)
	board.cell(i).advance_hold(0.5)
	_mouse(p, false)
	await _settle(1)
	expect(int(scene.st["cells"][i]) == R.HIDDEN, "a second hold lifts the flag")
	p = board.cell(i).get_global_rect().get_center()
	_mouse(p, true)
	_move(p + Vector2(4, 3), Vector2(4, 3))
	_mouse(p + Vector2(4, 3), false)
	await _settle(1)
	expect(int(scene.st["cells"][i]) == R.OPEN, "a tap with a small tremble digs")


## A finger on a board that still moves stops it and does nothing else; a hold that would dig
## waits for the finger to lift, so it can still become a drag.
func _stopping() -> void:
	scene.qa_mode("expert")
	await _settle()
	var board = scene.board
	var view = board.root
	board.go_to(R.size(scene.st) - 56)   # squares nobody has touched
	var before := R.key(scene.st)
	view._speed = Vector2(0, -400)
	view.set_process(true)
	var i := _hidden_spot()
	var p: Vector2 = board.cell(i).get_global_rect().get_center()
	_mouse(p, true)
	expect(not view.is_moving(), "a touch stops a thrown board")
	_mouse(p, false)
	await _settle(1)
	expect(R.key(scene.st) == before, "and digs nothing")
	scene.set_flag_mode(true)
	i = _hidden_spot()
	p = board.cell(i).get_global_rect().get_center()
	_mouse(p, true)
	board.cell(i).advance_hold(0.6)
	expect(R.key(scene.st) == before, "in Flag mode a hold waits for the finger")
	_move(p + Vector2(0, -40), Vector2(0, -40))
	_mouse(p + Vector2(0, -40), false)
	await _settle(1)
	expect(R.key(scene.st) == before, "a drag after a full hold digs nothing")
	i = _hidden_spot()
	p = board.cell(i).get_global_rect().get_center()
	_mouse(p, true)
	board.cell(i).advance_hold(0.6)
	_mouse(p, false)
	await _settle(1)
	expect(int(scene.st["cells"][i]) == R.OPEN, "lifting the finger digs")
	scene.set_flag_mode(false)


## The board opens where the player left it, and the map gives the place back.
func _places() -> void:
	scene.qa_mode("expert")
	await _settle()
	var view = scene.board.root
	_drag(_window().get_center(), Vector2(3000, 3000), 3)
	var place: Vector2 = view.field.position
	scene.toggle_map()
	await _settle(1)
	scene.toggle_map()
	expect(view.field.position == place, "closing the map returns to the same place (%s, %s)" % [place, view.field.position])
	scene.start_board(4, false, true)
	await _settle(1)
	var middle: Vector2 = (view.size - view.field.size) / 2.0
	expect(view.field.position.distance_to(middle) < 2.0, "a new board begins in the middle")
	scene.tap_cell(0)
	_drag(_window().get_center(), Vector2(-3000, -3000), 3)
	scene.retry()
	await _settle(1)
	expect(_window().grow(1.0).encloses(scene.board.cell(0).get_global_rect()), "a retry shows the first dig")
	scene.toggle_map()
	scene.hint()
	expect(scene.map_btn.icon_kind == "map" and scene.status.text == "The lit square is safe.", "a hint from the map redraws the key and the status")
	scene.persist()
	var last: int = scene.last_open
	var again: Node = load("res://scenes/main.tscn").instantiate()
	var first := scene
	first.visible = false
	root.add_child(again)
	await _settle(5)
	scene = again
	expect(R.is_large(scene.level) and _window().grow(1.0).encloses(scene.board.cell(last).get_global_rect()), "a board that is resumed opens at the last move")
	again.queue_free()
	scene = first
	scene.visible = true
	await _settle()


func _pinching() -> void:
	scene.qa_mode("expert")
	await _settle()
	var board = scene.board
	var before := R.key(scene.st)
	var mid := _window().get_center()
	for spread in [[40.0, 90.0], [90.0, 20.0], [20.0, 300.0]]:
		_touch(0, mid - Vector2(spread[0], 0), true)
		_touch(1, mid + Vector2(spread[0], 0), true)
		var px: float = board.cs
		for k in 5:
			var d: float = lerpf(spread[0], spread[1], (k + 1) / 5.0)
			_slide(0, mid - Vector2(d, 0))
			_slide(1, mid + Vector2(d, 0))
		_touch(0, mid, false)
		_touch(1, mid, false)
		expect((board.cs > px) == (spread[1] > spread[0]) or board.cs in [board.ZOOM_MIN, board.ZOOM_MAX], "a pinch changes the squares (%.1f to %.1f)" % [px, board.cs])
		expect(board.cs >= board.ZOOM_MIN and board.cs <= board.ZOOM_MAX, "within limits (%.1f)" % board.cs)
	expect(R.key(scene.st) == before, "a pinch changes no square")
	expect(board.zoom > 0.0, "the size is the player's")
	board.zoom = 50.0
	scene.persist()
	scene._load()
	expect(is_equal_approx(scene.saved_zoom, 50.0), "the size of the squares is saved")
	board.zoom = 0.0
	board.layout()


func _the_map() -> void:
	scene.qa_mode("expert")
	await _settle()
	var board = scene.board
	scene.toggle_map()
	await _settle(1)
	expect(board.map_on, "the key opens the map")
	var before := R.key(scene.st)
	var target := R.size(scene.st) - 20
	var p: Vector2 = board.cell(target).get_global_rect().get_center()
	_mouse(p, true)
	_mouse(p, false)
	await _settle(1)
	expect(not board.map_on and R.key(scene.st) == before, "a tap on the map digs nothing and leaves it")
	expect(_window().encloses(board.cell(target).get_global_rect()), "the board is where the tap was")
	scene.toggle_map()
	board.cell(target).held.emit()
	expect(not board.map_on and R.key(scene.st) == before, "a hold on the map flags nothing")
	scene.toggle_map()
	scene.hint()
	await _settle(1)
	expect(not board.map_on and _window().encloses(board.cell(scene.hint_cell).get_global_rect()), "a hint shows its square")
	scene.toggle_map()
	scene.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not board.map_on, "Back leaves the map")
	board.cell(0).grab_focus()
	await _settle(1)
	expect(_window().encloses(board.cell(0).get_global_rect()), "the board follows the keyboard focus")


func _on_a_thread() -> void:
	scene.qa_reset(9, 4)
	scene.instant = false
	scene.tap_cell(200)
	expect(scene.dealing and scene.st["phase"] == "ready", "the first dig is laid out on a thread")
	scene.tap_cell(5)
	scene.hold_cell(5)
	expect(scene.undo_stack.is_empty(), "taps wait for the board")
	var guard := 0
	while scene.dealing and guard < 2000:
		guard += 1
		await process_frame
	expect(scene.st["phase"] == "play" and int(scene.st["first"]) == 200 and bool(scene.st["guess_free"]), "then the dig opens where the finger was")
	expect(scene.st["mines"] == R.generate(4, int(scene.st["seed"]), 200)["mines"], "the thread's board is the board of this number")
	scene.start_board(3, false, true)
	scene.tap_cell(100)
	scene.start_board(0, false, false)
	for k in 60:
		await process_frame
	expect(scene.level == 0 and scene.st["phase"] == "ready" and not scene.dealing, "a board that was left is dropped")
	scene.instant = true


func _endings() -> void:
	scene.qa_mode("expert_win")
	await _settle(4)
	expect(scene.st["phase"] == "won" and scene.board.map_on, "a won large board is shown whole")
	expect(scene.sheets.is_open(), "the end sheet opens")
	var n: int = scene.finished
	scene.qa_mode("expert_lose")
	await _settle(4)
	expect(scene.st["phase"] == "lost" and scene.finished == n + 1, "a lost board counts as finished")
	scene.undo()
	for m in scene.st["mines"]:
		if int(scene.st["cells"][m]) == R.HIDDEN:
			scene.instant = true
			scene.tap_cell(int(m))
			break
	expect(scene.st["phase"] == "lost" and scene.finished == n + 1, "once, also after an undo")
	await _settle(2)
	scene.qa_mode("expert_drag")
	scene.set_language("de")
	scene.sheets.close_sheets()
	await _settle(5)
	expect(scene.status.text == I18n.t("Drag to move the board."), "the drag tip shows after a language change (%s)" % scene.status.text)
	scene.set_language("en")
	scene.qa_mode("expert_lose")
	await _settle(2)
	scene.sheets.close_sheets()
	scene.look_at_board()
	if scene.hint_cell >= 0:
		expect(_window().encloses(scene.board.cell(scene.hint_cell).get_global_rect()), "the safe square is in view")


func _small_and_saves() -> void:
	scene.qa_mode("adv_mid")
	await _settle(3)
	expect(not scene.map_btn.visible and not scene.board.root.can_move(), "a small board does not move and has no map key")
	var before := R.key(scene.st)
	var at: Vector2 = scene.board.root.field.position
	_drag(_window().get_center(), Vector2(80, 60))
	expect(scene.board.root.field.position == at, "a drag leaves a small board in place")
	scene.qa_reset(7, 2)
	await _settle(1)
	var c = scene.board.cell(30)
	var p: Vector2 = c.get_global_rect().get_center()
	scene.drag_tips = 3
	_touch(1, _window().position + Vector2(5, 5), true)
	_touch(0, p, true)
	_mouse(p, true)
	_mouse(p, false)
	_touch(0, p, false)
	_touch(1, _window().position + Vector2(5, 5), false)
	await _settle(1)
	expect(scene.st["phase"] == "play" and scene.drag_tips == 3, "on a small board a resting second finger does not take the tap")
	scene.save_data({"level": 1, "board_no": [4, 5, 6], "cleared": [3, 2, 1], "coach": 3})
	scene._load()
	expect(scene.board_no == [4, 5, 6, 1, 1] and scene.cleared == [3, 2, 1, 0, 0], "a save with three sizes loads (%s %s)" % [scene.board_no, scene.cleared])
	expect(scene.cleared_total() == 6 and before != "", "its boards still count")
