extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control in the real scene
## reaches 4.5:1 against the surface behind it (3:1 for text 24 px and larger),
## and 7:1 with the High contrast setting on. The background is the nearest
## opaque StyleBoxFlat / ColorRect / gradient behind the text.
const Display = preload("res://scripts/kit/display.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
const SWITCH_INKS: Array[StringName] = [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color", &"font_focus_color"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("contrast test watchdog")
		quit(1))
	call_deferred("_run")


## A switch draws its label in another colour when it is on, hovered or focused. Every one of
## them must read on the menu sheet, not only the resting colour.
func _check_switch_labels(scene: Node) -> void:
	scene.sheets.open_menu()
	for i in range(6):
		await process_frame
	var switches := scene.find_children("*", "CheckButton", true, false)
	expect(switches.size() >= 5, "the menu shows its switches (%d)" % switches.size())
	for node in switches:
		var button := node as CheckButton
		button.set_pressed_no_signal(true)
		var sheet := Display.background(button)
		for state in SWITCH_INKS:
			var r := Display.ratio(button.get_theme_color(state), sheet)
			expect(r >= NORMAL, "switch \"%s\" %s reads on the sheet (%.2f:1)" % [button.text, state, r])


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	for n in Tile.NINE_INKS:
		var r := Display.ratio(Tile.NINE_INKS[n], scene.IVORY)
		expect(r >= NORMAL, "Mexican Train pips for %d reach %.1f:1 on ivory (%.2f)" % [n, NORMAL, r])
	for mode in ["fives", "fives_help", "train", "train_pick", "train_help", "train_menu", "train_end", "launch"]:
		scene.sheets.close_sheets()
		scene.qa_mode(mode)
		for high_on in [false, true]:
			Display.set_high_contrast(high_on)
			Display.apply(scene)
			await process_frame
			var bad := Display.contrast_failures(scene, HIGH if high_on else NORMAL, HIGH if high_on else LARGE)
			expect(bad.is_empty(), "%s%s: text contrast; low: %s" % [mode, " (high contrast)" if high_on else "", "; ".join(bad)])
		Display.set_high_contrast(false)
		Display.apply(scene)
	scene.sheets.close_sheets()
	await process_frame
	var low := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(low.is_empty(), "text contrast >= %.1f:1 (large %.1f:1); low: %s" % [NORMAL, LARGE, "; ".join(low)])
	Display.set_high_contrast(true)
	Display.apply(scene)
	await process_frame
	var high := Display.contrast_failures(scene, HIGH, HIGH)
	expect(high.is_empty(), "High contrast reaches %.1f:1; low: %s" % [HIGH, "; ".join(high)])
	Display.set_high_contrast(false)
	Display.apply(scene)
	await process_frame
	var restored := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(restored.size() == low.size(), "turning High contrast off restores the design colours")
	await _check_switch_labels(scene)
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
