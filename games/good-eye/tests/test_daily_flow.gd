extends SceneTree
## Daily five, forgiving streak, journey badges and the visible goal line on the real scene
## (QA checklist P2, P3, P4, P5). Daily is entered from the menu sheet; the goal lines are
## read from the map sheet, where they now live.

const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Save = preload("res://scripts/local_store.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily flow watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	for path in [Save.SAVE_PATH, Save.SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Cut the current journey shape at its lowest-error reachable line and move on.
func _solve_journey(scene: Node) -> void:
	var reference: Dictionary = Factory.reference_solution(scene.state["level_index"])
	scene.board.angle_degrees = reference["angle"]
	scene.board.offset = reference["offset"]
	scene._cut_shape()
	scene._next_shape()


## Presses a key on an open sheet by its node name.
func _press(scene: Node, node_name: String) -> Button:
	var key := scene.sheets.sheet_layer.find_child(node_name, true, false) as Button
	if key != null:
		key.pressed.emit()
	return key


func _sheet_texts(scene: Node) -> Array:
	var texts: Array = []
	for node in scene.sheets.sheet_layer.find_children("*", "Label", true, false):
		texts.append((node as Label).text)
	return texts


func _run() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame

	scene.sheets.open_menu()
	var daily_key := scene.sheets.sheet_layer.find_child("DailyKey", true, false) as Button
	expect(daily_key != null and daily_key.custom_minimum_size.y >= 44.0, "daily key is in the menu and at least 44 pt tall")
	expect(_sheet_texts(scene).has(Daily.status_text(scene.state["daily_day"])),
		"menu shows Daily.status_text for the daily day")
	expect(_sheet_texts(scene).has("A new board is ready today."), "daily status before any solve")
	scene.sheets.close_all()

	scene.sheets.open_map()
	expect(_sheet_texts(scene).has("10 more boards to the First Ten badge."), "map shows the first goal")
	scene.sheets.close_all()

	# Journey level one solved: one board counted, goal line updated, no badge yet.
	_solve_journey(scene)
	expect(Milestones.solved_count() == 1, "solving journey level one counts one board")
	scene.sheets.open_map()
	expect(_sheet_texts(scene).has("9 more boards to the First Ten badge."),
		"goal line reads 9 more after one solve")
	scene.sheets.close_all()
	expect(scene.state["level_index"] == 1 and Model.passed_count(scene.state) == 1,
		"journey moved to level two after the pass")

	# Daily five: a partial set does not count; the full set records one solve for the day.
	var day: String = scene.state["daily_day"]
	var journey_before: int = scene.state["level_index"]
	var passed_before: int = Model.passed_count(scene.state)
	scene.sheets.open_menu()
	_press(scene, "DailyKey")
	expect(scene.state["mode"] == "daily", "daily mode is entered from the menu's Daily key")
	expect(scene.state["level_index"] == journey_before and Model.passed_count(scene.state) == passed_before,
		"entering daily leaves the journey position and unlocks unchanged")
	for round in range(Model.DAILY_ROUNDS):
		scene.board.angle_degrees = 0.0
		scene.board.offset = 0.0
		scene._cut_shape()
		if round == Model.DAILY_ROUNDS - 2:
			expect(not Daily.is_solved(day), "four of five daily rounds do not count as a solve")
		if round < Model.DAILY_ROUNDS - 1:
			scene._next_shape()
	expect(Model.daily_complete(scene.state), "all five daily rounds are scored")
	expect(Daily.is_solved(day), "a complete daily set records a solve for the day")
	expect(Daily.streak(day) == 1, "first daily solve starts a one-day streak")
	expect(Milestones.solved_count() == 1, "daily sets do not count as journey boards")

	# Back to the journey: same level, same unlocks, goal line unchanged.
	scene.sheets.open_menu()
	_press(scene, "BoardsKey")
	scene.sheets.open_menu()
	expect(_sheet_texts(scene).has("Today's board is solved."), "menu says solved after the set (outside Daily)")
	scene.sheets.close_all()
	expect(scene.state["mode"] == "levels" and scene.state["level_index"] == journey_before,
		"switching back returns to the journey level")
	expect(Model.passed_count(scene.state) == passed_before, "journey unlocks unchanged by daily")
	scene.sheets.open_map()
	expect(_sheet_texts(scene).has("9 more boards to the First Ten badge."), "goal line unchanged after daily")
	scene.sheets.close_all()

	# Tenth board: the badge line is appended to the solve message and the next goal moves on.
	for i in range(8):
		_solve_journey(scene)
	# The tenth solve is cut without moving on, so its status message stays on screen.
	var tenth: Dictionary = Factory.reference_solution(scene.state["level_index"])
	scene.board.angle_degrees = tenth["angle"]
	scene.board.offset = tenth["offset"]
	scene._cut_shape()
	expect(Milestones.solved_count() == 10, "ten journey boards solved (%d)" % Milestones.solved_count())
	expect(scene.status_label.text.contains("You earned the First Ten badge."),
		"tenth solve announces the First Ten badge")
	scene.sheets.open_map()
	var lines := _sheet_texts(scene)
	expect(lines.has("Badges: First Ten"), "map lists the First Ten badge")
	expect(lines.has("15 more boards to the Quarter Hundred badge."), "map names the next goal after the badge")
	scene.sheets.close_all()

	_clean()
	scene.queue_free()
	await process_frame
	_clean()
	print("Good Eye daily flow: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
