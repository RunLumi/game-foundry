extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control reaches 4.5:1 against the surface
## behind it (3:1 for text 24 px and larger), and 7:1 with the High contrast setting on. Covers both
## games and the help, menu, shelf, language and win sheets. The squares draw their own text, so
## their inks are checked with Display.ratio.

const Display = preload("res://scripts/kit/display.gd")
const Cell = preload("res://scripts/cell.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
const STATES := ["launch", "grid", "saying", "help", "menu", "shelf", "language", "win"]
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(180.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: contrast test watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Puts the scene in a state: a puzzle, or a sheet over one.
func open_state(scene: Node, state: String) -> void:
	match state:
		"help":
			scene.qa_mode("grid")
			scene.sheets.open_help()
		"menu":
			scene.qa_mode("grid")
			scene.sheets.open_menu()
		"shelf":
			scene.qa_mode("grid")
			scene.sheets.open_shelf()
		"language":
			scene.qa_mode("grid")
			scene.sheets.open_languages()
		_:
			scene.qa_mode(state)


func _run() -> void:
	_clean()
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	for state in STATES:
		open_state(scene, state)
		for i in range(2):
			await process_frame
		var low := Display.contrast_failures(scene, NORMAL, LARGE)
		expect(low.is_empty(), "%s: text contrast >= %.1f:1 (large %.1f:1); low: %s" % [state, NORMAL, LARGE, "; ".join(low)])
		Display.set_high_contrast(true)
		Display.apply(scene)
		for i in range(2):
			await process_frame
		var high := Display.contrast_failures(scene, HIGH, HIGH)
		expect(high.is_empty(), "%s: High contrast reaches %.1f:1; low: %s" % [state, HIGH, "; ".join(high)])
		Display.set_high_contrast(false)
		Display.apply(scene)
		for i in range(2):
			await process_frame
		var restored := Display.contrast_failures(scene, NORMAL, LARGE)
		expect(restored.size() == low.size(), "%s: turning High contrast off restores the design colours" % state)

	# The squares' own inks, on the slip they sit on and the copper of a chosen or hinted square.
	expect(Display.ratio(Cell.INK, Cell.SLIP) >= NORMAL, "square ink on slip reaches %.1f:1 (%.2f)" % [NORMAL, Display.ratio(Cell.INK, Cell.SLIP)])
	expect(Display.ratio(Cell.GIVEN, Cell.SLIP) >= NORMAL, "given letter on slip reaches %.1f:1 (%.2f)" % [NORMAL, Display.ratio(Cell.GIVEN, Cell.SLIP)])
	expect(Display.ratio(Cell.INK, Cell.COPPER) >= NORMAL, "square ink on copper reaches %.1f:1 (%.2f)" % [NORMAL, Display.ratio(Cell.INK, Cell.COPPER)])

	scene.queue_free()
	await process_frame
	Display.clear_saved()
	_clean()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
