extends SceneTree
## Text budget of the play screen (help is behind "?"): the visible words of the page, with no sheet
## open, stay within the budget in each state. A word is a visible Label or Button text token with a
## letter or digit in it. The counts are printed.
const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Save = preload("res://scripts/local_store.gd")

const WRITTEN := ["user://good_eye_progress_v1.json", "user://good_eye_progress_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://daily_board.json", "user://milestones.json", "user://eye_log.json",
	"user://display.json", "user://settings.json"]

var checks: int = 0
var failures: int = 0
var _word := RegEx.create_from_string("[A-Za-z0-9]")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


## Visible words of the page: Labels and Buttons outside any open sheet.
func _words(scene: Node) -> int:
	var count := 0
	for node in scene.find_children("*", "Control", true, false):
		if not (node is Label or node is BaseButton) or not (node as Control).is_visible_in_tree():
			continue
		if scene.sheets.sheet_layer.is_ancestor_of(node):
			continue
		var text := str(node.get("text")) if node.get("text") != null else ""
		for token in text.split(" ", false):
			if _word.search(token) != null:
				count += 1
	return count


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	return scene


## Board `level` open, every earlier board passed.
func _open_board(scene: Node, level: int) -> void:
	for i in range(level):
		scene.state["level_best"][i] = 0.0
	scene.open_level(level)
	await _settle(3)


## Cuts the board with the reference line (passes) or with a line that is valid but misses.
func _cut(scene: Node, level: int, passes: bool) -> void:
	var reference: Dictionary = Factory.reference_solution(level)
	scene.board.angle_degrees = reference["angle"] if passes else 0.0
	scene.board.offset = reference["offset"] if passes else 0.2
	scene._cut_shape()
	await _settle(2)


func _report(label: String, count: int, budget: int) -> void:
	print("text budget %s: %d words (budget %d)" % [label, count, budget])
	expect(count <= budget, "%s: at most %d words on the page (%d)" % [label, budget, count])


func _run() -> void:
	_clean()
	var scene := await _scene()
	_report("board 1 at first start", _words(scene), 20)
	scene.queue_free()
	await _settle(2)
	_clean()

	scene = await _scene()
	await _open_board(scene, 56)
	_report("board 57 before a cut", _words(scene), 14)
	await _cut(scene, 56, true)
	_report("board 57 after a passing cut", _words(scene), 18)
	scene.queue_free()
	await _settle(2)
	_clean()

	scene = await _scene()
	await _open_board(scene, 56)
	await _cut(scene, 56, false)
	_report("board 57 after a missing cut", _words(scene), 18)
	scene.queue_free()
	await _settle(2)
	_clean()

	scene = await _scene()
	scene._switch_mode("practice")
	await _settle(2)
	_report("practice before a cut", _words(scene), 14)
	scene._switch_mode("daily")
	await _settle(2)
	_report("daily before a cut", _words(scene), 14)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
