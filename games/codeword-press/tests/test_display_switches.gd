extends SceneTree
## Larger text and High contrast switched on and off in the menu, and a language change, leave the
## keys as they should be: the same type size as before (a quarter larger with Larger text), whatever
## letters were placed meanwhile, and readable ink on every key.
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: display switches watchdog")
		quit(1))
	call_deferred("_run")


func _frames() -> void:
	for i in 3:
		await process_frame


func _check(scene: Node, px: int, where: String) -> void:
	for ch in scene.keyboard.keys:
		var b: Button = scene.keyboard.keys[ch]
		var got := b.get_theme_font_size("font_size")
		expect(got == px, "%s: key %s is %d px (%d)" % [where, ch, px, got])
		var fill := (b.get_theme_stylebox("normal") as StyleBoxFlat).bg_color
		expect(Display.ratio(b.get_theme_color("font_color"), fill) >= (7.0 if Display.high_contrast else 4.5), "%s: key %s is readable" % [where, ch])


func _run() -> void:
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _frames()
	scene.qa_mode("grid")
	await _frames()
	_check(scene, 21, "start")
	for step in [["DisplayLargeTextToggle", true, 26], ["DisplayHighContrastToggle", true, 26], ["DisplayLargeTextToggle", false, 21], ["DisplayHighContrastToggle", false, 21]]:
		scene.sheets.open_menu()
		var t := scene.sheet_layer.find_child(step[0], true, false) as BaseButton
		t.button_pressed = step[1]
		scene.sheets.close_sheets()
		await _frames()
		_check(scene, step[2], "%s %s" % [step[0], step[1]])
		scene.choose(11)
		scene.put("D")  # one key becomes the current one
		scene.choose(11)
		await _frames()
		_check(scene, step[2], "%s %s, letter placed" % [step[0], step[1]])
		scene.put("")
	scene.set_language("de")
	await _frames()
	_check(scene, 21, "after a language change")
	scene.set_language("")
	Display.clear_saved()
	print("display switches checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
