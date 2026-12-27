extends SceneTree
## Readability floor (QA checklist U2): every label, button and text field the real scene builds
## renders at 16 px or larger, and the squares draw their numbers and letters at 16 px or larger,
## in both games, the help, menu, shelf, language and win sheets, at a 390-pt-wide phone with no
## horizontal scrolling.

const MIN_PX := 16
const Cell = preload("res://scripts/cell.gd")
const STATES := ["launch", "grid", "saying", "help", "menu", "shelf", "language", "win"]
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]
var checks: int = 0
var failures: int = 0
var seen: int = 0
var reported: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: text size test watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _texty(node: Node) -> bool:
	return node is Label or node is BaseButton or node is LineEdit or node is TextEdit \
		or node is RichTextLabel


func _px(control: Control) -> int:
	if control is RichTextLabel:
		return control.get_theme_font_size("normal_font_size")
	return control.get_theme_font_size("font_size")


func _describe(control: Control) -> String:
	var text := str(control.get("text")) if control.get("text") != null else ""
	return "%s %s \"%s\"" % [control.get_class(), control.name, text.left(40)]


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
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in range(6):
		await process_frame
	for state in STATES:
		open_state(scene, state)
		for i in range(3):
			await process_frame
		var small: Array[String] = []
		for node in scene.find_children("*", "Control", true, false):
			if node is Cell:
				var cell := node as Cell
				seen += 1
				if cell.num_px() < MIN_PX or cell.letter_px() < MIN_PX:
					small.append("square %d: number %d px, letter %d px" % [cell.code, cell.num_px(), cell.letter_px()])
				continue
			if not _texty(node):
				continue
			seen += 1
			var px := _px(node)
			if px < MIN_PX:
				small.append("%s at %d px" % [_describe(node), px])
		expect(small.is_empty(), "%s: all text is at least %d px; too small: %s" % [state, MIN_PX, ", ".join(small)])
		for node in scene.find_children("*", "ScrollContainer", true, false):
			var bar := (node as ScrollContainer).get_h_scroll_bar()
			expect(not bar.visible, "%s: no horizontal scrolling at 390 pt (%s)" % [state, node.name])
	expect(seen > 0, "the scene has text controls and squares")
	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()
	print("text size checks=%d failures=%d controls=%d" % [checks, failures, seen])
	quit(1 if failures > 0 else 0)
