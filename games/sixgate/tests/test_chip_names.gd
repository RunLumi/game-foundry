extends SceneTree
## The side names above the board, with four people at one phone: in every language, at
## 375x667 and 414x896, normal and Larger text, no name is cut. A name fits its label on one
## line, or it wraps to two lines in ALL chips so the row stays level, and every line shows.
## The page does not scroll.
const I18n = preload("res://scripts/i18n.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const EDGE := 0.5
const MIN_TEXT_PX := 16
var checks := 0
var failures := 0
var reported := {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(900.0).timeout.connect(func() -> void:
		push_error("chip names watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## CI runs the test files one after another in one user folder: leave no game for the next one.
func _wipe() -> void:
	for path in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	Display.clear_saved()
	_wipe()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.set_up({"seats": ["person", "person", "person", "person"]}, true)
	await _settle(4)
	for p in I18n.LANGS:
		var loc: String = p[0]
		scene.sheets._set_language(loc)
		scene.sheets.close_sheets()
		await _settle(3)
		for large in [false, true]:
			Display.set_large_text(large)
			Display.apply(scene)
			for size in SIZES:
				root.size = size
				await _settle(4)
				scene._fit_page()
				scene.render()
				await _settle(3)
				var where := "%s %dx%d %s" % [loc, size.x, size.y, "large" if large else "normal"]
				_check_names(scene, where)
				_check_page(scene, where)
	Display.set_large_text(false)
	Display.apply(scene)
	scene.sheets._set_language("en")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	_wipe()
	print("chip names checks=%d failures=%d, %d languages" % [checks, failures, I18n.LANGS.size()])
	quit(1 if failures > 0 else 0)


func _check_names(scene: Node, where: String) -> void:
	var view: Vector2 = scene.get_viewport().get_visible_rect().size
	expect(scene.chips.size() == 4, "%s: four chips (%d)" % [where, scene.chips.size()])
	var heights := {}
	for c in scene.chips:
		var l: Label = c.name_label
		var px := l.get_theme_font_size("font_size")
		var tag := "%s %s \"%s\"" % [where, "chip", l.text]
		expect(px >= MIN_TEXT_PX, "%s: the name is at least 16 px (%d)" % [tag, px])
		var font: Font = l.get_theme_font("font")
		var lines := l.get_line_count()
		var shown := l.get_visible_line_count()
		if lines <= 1:
			var need: float = font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			expect(need <= l.size.x + EDGE, "%s: the name is not cut (%d of %d)" % [tag, int(need), int(l.size.x)])
		else:
			expect(shown == lines, "%s: every line of the name shows (%d of %d)" % [tag, shown, lines])
			expect(l.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS, "%s: a wrapped name has no ellipsis" % tag)
			expect(float(lines) * font.get_height(px) <= l.size.y + EDGE, "%s: the wrapped name has room for its lines" % tag)
		var r := l.get_global_rect()
		expect(r.position.x >= -EDGE and r.end.x <= view.x + EDGE, "%s: the name is on screen" % tag)
		heights[c.size.y] = true
	expect(heights.size() == 1, "%s: all four chips are the same height, so the row stays level" % where)


func _check_page(scene: Node, where: String) -> void:
	var need: float = scene.page.get_combined_minimum_size().y + scene.margin.get_theme_constant("margin_top") + scene.margin.get_theme_constant("margin_bottom")
	expect(need <= scene.scroll.size.y + EDGE, "%s: the page does not scroll (%d of %d)" % [where, int(need), int(scene.scroll.size.y)])
