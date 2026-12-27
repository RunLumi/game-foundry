extends SceneTree
## The whole table is on the screen without scrolling: the buttons under the cards were below the
## edge of a short phone (375 x 667) until a picture showed it. Every state, five screen sizes,
## normal and larger text; and a column as long as a deal can make it.
const Display = preload("res://scripts/kit/display.gd")
const R = preload("res://scripts/rules.gd")
const SIZES := [Vector2i(360, 640), Vector2i(375, 667), Vector2i(390, 844), Vector2i(414, 896), Vector2i(768, 1024)]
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
	for larger in [false, true]:
		Display.set_large_text(larger)
		for size in SIZES:
			root.size = size
			for mode in ["mid", "lost", "stuck", "room"]:
				scene.qa_mode(mode)
				for i in 4:
					await process_frame
				_check(scene, "%s %dx%d%s" % [mode, size.x, size.y, " larger text" if larger else ""])
	# A king under six dealt cards, then a full run: the longest columns that come up in play.
	root.size = Vector2i(375, 667)
	scene.new_deal(1)
	scene.st["cols"][0] = [8, 21, 34, 47, 5, 18, 12, 24, 10, 22, 48, 20, 6, 31, 4, 29]
	scene.render()
	for i in 4:
		await process_frame
	_check(scene, "a column of sixteen")
	Display.set_large_text(false)
	scene.queue_free()
	await process_frame
	print("test_fit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
