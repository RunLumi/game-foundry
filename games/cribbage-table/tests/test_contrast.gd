extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control in the real scene reaches 4.5:1 against
## the surface behind it (3:1 for text 24 px and larger), and 7:1 with the High contrast setting on.
## Checked on the deal, mid-hand and counted screens and on the menu, help, last hand and win sheets.
## The background is the nearest opaque StyleBoxFlat / ColorRect / gradient behind the text.
const Display = preload("res://scripts/kit/display.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
const MODES := ["deal", "mid", "counted", "menu", "help", "last", "win"]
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


## Every mode of the screen, as {mode: failures} for the given limits.
func _sweep(scene: Node, normal: float, large: float) -> Dictionary:
	var out := {}
	for mode in MODES:
		scene.qa_mode(mode)
		for i in range(3):
			await process_frame
		Display.apply(scene)
		await process_frame
		out[mode] = Display.contrast_failures(scene, normal, large)
	return out


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.instant = true
	root.add_child(scene)
	for i in range(6):
		await process_frame
	var low := await _sweep(scene, NORMAL, LARGE)
	for mode in MODES:
		var bad: Array[String] = low[mode]
		expect(bad.is_empty(), "%s: text contrast >= %.1f:1 (large %.1f:1); low: %s" % [mode, NORMAL, LARGE, "; ".join(bad)])
	Display.set_high_contrast(true)
	Display.apply(scene)
	await process_frame
	var high := await _sweep(scene, HIGH, HIGH)
	for mode in MODES:
		var bad: Array[String] = high[mode]
		expect(bad.is_empty(), "%s: High contrast reaches %.1f:1; low: %s" % [mode, HIGH, "; ".join(bad)])
	Display.set_high_contrast(false)
	Display.apply(scene)
	scene.qa_mode("deal")
	for i in range(3):
		await process_frame
	var restored := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(restored.size() == (low["deal"] as Array).size(), "turning High contrast off restores the design colours")
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
