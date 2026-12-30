extends SceneTree
## Readability floor (QA checklist U2): every label, button and text field the
## real main scene builds renders at 16 px or larger, and the game still fits a
## 390-pt-wide phone without horizontal scrolling.
const MIN_PX := 16
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/shape_factory.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(15.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text size test watchdog")
		quit(1))
	call_deferred("_run")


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


func _run() -> void:
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	var seen := 0
	var small: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		if not _texty(node):
			continue
		seen += 1
		var px := _px(node)
		if px < MIN_PX:
			small.append("%s at %d px" % [_describe(node), px])
	expect(seen > 0, "scene has text controls")
	expect(small.is_empty(), "all text is at least %d px; too small: %s" % [MIN_PX, ", ".join(small)])
	for sheet in ["menu", "map", "help", "eye"]:
		await _open_sheet(scene, sheet)
		var sheet_small: Array[String] = []
		var sheet_texts := 0
		for node in scene.sheets.sheet_layer.find_children("*", "Control", true, false):
			if not _texty(node):
				continue
			sheet_texts += 1
			if _px(node) < MIN_PX:
				sheet_small.append("%s at %d px" % [_describe(node), _px(node)])
		expect(sheet_texts > 0, "%s sheet has text controls" % sheet)
		expect(sheet_small.is_empty(), "%s sheet: all text is at least %d px; too small: %s" % [sheet, MIN_PX, ", ".join(sheet_small)])
		scene.sheets.close_all()
		await process_frame

	for node in scene.find_children("*", "ScrollContainer", true, false):
		var bar := (node as ScrollContainer).get_h_scroll_bar()
		expect(not bar.visible, "no horizontal scrolling at 390 pt (%s)" % node.name)
	scene.queue_free()
	await process_frame
	await _number_px_grows()
	print("text size checks=%d failures=%d controls=%d" % [checks, failures, seen])
	quit(1 if failures > 0 else 0)

## Opens one of the sheets over the page by name (menu, map, help or eye).
## The board's numbers grow with Larger text (main.gd sets number_px from Display.LARGE_SCALE).
func _number_px_grows() -> void:
	var sizes: Array = []
	for large in [false, true]:
		Display.set_large_text(large)
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		await process_frame
		# The numbers are drawn only after a cut, so the page is cut once (its reference line).
		var reference: Dictionary = Factory.reference_solution(0)
		scene.board.angle_degrees = reference["angle"]
		scene.board.offset = reference["offset"]
		scene._cut_shape()
		sizes.append(scene.board.number_px)
		scene.queue_free()
		await process_frame
	expect(sizes[1] > sizes[0], "the board's numbers grow with Larger text (%s -> %s px)" % [sizes[0], sizes[1]])
	Display.clear_saved()


func _open_sheet(scene: Node, sheet: String) -> void:
	match sheet:
		"menu":
			scene.sheets.open_menu()
		"map":
			scene.sheets.open_map()
		"help":
			scene.sheets.open_help()
		_:
			scene.sheets.open_eye()
	for i in range(4):
		await process_frame
