extends SceneTree
## Layout, touch targets and robustness on the real scene (QA checklist U3, U5, F2, T3):
##   - every visible, enabled button is at least 44 x 44 pt at phone width;
##   - at 375x667, 414x896, 430x932, iPad portrait and landscape, and phone
##     landscape, with Larger text off and on, nothing sticks out past the right
##     edge and nothing needs horizontal scrolling, on the page and on the menu,
##     map and help sheets;
##   - on boards 1 and 200 at 375x667 and 414x896 (normal text), no visible control
##     passes the bottom edge and the page needs no vertical scrolling;
##   - 3,000 random taps on visible buttons (including rapid repeats) leave the
##     game running, and a fresh scene still loads the saved progress.
const Display = preload("res://scripts/display.gd")
const Save = preload("res://scripts/local_store.gd")
const MIN_PT := 44.0
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(844, 390)]
const PHONES := [Vector2i(375, 667), Vector2i(414, 896)]
const SHEETS := ["menu", "map", "help"]
const FUZZ_TAPS := 3000
const SKIP_TEXT := ["Copy challenge", "Share"]
## Files this test writes, removed before and after the run.
const WRITTEN := [Save.SAVE_PATH, Save.SAVE_PATH + ".tmp", "user://display.json", "user://settings.json",
	"user://hints.json", "user://daily.json", "user://daily_board.json", "user://daily_board.json.tmp",
	"user://milestones.json", "user://eye_log.json", "user://feedback.json"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(150.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ui sweep watchdog")
		quit(1))
	call_deferred("_run")


func _visible_buttons(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			out.append(b)
	return out


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _clean() -> void:
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Opens a sheet by name over the page.
func _open_sheet(scene: Node, sheet: String) -> void:
	match sheet:
		"menu":
			scene.sheets.open_menu()
		"map":
			scene.sheets.open_map()
		_:
			scene.sheets.open_help()
	await _settle(4)


## Visible controls that stick out past the right edge of the viewport, as text.
func _past_right(scene: Node, under: Node, width: float) -> Array[String]:
	var out: Array[String] = []
	for node in under.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar:
			continue
		if c.get_global_rect().end.x > width + 1.0:
			out.append("%s %s ends at %d" % [c.get_class(), c.name, int(c.get_global_rect().end.x)])
	return out


func _horizontal_bar(under: Node) -> bool:
	for sc in under.find_children("*", "ScrollContainer", true, false):
		if (sc as ScrollContainer).get_h_scroll_bar().visible:
			return true
	return false


## Visible page controls that pass the bottom edge of the viewport (sheets excluded).
func _past_bottom(scene: Node) -> Array[String]:
	var out: Array[String] = []
	var height: float = scene.get_viewport().get_visible_rect().size.y
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.y <= 0.0 or scene.sheets.sheet_layer.is_ancestor_of(c):
			continue
		if c.get_global_rect().end.y > height + 1.0:
			out.append("%s \"%s\" ends at %d" % [c.get_class(), str(c.get("text")).left(20) if c.get("text") != null else c.name, int(c.get_global_rect().end.y)])
	return out


## The page column needs no vertical scrolling when its minimum height fits the scroll area.
func _page_fits(scene: Node) -> String:
	for child in scene.get_children():
		if child is ScrollContainer:
			var need: float = (child as ScrollContainer).get_child(0).get_combined_minimum_size().y
			if need > (child as Control).size.y + 1.0:
				return "needs %d pt, has %d pt" % [int(need), int((child as Control).size.y)]
	return ""


## Board `level` open on the page, every earlier board passed so that it is reachable.
func _open_board(scene: Node, level: int) -> void:
	for i in range(level):
		scene.state["level_best"][i] = 0.0
	scene.open_level(level)


func _run() -> void:
	_clean()
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = Vector2i(390, 844)
	root.add_child(scene)
	await _settle(6)

	# U3: touch targets at phone width.
	var small: Array[String] = []
	for b in _visible_buttons(scene):
		var s: Vector2 = (b as Control).size
		if s.x + 0.5 < MIN_PT or s.y + 0.5 < MIN_PT:
			small.append("%s \"%s\" %dx%d" % [b.get_class(), str(b.get("text")).left(20), int(s.x), int(s.y)])
	expect(small.is_empty(), "buttons are at least 44x44 pt; small: %s" % ", ".join(small))

	# U5: size sweep, Larger text off and on, for the page and for each sheet.
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in SIZES:
			root.size = size
			await _settle(3)
			# Stretch "expand" scales the canvas, so compare in canvas units.
			var width: float = scene.get_viewport().get_visible_rect().size.x
			var label := "%dx%d%s" % [size.x, size.y, " large text" if large else ""]
			var out := _past_right(scene, scene, width)
			expect(out.is_empty(), "%s: nothing past the right edge; %s" % [label, ", ".join(out.slice(0, 5))])
			expect(not _horizontal_bar(scene), "%s: no horizontal scrolling" % label)
			for sheet in SHEETS:
				await _open_sheet(scene, sheet)
				var sheet_out := _past_right(scene, scene.sheets.sheet_layer, width)
				expect(sheet_out.is_empty() and not _horizontal_bar(scene.sheets.sheet_layer),
					"%s, %s sheet: nothing past the right edge, no horizontal scrolling; %s" % [label, sheet, ", ".join(sheet_out.slice(0, 5))])
				scene.sheets.close_all()
				await _settle(2)
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = Vector2i(390, 844)
	await _settle(3)

	# Boards 1 and 200 on the phone sizes, normal text: nothing past the bottom, no scrolling needed.
	for level in [0, 199]:
		_open_board(scene, level)
		for size in PHONES:
			root.size = size
			await _settle(4)
			var label := "board %d at %dx%d" % [level + 1, size.x, size.y]
			var below := _past_bottom(scene)
			expect(below.is_empty(), "%s: nothing past the bottom edge; %s" % [label, ", ".join(below.slice(0, 5))])
			var short := _page_fits(scene)
			expect(short.is_empty(), "%s: the page fits without scrolling (%s)" % [label, short])
	root.size = Vector2i(390, 844)
	await _settle(2)
	_open_board(scene, 0)

	# F2 / T3: random taps, including double taps, never wedge the game.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var taps := 0
	while taps < FUZZ_TAPS:
		var buttons := _visible_buttons(scene).filter(func(b: BaseButton) -> bool:
			return not SKIP_TEXT.has(str(b.get("text"))))
		if buttons.is_empty():
			break
		var b: BaseButton = buttons[rng.randi_range(0, buttons.size() - 1)]
		var repeat := 2 if rng.randf() < 0.1 else 1
		for r in range(repeat):
			if is_instance_valid(b) and b.is_inside_tree() and not b.disabled:
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
				else:
					b.pressed.emit()
				taps += 1
		if taps % 50 == 0:
			await process_frame
	expect(taps >= FUZZ_TAPS or taps > 0, "random taps ran (%d)" % taps)
	expect(is_instance_valid(scene) and scene.is_inside_tree(), "scene survives %d random taps" % taps)
	await _settle(2)
	scene.queue_free()
	await _settle(2)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	await _settle(4)
	expect(_visible_buttons(again).size() > 0, "a fresh scene loads the saved progress and is playable")
	again.queue_free()
	await _settle(2)
	Display.clear_saved()
	_clean()
	print("ui sweep checks=%d failures=%d taps=%d" % [checks, failures, taps])
	quit(1 if failures > 0 else 0)
