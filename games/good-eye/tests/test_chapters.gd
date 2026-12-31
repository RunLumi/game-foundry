extends SceneTree
## Themed chapters (QA checklist L9): names, the chapter line on journey levels, hidden in
## Practice and Daily Five, and the chapter-complete line on the solve message.
const Factory = preload("res://scripts/shape_factory.gd")
const Model = preload("res://scripts/game_state.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Save = preload("res://scripts/local_store.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Chapters = preload("res://scripts/chapters.gd")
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
		push_error("chapters watchdog")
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


func _run() -> void:
	_clean()
	var count: int = Factory.COUNT
	var names: Array = Chapters.NAMES
	expect(names.size() == ceili(float(count) / Chapters.SIZE), "one name per chapter of %d levels" % Chapters.SIZE)
	var seen: Dictionary = {}
	for name in names:
		expect(str(name) != "", "no empty chapter name")
		expect(str(name).length() <= 20, "chapter name fits 20 characters: %s" % name)
		expect(not seen.has(name), "chapter names are distinct: %s" % name)
		seen[name] = true
	expect(Chapters.line(1, count) == "Chapter 1 of 20 · First Light", "line for level 1 (got \"%s\")" % Chapters.line(1, count))
	expect(Chapters.line(10, count) == "Chapter 1 of 20 · First Light", "line for level 10 (got \"%s\")" % Chapters.line(10, count))
	expect(Chapters.line(11, count) == "Chapter 2 of 20 · Morning Yard", "line for level 11 (got \"%s\")" % Chapters.line(11, count))
	expect(Chapters.line(count, count) == "Chapter 20 of 20 · Dawn Again", "line for the last level (got \"%s\")" % Chapters.line(count, count))
	for level in range(10, count + 1, 10):
		expect(Chapters.is_last_in_chapter(level, count), "level %d ends a chapter" % level)
	expect(Chapters.is_last_in_chapter(count, count), "the last level ends a chapter")
	expect(not Chapters.is_last_in_chapter(9, count) and not Chapters.is_last_in_chapter(11, count),
		"levels 9 and 11 do not end a chapter")

	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame
	# The chapter name is part of the one meta line above the board (round_label).
	var number: int = int(scene.state["level_index"]) + 1
	var meta := "%s · %s" % [I18n.t("Board %d") % number, Chapters.name_of(number)]
	expect(scene.round_label.text == meta, "the meta line names the board and its chapter (got \"%s\")" % scene.round_label.text)
	expect(scene.round_label.get_theme_font_size("font_size") >= 16, "the meta line is at least 16 px")

	scene._switch_mode("daily")
	expect(not scene.round_label.text.contains(Chapters.name_of(number)), "the chapter name is hidden in Daily Five")
	scene._switch_mode("practice")
	expect(not scene.round_label.text.contains(Chapters.name_of(number)), "the chapter name is hidden in Practice")
	scene._switch_mode("levels")
	expect(scene.round_label.text.contains(Chapters.name_of(number)), "the chapter name returns with Levels")

	# Passing level 10 finishes chapter 1.
	scene.state["level_index"] = 9
	scene._load_round()
	var ten := "%s · %s" % [I18n.t("Board %d") % 10, Chapters.name_of(10)]
	expect(scene.round_label.text == ten, "level 10 shows its chapter (got \"%s\")" % scene.round_label.text)
	var reference: Dictionary = Factory.reference_solution(9)
	scene.board.angle_degrees = reference["angle"]
	scene.board.offset = reference["offset"]
	scene._cut_shape()
	expect(Model.level_passed(scene.state, 9), "level 10 is passed by the reference cut")
	expect(scene.status_label.text.contains("Chapter complete: First Light."),
		"the solve message names the finished chapter (got \"%s\")" % scene.status_label.text)

	scene.queue_free()
	await process_frame
	_clean()
	print("chapters checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
