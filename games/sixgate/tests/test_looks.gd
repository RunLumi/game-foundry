extends SceneTree
## Contrast in both looks and on every sheet: text 4.5:1 (3:1 from 24 px), 7:1 with High
## contrast; board marks 3:1 against what they are drawn on. test_contrast.gd covers only
## the first screen.
const Display = preload("res://scripts/kit/display.gd")
const Palette = preload("res://scripts/palette.gd")
## [mark, surface] pairs that carry meaning on the board.
const MARKS := [["mark0", "side0"], ["mark1", "side1"], ["mark2", "side2"], ["mark3", "side3"],
	["star", "tile"], ["hint", "tile"], ["hint", "court"], ["ground", "ink"], ["ink", "tile"],
	["pip", "die"], ["on_leaf", "leaf"], ["on_hint", "hint"], ["ink", "panel"], ["soft", "panel"], ["ink", "ground"],
	["tile", "court"]]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("looks watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	for pal in [Palette.DAY, Palette.DUSK]:
		for m in MARKS:
			var r := Display.ratio(pal[m[0]], pal[m[1]])
			# The path's tiles are told from the joints between them by their outline as well.
			var need := 1.25 if m == ["tile", "court"] else 3.0
			expect(r >= need, "%s on %s is %.2f:1" % [m[0], m[1], r])
		# A token is told from the square under it by its body or by its dark foot.
		for s in 4:
			var seen := maxf(Display.ratio(pal["side%d" % s], pal["tile"]), Display.ratio(pal["rim"], pal["tile"]))
			expect(seen >= 3.0, "token %d stands out from a tile (%.2f:1)" % [s, seen])
			# No two sides are the same colour, and each has its own mark anyway.
			for o in range(s + 1, 4):
				expect(pal["side%d" % s] != pal["side%d" % o] and Palette.MARKS[s] != Palette.MARKS[o], "sides %d and %d differ in colour and in mark" % [s, o])
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await process_frame
	for look in ["day", "dusk"]:
		for high in [false, true]:
			Display.set_high_contrast(high)
			for mode in ["roll", "choose", "menu", "players", "help", "win", "lose"]:
				s.data["look"] = look
				s.rebuild()
				s.qa_mode(mode)
				for i in 3:
					await process_frame
				var low := Display.contrast_failures(s, 7.0 if high else 4.5, 7.0 if high else 3.0)
				expect(low.is_empty(), "%s %s%s: %s" % [look, mode, " high contrast" if high else "", "; ".join(low)])
				s.sheets.close_sheets()
	Display.clear_saved()
	s.queue_free()
	await process_frame
	print("looks checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
