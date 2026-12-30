extends SceneTree
## Drawing the line on the page with real mouse events through the board's input: strokes lay the line
## through both points, taps slide it, handles turn it or start a new stroke, a canceled press restores
## it, nothing changes after a cut, Undo returns every earlier line, Arabic works the same, and Turn
## keeps the line continuous past upright.
const ShapeBoard = preload("res://scripts/shape_board.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Model = preload("res://scripts/game_state.gd")
const HintLog = preload("res://scripts/hint_log.gd")

const WRITTEN := ["user://good_eye_progress_v1.json", "user://good_eye_progress_v1.json.tmp", "user://settings.json",
	"user://hints.json", "user://daily.json", "user://daily_board.json", "user://milestones.json",
	"user://eye_log.json", "user://display.json", "user://feedback.json"]

var checks: int = 0
var failures: int = 0
var _rng := RandomNumberGenerator.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("draw cut watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	HintLog.clear_all()


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


# ── input ──────────────────────────────────────────────────────────────────
func _button(board: Control, pos: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = pos
	event.canceled = canceled
	board._gui_input(event)


func _motion(board: Control, pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	board._gui_input(event)


func _drag(board: Control, from: Vector2, to: Vector2, canceled: bool = false) -> void:
	_button(board, from, true)
	for i in range(1, 4):
		_motion(board, from.lerp(to, i / 3.0))
	_button(board, to, false, canceled)


func _tap(board: Control, pos: Vector2) -> void:
	_button(board, pos, true)
	_button(board, pos, false)


# ── geometry in page pixels ────────────────────────────────────────────────
func _normal(board: Control) -> Vector2:
	return Vector2.DOWN.rotated(deg_to_rad(board.angle_degrees))


## Distance in page pixels from a point to the line on the page.
func _distance(board: Control, point: Vector2) -> float:
	var normal := _normal(board)
	var foot: Vector2 = board.to_page(normal * board.offset)
	return absf((point - foot).dot(normal))


## A line that the limit clamped sits exactly on the limit, so only a strictly smaller offset counts.
func _within_limit(board: Control) -> bool:
	return absf(board.offset) < ShapeBoard.LIMIT - 0.000001


func _line_state(board: Control) -> Vector2:
	return Vector2(board.angle_degrees, board.offset)


func _same_line(a: Vector2, b: Vector2) -> bool:
	return absf(a.x - b.x) < 0.000001 and absf(a.y - b.y) < 0.000001


func _random_point(board: Control) -> Vector2:
	return Vector2(_rng.randf_range(24.0, board.size.x - 24.0), _rng.randf_range(24.0, board.size.y - 24.0))


func _clear_of_handles(board: Control, point: Vector2) -> bool:
	for end in board.handles():
		if end.distance_to(point) <= ShapeBoard.HANDLE_REACH + 6.0:
			return false
	return true


func _free_point(board: Control) -> Vector2:
	var point := _random_point(board)
	while not _clear_of_handles(board, point):
		point = _random_point(board)
	return point


# ── strokes and taps ───────────────────────────────────────────────────────
## One random stroke: the line must pass through both points while the offset is within the limit.
func _stroke_checks(board: Control, count: int) -> int:
	var clamped := 0
	for i in count:
		var a := _free_point(board)
		var b := _random_point(board)
		if a.distance_to(b) < 30.0:
			continue
		_drag(board, a, b)
		if not _within_limit(board):
			clamped += 1
			continue
		expect(_distance(board, a) < 1.0 and _distance(board, b) < 1.0,
			"a stroke lays the line through both points (%.2f, %.2f px)" % [_distance(board, a), _distance(board, b)])
	return clamped


func _tap_checks(board: Control, count: int) -> void:
	for i in count:
		var angle: float = board.angle_degrees
		var point := _free_point(board)
		_tap(board, point)
		expect(absf(board.angle_degrees - angle) < 0.000001, "a tap keeps the angle")
		if _within_limit(board):
			expect(_distance(board, point) < 1.0, "a tap moves the line under the finger (%.2f px)" % _distance(board, point))


func _strokes_on_boards(scene: Node) -> void:
	var shapes := [Factory.make_level(0), Factory.make_level(56), Factory.make_level(199),
		Factory.make(12345), Factory.make(Model.daily_seed("2026-11-29", 0))]
	var clamped := 0
	var strokes := 0
	for shape in shapes:
		scene.board.set_round(shape)
		clamped += _stroke_checks(scene.board, 40)
		strokes += 40
		_tap_checks(scene.board, 4)
	print("strokes on %d boards: %d attempted, %d clamped at the limit" % [shapes.size(), strokes, clamped])


# ── handles ────────────────────────────────────────────────────────────────
func _handle_checks(scene: Node) -> void:
	for handle in 2:
		scene.board.set_round(Factory.make_level(0))
		scene.board.set_line(25.0, 0.04)
		var board: Control = scene.board
		var ends: PackedVector2Array = board.handles()
		var pivot: Vector2 = ends[1 - handle]
		var inward := (pivot - ends[handle]).normalized()
		var before := _line_state(board)
		_drag(board, ends[handle], ends[handle] + _normal(board) * 60.0)
		if _within_limit(board):
			expect(_distance(board, pivot) < 1.0, "a sideways drag from handle %d turns about the other handle" % handle)
			expect(absf(board.angle_degrees - before.x) > 0.5, "a sideways drag from handle %d changes the angle" % handle)
		scene.board.set_line(25.0, 0.04)
		board = scene.board
		var target: Vector2 = ends[handle] + inward * 100.0 + _normal(board) * 40.0
		_drag(board, ends[handle], target)
		if _within_limit(board):
			expect(_distance(board, ends[handle]) < 1.0 and _distance(board, target) < 1.0,
				"an inward drag from handle %d draws a new stroke through both points" % handle)


## A press at the start and a release at the start after a drag out is a loop, not a new line.
func _loop_and_cancel(scene: Node) -> void:
	scene.board.set_round(Factory.make_level(0))
	scene.board.set_line(35.0, 0.0)
	var board: Control = scene.board
	var centre: Vector2 = board.to_page(_normal(board) * 0.0)
	var before := _line_state(board)
	_tap(board, centre)
	expect(_same_line(_line_state(board), before), "a stroke that starts and ends at the same place leaves the line alone (tap)")
	_button(board, centre, true)
	_motion(board, centre + Vector2(60, 20))
	_motion(board, centre)
	_button(board, centre, false)
	expect(_same_line(_line_state(board), before), "a stroke that starts and ends at the same place leaves the line alone (loop)")

	board.set_line(30.0, 0.03)
	before = _line_state(board)
	var changes := [0]
	var count := func() -> void: changes[0] += 1
	board.line_changed.connect(count)
	var start := _free_point(board)
	_drag(board, start, start + Vector2(90, 40), true)
	expect(_same_line(_line_state(board), before), "a canceled press restores the line")
	expect(changes[0] == 0, "a canceled press is not an undo step")
	board.line_changed.disconnect(count)


func _after_cut(scene: Node) -> void:
	scene.board.set_round(Factory.make_level(0))
	var reference: Dictionary = Factory.reference_solution(0)
	scene.board.set_line(reference["angle"], reference["offset"])
	scene._cut_shape()
	var board: Control = scene.board
	var line := _line_state(board)
	_drag(board, _random_point(board), _random_point(board))
	_tap(board, _random_point(board))
	scene.turn_buttons[0].pressed.emit()
	scene.move_buttons[1].pressed.emit()
	scene.hint_button.pressed.emit()
	scene.undo_button.pressed.emit()
	expect(board.revealed and _same_line(_line_state(board), line), "nothing changes after a cut")


# ── undo ───────────────────────────────────────────────────────────────────
## One random change through the page: stroke, tap, key or hint (a hint is its two presses).
func _random_change(scene: Node) -> void:
	var board: Control = scene.board
	match _rng.randi_range(0, 3):
		0:
			_drag(board, _free_point(board), _random_point(board))
		1:
			_tap(board, _free_point(board))
		2:
			var keys: Array = scene.turn_buttons + scene.move_buttons
			keys[_rng.randi_range(0, keys.size() - 1)].pressed.emit()
		_:
			scene.hint_button.pressed.emit()
			scene.hint_button.pressed.emit()


## Records the line before each change that really changed it.
func _changes(scene: Node, wanted: int) -> Array:
	var history: Array = []
	var guard := 0
	while history.size() < wanted and guard < 2000:
		guard += 1
		var before := _line_state(scene.board)
		_random_change(scene)
		if _line_state(scene.board).distance_to(before) > 0.000000001:
			history.append(before)
	return history


func _undo_all(scene: Node, history: Array) -> int:
	var worst := 0.0
	for i in range(history.size() - 1, -1, -1):
		scene.undo_button.pressed.emit()
		worst = maxf(worst, _line_state(scene.board).distance_to(history[i]))
	return roundi(worst * 1e9)


func _undo_checks(scene: Node) -> void:
	scene.board.set_round(Factory.make_level(56))
	var worst := 0
	var total := 0
	for batch in 3:
		var start := _line_state(scene.board)
		var history := _changes(scene, 100)
		total += history.size()
		worst = maxi(worst, _undo_all(scene, history))
		expect(_same_line(_line_state(scene.board), start), "undo returns batch %d to the line it started from" % (batch + 1))
	expect(total == 300, "300 seeded mixed changes were made (%d)" % total)
	expect(worst <= 1, "undo returns each earlier line (worst error %d e-9 points)" % worst)


# ── Arabic and Turn ────────────────────────────────────────────────────────
func _arabic(scene: Node) -> void:
	scene.set_language("ar")
	scene.relocalize()
	await _settle(3)
	scene.board.set_round(Factory.make_level(0))
	var clamped := _stroke_checks(scene.board, 30)
	_tap_checks(scene.board, 3)
	expect(clamped < 30, "strokes work with the scene in Arabic")


func _turn_checks(scene: Node) -> void:
	scene.board.set_round(Factory.make_level(0))
	scene.board.set_line(0.0, 0.12)
	var board: Control = scene.board
	var centre: Vector2 = board.size * 0.5
	var first: Vector2 = board.to_page(_normal(board) * board.offset)
	var radius := centre.distance_to(first)
	var worst := 0.0
	for i in 40:
		scene.turn_buttons[1].pressed.emit()
		worst = maxf(worst, absf(centre.distance_to(board.to_page(_normal(board) * board.offset)) - radius))
	expect(worst <= 1.0, "40 presses of Turn right keep the line's nearest point within 1 px of its distance from the centre (%.3f px)" % worst)
	scene.board.set_line(0.0, 0.12)
	board = scene.board
	for i in 18:
		scene.turn_buttons[1].pressed.emit()
	var back: Vector2 = board.to_page(_normal(board) * board.offset)
	expect(absf(wrapf(board.angle_degrees + 90.0, 0.0, 180.0) - 90.0) < 0.000001 and back.distance_to(centre * 2.0 - first) <= 1.0,
		"18 presses of Turn right are half a turn about the middle: the line lies as far on the other side")
	scene.board.set_line(0.0, 0.12)
	board = scene.board
	for i in 36:
		scene.turn_buttons[1].pressed.emit()
	var full: Vector2 = board.to_page(_normal(board) * board.offset)
	expect(absf(wrapf(board.angle_degrees + 90.0, 0.0, 180.0) - 90.0) < 0.000001 and full.distance_to(first) <= 1.0,
		"36 presses of Turn right (a full turn) return the same line")


func _run() -> void:
	_clean()
	_rng.seed = 20261231
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)
	_strokes_on_boards(scene)
	_handle_checks(scene)
	_loop_and_cancel(scene)
	_after_cut(scene)
	scene._switch_mode("levels")
	scene.open_level(0)
	await _settle(2)
	_undo_checks(scene)
	await _arabic(scene)
	_turn_checks(scene)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("draw cut checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
