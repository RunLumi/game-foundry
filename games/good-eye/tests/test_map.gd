extends SceneTree
## The map of the boards and the saved files behind it: 200 cells with closed ones disabled, reached
## boards open and keep their results, closed or wrong numbers change nothing, the current board is
## in view, an old 1.0.2-style save opens with all progress, and damaged settings open with defaults.
const Model = preload("res://scripts/game_state.gd")
const Save = preload("res://scripts/local_store.gd")
const I18n = preload("res://scripts/i18n.gd")

const SETTINGS := "user://settings.json"
const WRITTEN := ["user://good_eye_progress_v1.json", "user://good_eye_progress_v1.json.tmp", "user://settings.json",
	"user://hints.json", "user://daily.json", "user://daily_board.json", "user://milestones.json",
	"user://eye_log.json", "user://display.json"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("map watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	return scene


func _cells(scene: Node) -> Array:
	var cells: Array = []
	for node in scene.sheets.sheet_layer.find_children("Board*", "Button", true, false):
		cells.append(node)
	return cells


## Every board before `open_count` passed, the rest untouched.
func _pass_first(scene: Node, open_count: int) -> void:
	for i in range(open_count):
		scene.state["level_best"][i] = 0.0


func _check_cells(scene: Node) -> void:
	scene.sheets.open_map()
	await _settle(2)
	var cells := _cells(scene)
	var marks: Array = Model.journey_marks(scene.state)
	expect(cells.size() == Model.COUNT, "the map has %d cells (%d)" % [Model.COUNT, cells.size()])
	var wrong := 0
	for cell in cells:
		var index := int(str((cell as Node).name).trim_prefix("Board")) - 1
		if (cell as Button).disabled != (marks[index] == "locked"):
			wrong += 1
	expect(wrong == 0, "closed boards are disabled and open ones are not (%d wrong)" % wrong)
	scene.sheets.close_all()


func _check_open_keeps_results(scene: Node) -> void:
	_pass_first(scene, 3)
	var before: Array = scene.state["level_best"].duplicate()
	scene.sheets.open_map()
	await _settle(2)
	var cell := scene.sheets.sheet_layer.find_child("Board2", true, false) as Button
	expect(cell != null and not cell.disabled, "board 2 is reached and can be opened")
	cell.pressed.emit()
	await _settle(2)
	expect(scene.state["level_index"] == 1, "a reached board opens from the map")
	expect(scene.state["level_best"] == before, "opening a board keeps every best result")


func _check_refusals(scene: Node) -> void:
	var before: Dictionary = scene.state.duplicate(true)
	for index in [199, -1, Model.COUNT]:
		expect(not Model.go_to_level(scene.state, index), "go_to_level refuses board %d" % (index + 1))
	expect(scene.state == before, "refused boards change nothing")


func _check_visible(scene: Node) -> void:
	for level in [0, 96, 199]:
		scene.sheets.close_all()
		_pass_first(scene, level)
		scene.state["level_index"] = level
		scene.sheets.open_map()
		await _settle(6)
		var scroll := scene.sheets.sheet_layer.find_child("SheetScroll", true, false) as ScrollContainer
		var cell := scene.sheets.sheet_layer.find_child("Board%d" % (level + 1), true, false) as Control
		var inside := scroll != null and cell != null and scroll.get_global_rect().has_point(cell.get_global_rect().get_center())
		expect(inside, "the current board %d is in view when the map opens" % (level + 1))


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
		file.close()


func _check_old_save() -> void:
	# A 1.0.2-style save: the fields of the current format, with no level attempt recorded yet.
	var old: Dictionary = Model.fresh("2026-12-30", 4242)
	for i in range(30):
		old["level_best"][i] = 0.0
	old.erase("level_attempt")
	_write(Save.SAVE_PATH, JSON.stringify(old))
	_write(SETTINGS, JSON.stringify({"reduced_motion": true}))
	var scene := await _scene()
	expect(scene.state["level_best"].slice(0, 30).all(func(v: float) -> bool: return v == 0.0),
		"an old save opens with its 30 passed boards")
	expect(Model.passed_count(scene.state) == 30, "an old save keeps all 30 passed boards (%d)" % Model.passed_count(scene.state))
	expect(scene.motion.reduced_motion, "an old settings file keeps Reduce motion")
	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _check_damaged_settings() -> void:
	for content in ["", "[]", "{\"reduced_motion\": \"yes\", \"lang\": 5}"]:
		_write(SETTINGS, content)
		var scene := await _scene()
		expect(not scene.motion.reduced_motion and scene.lang == "",
			"damaged settings %s open with defaults" % JSON.stringify(content))
		expect(scene.state.has("level_index"), "damaged settings do not stop the game")
		scene.queue_free()
		await _settle(2)
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))


func _run() -> void:
	_clean()
	var scene := await _scene()
	await _check_cells(scene)
	await _check_open_keeps_results(scene)
	_check_refusals(scene)
	scene.queue_free()
	await _settle(2)
	scene = await _scene()
	await _check_visible(scene)
	scene.queue_free()
	await _settle(2)
	await _check_old_save()
	await _check_damaged_settings()
	_clean()
	print("map checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
