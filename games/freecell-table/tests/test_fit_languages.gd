extends SceneTree
## Larger text, a small phone, a long language and the way back on offer: the table and every
## sheet stay inside the screen. (test_fit.gd covers English on every size.)
const Display = preload("res://scripts/kit/display.gd")
const R = preload("res://scripts/rules.gd")
const LONG := ["de", "nl", "ru", "uk", "ja", "id", "fr", "he", "el", "fi"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _check(scene: Node, label: String) -> void:
	var screen := Rect2(Vector2.ZERO, scene.get_viewport_rect().size).grow(0.5)
	for b in [scene.undo_btn, scene.hint_btn, scene.key_btn, scene.help_btn, scene.menu_btn, scene.status]:
		if b.visible:
			expect(screen.encloses(b.get_global_rect()), "%s: \"%s\" is on the screen (%s of %s)" % [label, b.text, b.get_global_rect(), screen.size])
	var low := 0.0
	for c in 52:
		if scene.face(c).visible:
			low = maxf(low, scene.face(c).get_global_rect().end.y)
	expect(low <= scene.status.get_global_rect().position.y + 7.0, "%s: no card covers the status line" % label)


func _run() -> void:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	Display.set_large_text(true)
	# The hardest case: larger text, a small phone, a long language, and the way back on offer.
	for size in [Vector2i(360, 640), Vector2i(375, 667)]:
		root.size = size
		for code in LONG:
			scene.qa_mode("lost@" + code)
			for i in 4:
				await process_frame
			expect(scene.can_go_back() and scene.key_btn.visible, "%s: Go back is on offer" % code)
			_check(scene, "lost %s %dx%d larger text" % [code, size.x, size.y])
			expect(scene.key_btn.size.y <= 90.0 and scene.key_btn.size.x >= 120.0, "%s: Go back is a button, not a column (%s)" % [code, scene.key_btn.size])
			for sheet in ["open_menu", "open_help", "open_language"]:
				scene.sheets.call(sheet)
				for i in 3:
					await process_frame
				var wide := 0.0
				var left := 0.0
				for c in scene.sheet_layer.find_children("*", "Control", true, false):
					if c is TextureRect:  # the scroll container's own hints: hidden, and wide by nature
						continue
					wide = maxf(wide, c.get_global_rect().end.x)
					left = minf(left, c.get_global_rect().position.x)
				expect(wide <= scene.get_viewport_rect().size.x + 1.0 and left >= -1.0, "%s %s on %d: nothing passes the edge (%d to %d)" % [code, sheet, size.x, left, wide])
			scene.sheets.close_sheets()
	Display.set_large_text(false)
	scene.queue_free()
	await process_frame
	print("test_fit_languages: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
