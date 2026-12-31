extends SceneTree
## Shared by the scene tests: counting, clean files, opening the real scene.

const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Display = preload("res://scripts/display.gd")
const Tubes = preload("res://scripts/tubes.gd")
const Qa = preload("res://scripts/qa.gd")
const FILES := ["one_path_v1", "hints", "daily", "daily_board", "milestones", "display", "settings", "feedback", "foundry_review_gate"]
const HOUSE := Boards.START + 1
const STUCK := 430  # a board with dead ends
const ALL := Boards.COUNT + Boards.DAY_COUNT

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	_all.call_deferred()


func _all() -> void:
	clean()
	await run()
	clean()
	print("%s checks=%d failures=%d" % [get_script().resource_path.get_file(), checks, failures])
	quit(1 if failures else 0)


func run() -> void:
	pass


func clean() -> void:
	for name in FILES:
		for end in [".json", ".json.tmp"]:
			if FileAccess.file_exists("user://" + name + end):
				DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + name + end))
	Milestones.clear_all()
	Daily.clear_all()
	HintLog.clear_all()
	Display.clear_saved()


func settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func open_game(size: Vector2i = Vector2i(375, 667)) -> Node:
	root.size = size
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await settle(6)
	return g


func close_game(g: Node) -> void:
	g.queue_free()
	await settle(2)


## Dot by dot, as a player taps it.
func solve_by_taps(g: Node) -> void:
	if not g.state["path"].is_empty():
		g._restart()
	Qa.draw(g, g.level["path"])


func say(g: Node) -> String:
	return g.status_label.text


func sheet_node(g: Node, name: String) -> Node:
	return g.sheets.sheet_layer.find_child(name, true, false)


## A mouse event as a finger makes it: phase 1 lands, 2 moves, 0 lifts.
func finger(at: Vector2, phase: int, relative: Vector2 = Vector2.ZERO) -> void:
	var event: InputEventMouse
	if phase == 2:
		event = InputEventMouseMotion.new()
		event.relative = relative
	else:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = phase == 1
	event.button_mask = 0 if phase == 0 else MOUSE_BUTTON_MASK_LEFT
	event.position = at
	event.global_position = at
	root.push_input(event, true)
	await settle(1)
