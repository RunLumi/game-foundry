extends SceneTree
## Names wider than any language has, as with a wide device font: the page never grows past the
## window, also not after Larger text is switched on and off, and it comes back to its width once
## the names are short again. An idle page rests. Seen on the CI machine, whose Armenian letters are wide.
const Display = preload("res://scripts/kit/display.gd")
const LONG := ["Wwwwwwwwwww", "Mmmmmmmmmmmmmmmmm"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(quit.bind(1))  # watchdog
	_run.call_deferred()


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _name(s: Node, names: Array) -> void:
	for p in 2:
		(s.hud.plaques[p]["name"] as Label).text = names[p]
	s.render()


func _run() -> void:
	Display.clear_saved()
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.size = Vector2i(375, 667)
	root.add_child(s)
	await _settle(6)
	s.qa_mode("mid")
	for size in [Vector2i(320, 640), Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		await _settle()
		for step in [[true, LONG], [false, LONG], [true, LONG], [true, ["You", "Computer"]], [false, ["You", "Computer"]]]:
			_name(s, step[1])
			Display.set_large_text(step[0])
			await _settle()
			s.render()
			await _settle()
			var tag := "%dx%d %s %s" % [size.x, size.y, "large" if step[0] else "normal", step[1][1]]
			var width: float = s.scroll.size.x
			expect(s.page.get_global_rect().end.x <= width + 1.0, "%s: the page keeps to the window (%d of %d)" % [tag, int(s.page.get_global_rect().end.x), int(width)])
			for p in 2:
				var num: Control = s.hud.plaques[p]["num"]
				expect(num.get_global_rect().end.x <= width - 10.0, "%s: score %d is in sight" % [tag, p])
				var l: Label = s.hud.plaques[p]["name"]
				expect(l.get_theme_font_size("font_size") >= 16, "%s: name %d is at least 16 px" % [tag, p])
				if step[1][0] == "You":
					expect(l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x <= l.size.x + 1.0, "%s: name %d shows in full" % [tag, p])
	# A wide Armenian font on the CI machine: names of about 116 and 45 px at 16 px still show in full
	# with Larger text, because the digits give way first.
	root.size = Vector2i(375, 667)
	Display.set_large_text(true)
	await _settle()
	var f: Font = s.hud.plaques[1]["name"].get_theme_font("font")
	var second := "n"
	while f.get_string_size(second, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x < 112.0:
		second += "n"
	_name(s, ["nnnn", second])
	await _settle()
	Display.apply(s)
	await _settle()
	for p in 2:
		var l: Label = s.hud.plaques[p]["name"]
		var need: float = f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		expect(need <= l.size.x + 1.0, "a name of %d px shows in full (%d)" % [int(need), int(l.size.x)])
	_name(s, ["You", "Computer"])
	# An idle table does not lay itself out again and again.
	await _settle(10)
	var busy := 0
	for i in 30:
		await process_frame
		busy += 1 if s.layout_due else 0
	expect(busy == 0, "the page rests when nothing changes (%d of 30 frames busy)" % busy)
	Display.clear_saved()
	print("test_long_names checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
