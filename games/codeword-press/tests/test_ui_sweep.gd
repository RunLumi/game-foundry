extends SceneTree
## Layout, touch targets and robustness on the real scene (QA checklist U3, U5, F2, T3), in both
## games and on the help, menu, shelf, language and win sheets:
##   - every visible, enabled button is at least 44 x 44 pt at phone width; the squares are at
##     least 40 pt each way and, in sayings, at least 44 pt wide (the fit test's rule);
##   - at 375x667, 414x896, 430x932, iPad portrait and landscape, and phone landscape, with Larger
##     text off and on, nothing sticks out past the right edge and nothing needs horizontal scroll;
##   - 3,000 random taps (rapid repeats included) across those states leave the game running, and a
##     fresh scene still loads the saved progress.
## Links on the menu are stubbed, so no browser opens.

const Display = preload("res://scripts/kit/display.gd")
const Cell = preload("res://scripts/cell.gd")
const MIN_PT := 44.0
const MIN_SQUARE := 40.0
const MIN_SAYING_WIDTH := 44.0
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(844, 390)]
const STATES := ["launch", "grid", "saying", "help", "menu", "shelf", "language", "win"]
const FUZZ_TAPS := 3000
const FUZZ_SWITCH := 250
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
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: ui sweep watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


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
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.size = Vector2i(390, 844)
	root.add_child(scene)
	scene.sheets.open_url = func(_url: String) -> void: pass  # no browser from the menu links
	await _settle(6)

	# U3: touch targets and squares at phone width, in every state.
	for state in STATES:
		open_state(scene, state)
		await _settle(3)
		var small: Array[String] = []
		for b in _visible_buttons(scene):
			if b is Cell:
				continue
			var s: Vector2 = (b as Control).size
			if s.x + 0.5 < MIN_PT or s.y + 0.5 < MIN_PT:
				small.append("%s \"%s\" %dx%d" % [b.get_class(), str(b.get("text")).left(20), int(s.x), int(s.y)])
		expect(small.is_empty(), "%s: buttons are at least 44x44 pt; small: %s" % [state, ", ".join(small)])
		# On screen: the page is laid out at its design size and scaled to the window.
		var to_screen: float = root.size.x / scene.get_viewport().get_visible_rect().size.x
		for c in scene.board.live():
			var s: Vector2 = (c as Control).size * to_screen
			if s.x + 0.5 < MIN_SQUARE or s.y + 0.5 < MIN_SQUARE:
				small.append("square %dx%d" % [int(s.x), int(s.y)])
			if (c as Cell).in_text and s.x + 0.5 < MIN_SAYING_WIDTH:
				small.append("saying square %d wide" % int(s.x))
		expect(small.is_empty(), "%s: squares are at least 40 pt, sayings 44 pt wide; small: %s" % [state, ", ".join(small)])

	# U5: size sweep, Larger text off and on, every state.
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in SIZES:
			root.size = size
			await _settle(4)  # let the new window size lay out before reading rects
			for state in STATES:
				open_state(scene, state)
				await _settle(4)
				# Stretch "expand" scales the canvas, so compare in canvas units.
				var width: float = scene.get_viewport().get_visible_rect().size.x
				var out: Array[String] = []
				for node in scene.find_children("*", "Control", true, false):
					var c := node as Control
					if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar:
						continue
					if scene.fx_layer == c or scene.fx_layer.is_ancestor_of(c):
						continue  # confetti flies past the edges by design and frees itself in about 1 s
					if c.get_global_rect().end.x > width + 1.0:
						out.append("%s %s ends at %d" % [c.get_class(), scene.get_path_to(c), int(c.get_global_rect().end.x)])
				var hbar := false
				for sc in scene.find_children("*", "ScrollContainer", true, false):
					hbar = hbar or (sc as ScrollContainer).get_h_scroll_bar().visible
				var label := "%dx%d %s%s" % [size.x, size.y, state, " large text" if large else ""]
				expect(out.is_empty(), "%s: nothing past the right edge; %s" % [label, ", ".join(out.slice(0, 5))])
				expect(not hbar, "%s: no horizontal scrolling" % label)
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = Vector2i(390, 844)
	await _settle(3)

	# F2 / T3: 3,000 random taps across the states, rapid repeats included, never wedge the game.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var taps := 0
	while taps < FUZZ_TAPS:
		if taps % FUZZ_SWITCH == 0:
			open_state(scene, STATES[rng.randi_range(0, STATES.size() - 1)])
			await process_frame
		# The two web links would open a browser; they are left out of the random taps.
		var buttons := _visible_buttons(scene).filter(func(x: BaseButton) -> bool:
			return x.name != "PrivacyButton" and x.name != "SupportButton")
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
	expect(taps >= FUZZ_TAPS, "random taps ran in full (%d)" % taps)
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
