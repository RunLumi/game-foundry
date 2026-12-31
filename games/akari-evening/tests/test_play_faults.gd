extends SceneTree
## Faults an independent review found before 1.1.0 was released, each on the real scene.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 4:
		await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _solve(scene: Node) -> void:
	for lamp in scene.solution:
		if int(scene.state["entries"][lamp]) != 1:
			scene._set_entry(lamp, 1)


func _run() -> void:
	_clean()
	var scene := await _open()
	# A board of another day that is finished later counts for its own day.
	scene.open_daily()
	expect(scene.daily_date == Daily.today(), "today's board knows its day")
	scene.daily_date = "2026-01-01"
	_solve(scene)
	expect(scene.is_solved() and Daily.is_solved("2026-01-01"), "a board finished after midnight counts for the day it was opened")
	expect(not Daily.is_solved(Daily.today()), "and leaves the new day open")
	expect(DailyBoard.state_for(Daily.today()).is_empty(), "and is not saved as the new day's board")
	await _close(scene)
	_clean()

	# A board begun today with 1.0.2, which chose among 100 boards, stays today's board.
	var old := Progress.daily_state((Daily.index_for(Daily.today(), Factory.COUNT) + 7) % 100)
	old.erase("kept")
	var first := Rules.lamps(Factory.reference_solution(int(old["level"])))[0] as int
	old["entries"][first] = 1
	DailyBoard.save(Daily.today(), false, old)
	scene = await _open()
	scene.open_daily()
	expect(int(scene.state["level"]) == int(old["level"]) and int(scene.state["entries"][first]) == 1, "today's board from before the update opens with its lamps")
	scene.close_daily()

	# A wrong lamp: the first press names it, the second takes it away; Undo brings it back.
	var wrong := -1
	for i in scene.lane.cells.size():
		if int(scene.state["entries"][i]) == 0 and not i in scene.solution:
			wrong = i
			break
	scene._set_entry(wrong, 1)
	scene._hint()
	expect(int(scene.state["entries"][wrong]) == 1 and scene.lane.hint_cell == wrong, "the first press only shows the wrong lamp")
	scene._hint()
	expect(int(scene.state["entries"][wrong]) == 0, "the second press takes the wrong lamp away")
	expect(HintLog.used("0") == 0, "which is not counted as a hint")
	scene._undo()
	expect(int(scene.state["entries"][wrong]) == 1, "Undo brings it back")
	scene._restart()

	# After any change of the board the next press shows before it acts.
	scene._hint()
	for i in 3:
		scene._tap(wrong)
	var before: Array = scene.state["entries"].duplicate()
	scene._hint()
	expect(scene.state["entries"] == before, "a hint after other moves shows first and acts second")

	# The board one is on can be chosen in the map without losing its history.
	scene._tap(wrong)
	var steps: int = scene.history.size()
	before = scene.state["entries"].duplicate()
	scene.open_board(int(scene.state["level"]))
	expect(scene.history.size() == steps and scene.state["entries"] == before, "choosing the present board keeps lamps and Undo")

	# The badge line stays when the board is undone, solved again or shown in another language.
	scene._restart()
	Milestones.clear_all()
	for i in range(50, 59):
		Milestones.record(str(i), Factory.COUNT)
	_solve(scene)
	var line: String = scene.status_label.text
	expect(line.contains("badge"), "the tenth board brings a badge (%s)" % line)
	scene._undo()
	_solve(scene)
	expect(scene.status_label.text == line, "the badge line comes back after Undo and a second solve")
	scene.relocalize()
	expect(scene.status_label.text == line and scene.is_solved(), "and after the page is built again")
	expect(scene.status_label.accessibility_live == AccessibilityServer.LIVE_POLITE, "the message line is read aloud")
	await _close(scene)
	_clean()
	print("play faults checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
