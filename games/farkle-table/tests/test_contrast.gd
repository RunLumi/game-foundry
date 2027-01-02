extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control in the real scene
## reaches 4.5:1 against the surface behind it (3:1 for text 24 px and larger),
## and 7:1 with the High contrast setting on. The background is the nearest
## opaque StyleBoxFlat / ColorRect / gradient behind the text.
const Display = preload("res://scripts/kit/display.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("contrast test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	for mode in load("res://scripts/qa.gd").MODES:
		scene.qa_mode(mode)
		await process_frame
		var low := Display.contrast_failures(scene, NORMAL, LARGE)
		expect(low.is_empty(), "%s: text contrast >= %.1f:1 (large %.1f:1); low: %s" % [mode, NORMAL, LARGE, "; ".join(low)])
		Display.set_high_contrast(true)
		Display.apply(scene)
		await process_frame
		var high := Display.contrast_failures(scene, HIGH, HIGH)
		expect(high.is_empty(), "%s: High contrast reaches %.1f:1; low: %s" % [mode, HIGH, "; ".join(high)])
		Display.set_high_contrast(false)
		Display.apply(scene)
		await process_frame
		expect(Display.contrast_failures(scene, NORMAL, LARGE).size() == low.size(), "%s: turning High contrast off restores the design colours" % mode)
	# What is drawn, not typed: ink and pencil on paper, the farkle dash, dice against the felt.
	var P := load("res://scripts/palette.gd")
	var Look := load("res://scripts/kit/skin.gd")
	var tint: Color = P.BRASS.lerp(P.PAPER, 0.45)
	for pair in [[P.PAPER_INK, P.PAPER, 7.0], [P.PAPER_INK, tint, 7.0], [P.RED, P.PAPER, 4.5], [P.RED, tint, 4.0], [P.BRASS, P.FELT, 3.0], [P.HINT, P.FELT, 3.0], [P.IVORY, P.FELT, 7.0]]:
		expect(Look.contrast(pair[0], pair[1]) >= pair[2], "%s on %s is %.1f:1" % [pair[0].to_html(false), pair[1].to_html(false), Look.contrast(pair[0], pair[1])])
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
