extends SceneTree
## Fit on the real scene at six window sizes, Larger text off and on, in the states that carry the
## most: everything visible (header, squares, bank, status, tick, lamp, keys) lies inside the window,
## the page does not scroll, no two squares overlap, keys and round buttons are at least 44 px,
## squares are at least 40 px each way at 375x667 and larger (44 px wide for sayings), number and
## letter text are at least 16 px, and the capital letter does not reach the number.

const Display = preload("res://scripts/kit/display.gd")
const Cell = preload("res://scripts/cell.gd")
const SIZES := [Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(768, 1024), Vector2i(1024, 768)]
const MODES := ["launch", "mid", "grid", "grid_big", "grid_hint", "saying", "saying_long", "saying_hint"]
const MIN_TOUCH := 44.0
const MIN_SQUARE := 40.0
const MIN_SAYING_WIDTH := 44.0
const MIN_TEXT := 16
const CAP := 0.7
const CLEAN_FILES := ["user://playtest_v1.json", "user://playtest_v1.json.tmp", "user://display.json",
	"user://feedback.json", "user://foundry_review_gate.json"]

var checks := 0
var failures := 0
var reported: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _clean() -> void:
	for path in CLEAN_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	var watchdog := create_timer(300.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	_clean()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _settle(3)
			for mode in MODES:
				scene.sheets.close_sheets()
				scene.qa_mode(mode)
				await _settle(3)
				scene.sheets.close_sheets()
				Display.apply(scene)
				await _settle(3)
				_check(scene, "%dx%d %s %s" % [size.x, size.y, "large" if large else "normal", mode])
	Display.set_large_text(false)
	root.size = Vector2i(390, 844)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("fit checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _label(c: Node) -> String:
	var t = c.get("text")
	if t is String and t != "":
		return t
	return str(c.get("accessibility_name"))


func _check(scene: Node, where: String) -> void:
	var vis: Rect2 = scene.get_viewport().get_visible_rect()
	var win := Vector2(root.size)
	var scale := minf(win.x / vis.size.x, win.y / vis.size.y)
	var big := win.x >= 375.0 and win.y >= 667.0
	var inside := func(r: Rect2) -> bool:
		return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vis.size.x + 0.5 and r.end.y <= vis.size.y + 0.5
	var tag := "%s %s" % [where, "cryptogram" if scene.game_id == "cryptogram" else "codeword"]

	expect(inside.call(scene.status.get_global_rect()), "%s: the status line is inside the window" % tag)
	expect(inside.call(scene.board.get_global_rect()), "%s: the board is inside the window" % tag)
	expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page does not scroll" % tag)
	for c in scene.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or ctl.size.x <= 0.0 or ctl.size.y <= 0.0 or ctl is ScrollBar:
			continue
		if scene.sheet_layer == ctl or scene.sheet_layer.is_ancestor_of(ctl):
			continue
		if scene.fx_layer == ctl or scene.fx_layer.is_ancestor_of(ctl):
			continue  # confetti: decorative, mouse-ignored, frees itself in about 1 s
		expect(inside.call(ctl.get_global_rect()), "%s: \"%s\" lies inside the window" % [tag, _label(ctl)])

	# Header, tick, lamp and keys: at least 44 px on screen.
	var touch: Array = [scene.help_btn, scene.menu_btn, scene.check_btn, scene.hint_btn]
	for k in scene.keyboard.get_children():
		if k is Button:
			touch.append(k)
	for b in touch:
		var s: Vector2 = (b as Control).size * scale
		expect(s.x + 0.5 >= MIN_TOUCH and s.y + 0.5 >= MIN_TOUCH, "%s: \"%s\" is at least 44 px (%dx%d)" % [tag, _label(b), int(s.x), int(s.y)])

	# Squares: no overlap; sizes and text.
	var cells: Array = scene.board.live()
	for i in cells.size():
		var a: Control = cells[i]
		var ra := a.get_global_rect().grow(-0.5)
		for j in range(i + 1, cells.size()):
			expect(not ra.intersects((cells[j] as Control).get_global_rect().grow(-0.5)), "%s: squares do not overlap" % tag)
	for c in cells:
		var cell := c as Cell
		var s: Vector2 = cell.size * scale
		if big:
			expect(s.x + 0.5 >= MIN_SQUARE and s.y + 0.5 >= MIN_SQUARE, "%s: squares are at least 40 px (%dx%d)" % [tag, int(s.x), int(s.y)])
			if cell.in_text:
				expect(s.x + 0.5 >= MIN_SAYING_WIDTH, "%s: sayings squares are at least 44 px wide (%d)" % [tag, int(s.x)])
		expect(cell.num_px() >= MIN_TEXT, "%s: number text is at least 16 px (%d)" % [tag, cell.num_px()])
		expect(cell.letter_px() >= MIN_TEXT, "%s: letter text is at least 16 px (%d)" % [tag, cell.letter_px()])
		if not big:
			continue
		var l: float = cell.letter_px() * CAP
		var n: float = cell.num_px()
		if cell.in_text:
			# The letter stands above the bar and must stay clear of the number below it.
			var line := cell.size.y - n - 2.0
			var baseline := line - maxf(2.0, (line - cell.letter_px() * CAP) / 2.0)
			expect(baseline - l >= 0.0, "%s: the letter fits the square" % tag)
			expect(baseline < cell.size.y - 0.88 * n, "%s: the letter stays above the number" % tag)
		else:
			expect(cell._base() - l >= n * 0.86 + 1.0, "%s: the capital letter does not reach the number (%.1f vs %.1f)" % [tag, cell._base() - l, n * 0.86 + 1.0])
