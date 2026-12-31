extends SceneTree
## The street and the map on the real scene, with a save from version 1.0.2 ({"version":1,"level",
## "unlocked","entries"}): the street and map marks follow unlocked 37; a done board opens; a closed
## board cannot be opened; an unfinished board keeps its lamps when another board is opened and then
## returned to; the old save opens with all its progress.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const WRITTEN := ["user://akari_evening_v1.json", "user://akari_evening_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://daily_board.json", "user://milestones.json", "user://display.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: map watchdog")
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


func _cell(scene: Node, index: int) -> Button:
	return scene.sheets.sheet_layer.find_child("Board%d" % (index + 1), true, false) as Button


func _write_old_save() -> void:
	var entries := Rules.blank(Factory.make(36))
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "level": 36, "unlocked": 37, "entries": entries}))
	file.close()


func _run() -> void:
	_clean()
	root.size = Vector2i(390, 844)
	_write_old_save()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	expect(int(scene.state["level"]) == 36, "the 1.0.2 save opens on board 37 (got %d)" % int(scene.state["level"]))
	expect(int(scene.state["unlocked"]) == 37, "the 1.0.2 save keeps 37 unlocked boards")
	expect(Progress.done_count(scene.state) == 36, "the 1.0.2 save keeps all 36 finished boards (%d)" % Progress.done_count(scene.state))
	expect(scene.round_label.text.begins_with("Board 37"), "the page names board 37 (%s)" % scene.round_label.text)

	var marks: Array = scene.street_marks(3)
	expect(marks.size() == 10, "a chapter has ten marks")
	expect(marks[0] == "done" and marks[5] == "done", "boards 31 to 36 are done in the street")
	expect(marks[6] == "here", "board 37 is the one you are on")
	expect(marks[7] == "closed", "board 38 is closed in the street")
	expect(str(scene.street_marks(0)[0]) == "done", "board 1 is done in the street")

	scene.sheets.open_map(scene.street)
	await _settle(4)
	expect(scene.sheets.page == "map", "the street opens the map")
	var open_cell := _cell(scene, 36)
	var closed_cell := _cell(scene, 39)
	var done_cell := _cell(scene, 0)
	expect(open_cell != null and not open_cell.disabled, "board 37 can be pressed on the map")
	expect(closed_cell != null and closed_cell.disabled, "board 40 is closed on the map")
	expect(done_cell != null and not done_cell.disabled, "board 1 can be pressed on the map")

	# A closed board cannot be opened, whatever the map says.
	scene.open_board(39)
	expect(int(scene.state["level"]) == 36, "a closed board does not open")

	# An unfinished board keeps its lamps when another board is opened, and returns with them.
	scene.sheets.close_all()
	var answer: Array = Factory.reference_solution(36)
	var lamp := -1
	for i in range(answer.size()):
		if int(answer[i]) == 1:
			lamp = i
			break
	expect(lamp >= 0, "board 37 has a lamp in its answer")
	scene._set_entry(lamp, 1)
	expect(int(scene.state["entries"][lamp]) == 1, "a lamp is placed on board 37")
	scene.sheets.open_map(scene.street)
	await _settle(2)
	_cell(scene, 0).pressed.emit()
	await _settle(4)
	expect(int(scene.state["level"]) == 0, "a done board opens from the map")
	scene.sheets.close_all()
	scene.open_board(36)
	await _settle(2)
	expect(int(scene.state["level"]) == 36, "board 37 opens again")
	expect(int(scene.state["entries"][lamp]) == 1, "board 37 keeps its lamp when another board was opened")

	# The map's count and the old save's progress survive a restart.
	scene.queue_free()
	await _settle(2)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	await _settle(6)
	expect(int(again.state["level"]) == 36 and int(again.state["unlocked"]) == 37, "progress survives a restart")
	expect(int(again.state["entries"][lamp]) == 1, "the lamp survives a restart")
	again.queue_free()
	await _settle(2)
	_clean()
	print("test_map: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
