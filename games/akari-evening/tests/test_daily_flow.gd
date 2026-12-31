extends SceneTree
## Today's board on the real scene (QA checklist P2, P3, P4): the key sits in the menu, is at least
## 44 pt tall and plays the shared board for today; the journey's position and unlocked boards do
## not move; a daily solve is recorded without touching the journey or badges; the key that returns
## brings back the journey; a journey solve feeds the badge and next-goal line on the map.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const I18n = preload("res://scripts/i18n.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("daily flow watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


## The menu's key for today's board, or for the way back when today's board is open.
func _daily_key(scene: Node) -> Button:
	scene.sheets.close_all()
	scene.sheets.open_menu()
	var name := "BoardsKey" if scene.in_daily() else "DailyKey"
	return scene.sheets.sheet_layer.find_child(name, true, false) as Button


func _toggle_daily(scene: Node) -> Button:
	var key := _daily_key(scene)
	if key != null:
		key.pressed.emit()
	return key


func _menu_text(scene: Node, text: String) -> bool:
	scene.sheets.close_all()
	scene.sheets.open_menu()
	for node in scene.sheets.sheet_layer.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false


func _map_text(scene: Node, text: String) -> bool:
	scene.sheets.close_all()
	scene.sheets.open_map(scene.street)
	for node in scene.sheets.sheet_layer.find_children("*", "Label", true, false):
		if (node as Label).text == text:
			return true
	return false


## Solves the board the way a player does: tap each open square until it shows its
## mark (one tap for a lamp, two for a cross note), using the reference answer.
func _solve_through_taps(scene: Node, level_index: int) -> void:
	var answer: Array = Factory.reference_solution(level_index)
	for i in range(answer.size()):
		if int(answer[i]) == 3:
			continue
		for k in range(int(answer[i])):
			scene._tap(i)


func _run() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	var daily_button := _daily_key(scene)
	expect(daily_button != null, "Today's board key is in the menu")
	expect(daily_button != null and daily_button.text == "Today's board", "the key starts as Today's board")
	expect(daily_button != null and daily_button.custom_minimum_size.y >= 44.0, "Today's board is at least 44 pt tall")
	expect(daily_button != null and daily_button.accessibility_description == Daily.status_text(Daily.today()),
		"Today's board has its accessibility description")
	scene.sheets.close_all()

	var journey_level: int = int(scene.state["level"])
	var unlocked_before: int = int(scene.state["unlocked"])
	expect(journey_level == 0 and unlocked_before == 1, "a fresh save starts at board 1 with one board unlocked")
	var today_index: int = Daily.index_for(Daily.today(), Factory.COUNT)

	# Start today's board.
	_toggle_daily(scene)
	await _settle(2)
	expect(int(scene.state["level"]) == today_index, "Today's board loads Daily.index_for(today, COUNT)")
	expect(int(scene.journey_state["unlocked"]) == unlocked_before, "starting today's board leaves unlocked boards unchanged")
	expect(int(scene.journey_state.get("level", -1)) == journey_level, "the journey level is remembered")
	expect(_daily_key(scene) != null and _daily_key(scene).text == "Back to the boards", "the menu key reads Back to the boards")
	scene.sheets.close_all()
	expect(not scene.next_button.visible and scene.street.marks.is_empty(),
		"journey navigation is paused while today's board is open")
	expect(scene.round_label.text == "Today's board", "the page names today's board")
	expect(_menu_text(scene, Daily.status_text(Daily.today())), "the menu says a new board is ready today")

	# Solve today's board.
	_solve_through_taps(scene, today_index)
	await _settle(2)
	expect(Rules.complete(scene.level, scene.state["entries"]), "today's board is solved through the tap path")
	expect(Daily.is_solved(Daily.today()), "solving today's board records it for today")
	expect(scene.status_label.text.begins_with("Today's board is solved."), "the status line says Today's board is solved.")
	expect(scene.progress_label.text == I18n.t("Every square is lit"), "the solved board says every square is lit")
	expect(int(scene.journey_state["unlocked"]) == unlocked_before, "solving today's board does not unlock journey boards")
	expect(int(Progress.load_saved()["level"]) == journey_level, "the saved file still points at the journey")
	expect(int(Progress.load_saved()["unlocked"]) == unlocked_before, "the saved unlocked count is unchanged")
	expect(Milestones.solved_count() == 0, "a daily solve does not count toward badges")

	# Return to the journey.
	_toggle_daily(scene)
	await _settle(2)
	expect(int(scene.state["level"]) == journey_level, "Back to the boards returns to the journey level")
	expect(scene.journey_state.is_empty(), "returning clears the saved journey copy")
	expect(_daily_key(scene) != null and _daily_key(scene).text == "Today's board", "the menu key reads Today's board again")
	scene.sheets.close_all()
	expect(int(scene.state["unlocked"]) == unlocked_before, "unlocked boards are still unchanged after returning")
	expect(_menu_text(scene, Daily.status_text(Daily.today())), "the menu keeps the daily solve")
	scene.sheets.close_all()
	expect(not scene.street.marks.is_empty(), "the journey street is back after returning")

	# Solve journey board 1: the first badge goal and the next-goal line on the map.
	_solve_through_taps(scene, journey_level)
	await _settle(2)
	expect(Milestones.solved_count() == 1, "solving journey board 1 counts once")
	expect(int(scene.state["unlocked"]) == unlocked_before + 1, "solving journey board 1 unlocks board 2")
	var goal := Milestones.next_text(Factory.COUNT)
	expect(goal == "9 more boards to the First Ten badge.", "the next goal reads 9 more boards (got \"%s\")" % goal)
	expect(_map_text(scene, goal), "the map shows the next goal line")
	scene.sheets.close_all()

	scene.queue_free()
	await process_frame
	_clean()
	print("Akari daily flow: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
