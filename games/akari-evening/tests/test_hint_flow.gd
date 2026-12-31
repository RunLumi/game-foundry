extends SceneTree
## Hints on the real scene. The first press on the Hint key changes nothing on the board, rings a
## square and says why; the second press on the same board makes exactly one step; HintLog counts
## it; Undo takes the step back. Any tap clears a hint. Pressing Hint alone finishes boards 1, 60,
## 94, 126 and 150; the solve message then mentions the hints; the Hint key is off on a solved board.
const Factory = preload("res://scripts/level_factory.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Rules = preload("res://scripts/rules.gd")
const WRITTEN := ["user://akari_evening_v1.json", "user://akari_evening_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://daily_board.json", "user://milestones.json", "user://display.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
const SOLVE_BOARDS := [1, 60, 94, 126, 150]
const MAX_PRESSES := 400
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: hint flow watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _changes(a: Array, b: Array) -> int:
	var n := 0
	for i in range(a.size()):
		if int(a[i]) != int(b[i]):
			n += 1
	return n


func _open_square(scene: Node) -> int:
	var walls := Rules.wall_map(scene.level)
	for i in range(scene.cells.size()):
		if not walls.has(i) and int(scene.state["entries"][i]) == 0:
			return i
	return -1


func _solve_by_hints(scene: Node, number: int) -> int:
	scene.sheets.close_all()
	scene.state["unlocked"] = Factory.COUNT
	scene.open_board(number - 1)
	await _settle(2)
	var presses := 0
	while not scene.is_solved() and presses < MAX_PRESSES:
		scene.hint_button.pressed.emit()
		presses += 1
	expect(scene.is_solved(), "board %d is solved by pressing Hint alone (%d presses)" % [number, presses])
	expect(scene.status_label.text.to_lower().contains("hint"), "board %d: the solve message mentions the hints (%s)" % [number, scene.status_label.text])
	expect(HintLog.used(str(number - 1)) >= 1, "board %d: the hints are counted" % number)
	expect(not scene.hint_button.visible, "board %d: the Hint key is off on the solved board" % number)
	await _settle(2)
	return presses


func _run() -> void:
	_clean()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	# First press: nothing moves, a square is ringed, the reason is said.
	var before: Array = scene.state["entries"].duplicate()
	scene.hint_button.pressed.emit()
	await _settle(2)
	expect(scene.state["entries"] == before, "the first Hint press changes nothing on the board")
	expect(scene.lane.hint_cell >= 0, "the first Hint press rings a square")
	expect(scene.hint_text != "" and scene.why_text() != "", "the first Hint press explains why")
	expect(scene.status_label.text == scene.hint_text, "the explanation is the status line")
	expect(HintLog.used("0") == 0, "a first press is not counted as a hint")

	# Second press on the same board: exactly one step.
	scene.hint_button.pressed.emit()
	await _settle(2)
	expect(_changes(before, scene.state["entries"]) == 1, "the second Hint press makes exactly one step (%d changes)" % _changes(before, scene.state["entries"]))
	expect(HintLog.used("0") == 1, "HintLog counts the step (%d)" % HintLog.used("0"))
	expect(scene.hint_text == "" and scene.lane.hint_cell >= 0 and scene.why_text() != "", "the ring and the reason stay on the step just made")

	# Undo takes the step back.
	scene.undo_button.pressed.emit()
	await _settle(2)
	expect(scene.state["entries"] == before, "Undo takes the hinted step back")

	# Any tap clears a hint.
	scene.hint_button.pressed.emit()
	await _settle(2)
	expect(scene.hint_text != "", "a hint is shown before the tap")
	var square := _open_square(scene)
	expect(square >= 0, "board 1 has an open square to tap")
	scene._tap(square)
	await _settle(2)
	expect(scene.hint_text == "" and scene.lane.hint_cell == -1, "any tap clears the hint")
	scene._restart()
	await _settle(2)

	# Pressing Hint alone solves the boards.
	var presses := {}
	for number in SOLVE_BOARDS:
		presses[number] = await _solve_by_hints(scene, number)
		print("hint flow: board %d solved in %d presses" % [number, presses[number]])

	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_hint_flow: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
