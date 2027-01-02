extends SceneTree
## What the tests share: counting checks, a clean save folder, the real scene at a given window
## size, and a finger that touches the screen (real mouse events through the window). A test
## extends this file and writes run(). Any error the engine reports fails the test.

const State = preload("res://scripts/state.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const P = preload("res://scripts/palette.gd")

const GATE := "user://foundry_review_gate.json"

var checks := 0
var failures := 0
var label := "test"
var watchdog_s := 240.0
var _catch: Catch
var _started_ms := 0


class Catch extends Logger:
	var seen: Array[String] = []
	var lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		# 0 an engine error, 2 a script error; warnings and shader messages are left out.
		if error_type != 0 and error_type != 2:
			return
		var text := rationale if rationale != "" else code
		if text.begins_with("FAIL:"):
			return
		lock.lock()
		seen.append("%s (%s:%d)" % [text, file.get_file(), line])
		lock.unlock()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_catch = Catch.new()
	OS.add_logger(_catch)
	_started_ms = Time.get_ticks_msec()
	_watch()
	_start.call_deferred()


func _watch() -> void:
	if (Time.get_ticks_msec() - _started_ms) / 1000.0 >= watchdog_s:
		push_error("FAIL: %s watchdog after %d s" % [label, int(watchdog_s)])
		print("%s: %d checks, %d failed" % [label, checks, failures + 1])
		quit(1)
		return
	create_timer(1.0).timeout.connect(_watch)


func _start() -> void:
	@warning_ignore("redundant_await")
	await run()
	await process_frame
	_catch.lock.lock()
	var reported := _catch.seen.duplicate()
	_catch.lock.unlock()
	expect(reported.is_empty(), "the engine reported no error (%d): %s" % [reported.size(), " | ".join(reported.slice(0, 4))])
	print("%s: %d checks, %d failed" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func run() -> void:
	pass


func settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Removes everything the game keeps between launches. The other tests read the English words,
## whatever language this machine is set to.
func fresh() -> void:
	for path in [State.PATH, "user://feedback.json", GATE, GATE + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Display.clear_saved()
	Feedback.sound_on = true
	Feedback.haptics_on = true
	TranslationServer.set_locale("en")
	var state := State.new()
	state.lang = "en"
	state.save()


## The real scene as at a launch, with no waiting and no presses held back.
func launch(window: Vector2i = Vector2i(375, 667), instant: bool = true) -> Control:
	root.size = window
	var main: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	if instant:
		main.shield_s = 0.0
		main.end_wait_s = 0.0
		main.warned_wait_s = 0.0
		main.get_node("Shield").visible = false
		main._shield_left = 0.0
	await settle(4)
	return main


func drop(main: Control) -> void:
	root.remove_child(main)
	main.queue_free()
	await settle(2)


func click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		event.global_position = at
		root.push_input(event, true)
	await settle(2)


## Taps the middle of a control.
func tap(control: Control) -> void:
	await click(control.get_global_rect().get_center())


## Taps a cell of the tray on screen.
func tap_cell(main: Control, cell: Vector2i) -> void:
	await click(main.tray_view.get_global_transform() * main.tray_view.center_of(Vector2(cell)))


## The first control with this name under `node`, or null.
func find(node: Node, name: String) -> Control:
	if node.name == name and node is Control and not node.is_queued_for_deletion():
		return node
	for child in node.get_children():
		var found := find(child, name)
		if found != null:
			return found
	return null


## Every visible control under `node` that shows text.
func texts(node: Node, out: Array) -> void:
	if node is Control and not (node as Control).visible:
		return
	if (node is Label or node is Button) and String(node.get("text")) != "":
		out.append(node)
	for child in node.get_children():
		texts(child, out)


## A tray made by hand: columns from the bottom up.
func set_tray(main: Control, tray: Array, way: Array = []) -> void:
	main.state.start = Rules.copy(tray)
	main.state.board = Rules.copy(tray)
	main.state.way = way
	main.state.history = []
	main.state.score = 0
	main.state.coach_done = true
	main.state.number = 5
	main.state.mode = "shore"
	main.show_play()
	await settle(3)
