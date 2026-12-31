extends SceneTree
## The board (lane.gd) on the real scene.
##   1. 375x667 and 414x896, normal and Larger text, boards 1, 60, 100 and 150: every square is at
##      least 44 pt; the lane and the key row are inside the screen; at normal text the page does
##      not need to scroll.
##   2. Light: after a lamp is placed the light runs out and settles (1.5 s of frames) to glow 1.0
##      exactly on the squares Rules.illuminated names and 0.0 elsewhere, the lamp at 1.0. With
##      reduced motion the same state is there at once.
##   3. Two lamps that shine on each other give exactly one pair in lane._clashes().
##   4. A real mouse click on a square places a lamp.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/display.gd")
const Lane = preload("res://scripts/lane.gd")
const WRITTEN := ["user://akari_evening_v1.json", "user://akari_evening_v1.json.tmp", "user://hints.json",
	"user://daily.json", "user://daily_board.json", "user://milestones.json", "user://display.json",
	"user://settings.json", "user://feedback.json", "user://foundry_review_gate.json"]
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const BOARDS := [1, 60, 100, 150]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(180.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: lane watchdog")
		_clean()
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	Display.clear_saved()
	for path in WRITTEN:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _inside(rect: Rect2, screen: Vector2) -> bool:
	return rect.position.x >= -1.0 and rect.position.y >= -1.0 and rect.end.x <= screen.x + 1.0 and rect.end.y <= screen.y + 1.0


func _open_square(scene: Node) -> int:
	var walls := Rules.wall_map(scene.level)
	for i in range(scene.lane.cells.size()):
		if not walls.has(i) and int(scene.state["entries"][i]) == 0:
			return i
	return -1


func _pair(scene: Node) -> Array:
	var walls := Rules.wall_map(scene.level)
	var n := Rules.size_of(scene.level)
	for a in range(n * n):
		for b in range(a + 1, n * n):
			if not walls.has(a) and not walls.has(b) and Rules.visible(a, b, walls, n):
				return [a, b]
	return []


func _layout(scene: Node, size: Vector2i, large: bool) -> void:
	var screen := Vector2(size)
	var tag := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
	for number in BOARDS:
		scene.sheets.close_all()
		scene.state["unlocked"] = Factory.COUNT
		scene.open_board(number - 1)
		await _settle(8)
		var smallest := 9999.0
		for cell in scene.lane.cells:
			smallest = minf(smallest, minf(cell.size.x, cell.size.y))
		expect(smallest >= 44.0, "%s board %d: every square is at least 44 pt (smallest %d)" % [tag, number, int(smallest)])
		var lane_rect: Rect2 = scene.lane.get_global_rect()
		expect(_inside(lane_rect, screen), "%s board %d: the lane is on the screen (%s)" % [tag, number, str(lane_rect)])
		var keys: Control = scene.find_child("KeyRow", true, false)
		expect(keys != null and _inside(keys.get_global_rect(), screen), "%s board %d: the key row is on the screen" % [tag, number])
		if not large:
			var margin: Control = scene.page_scroll.get_child(0)
			expect(margin.get_combined_minimum_size().y <= scene.page_scroll.size.y + 1.0,
				"%s board %d: the page does not scroll at normal text (%d of %d)" % [tag, number, int(margin.get_combined_minimum_size().y), int(scene.page_scroll.size.y)])


func _light(scene: Node, tag: String) -> void:
	var entries: Array = scene.state["entries"]
	var lane = scene.lane
	var n := Rules.size_of(scene.level)
	for i in range(n * n):
		var expected := 1.0 if Rules.illuminated(scene.level, entries, i) else 0.0
		expect(lane._glow[i] == expected, "%s: square %d light is %s (%s)" % [tag, i, str(expected), str(lane._glow[i])])
	for i in range(n * n):
		if int(entries[i]) == 1:
			expect(lane._lamp[i] == 1.0, "%s: the lamp on square %d is at 1.0 (%s)" % [tag, i, str(lane._lamp[i])])


func _run() -> void:
	_clean()
	root.size = SIZES[0]  # the page is laid out for the first phone size before it is shown
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(6)

	for size in SIZES:
		root.size = size
		for large in [false, true]:
			Display.set_large_text(large)
			Display.apply(scene)
			await _layout(scene, size, large)
	Display.set_large_text(false)
	Display.apply(scene)

	# Light, with motion on: settles in 1.5 s of frames.
	root.size = SIZES[1]
	scene.sheets.close_all()
	scene.state["unlocked"] = Factory.COUNT
	scene.open_board(0)
	scene._restart()
	scene.set_reduced_motion(false)
	await _settle(4)
	var square := _open_square(scene)
	scene._tap(square)
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 1500:
		await process_frame
	_light(scene, "motion on, 1.5 s after a lamp")
	expect(scene.lane._at_rest(), "motion on: the lane is at rest after 1.5 s")

	# Reduced motion: the same state at once, without a frame.
	scene.set_reduced_motion(true)
	square = _open_square(scene)
	scene._tap(square)
	_light(scene, "reduced motion, at once")

	# Two lamps that shine on each other: one pair.
	scene._restart()
	var pair := _pair(scene)
	expect(pair.size() == 2, "board 1 has two squares that shine on each other")
	if pair.size() == 2:
		scene._tap(pair[0])
		scene._tap(pair[1])
		await _settle(2)
		var clashes: Array = scene.lane._clashes()
		expect(clashes.size() == 1, "two clashing lamps give one pair in lane._clashes() (%d)" % clashes.size())
		if clashes.size() == 1:
			expect(clashes[0].has(pair[0]) and clashes[0].has(pair[1]), "the pair is the two clashing lamps")

	# A real mouse click on a square places a lamp.
	scene._restart()
	scene.set_reduced_motion(false)
	await _settle(4)
	square = _open_square(scene)
	var at: Vector2 = scene.lane.cells[square].get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.position = at
	press.global_position = at
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	var release := press.duplicate()
	release.pressed = false
	Input.parse_input_event(press)
	await _settle(2)
	Input.parse_input_event(release)
	await _settle(4)
	expect(int(scene.state["entries"][square]) == 1, "a real mouse click on a square places a lamp")

	scene.set_reduced_motion(false)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_lane: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
