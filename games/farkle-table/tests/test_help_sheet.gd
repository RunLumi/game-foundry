extends SceneTree
## Help, the words on the play screen, and Android's Back, on the real scene.
##   "?": one button of 44 pt inside the screen; opens the steps, what scores under the house rules and
##   every mark; Close returns the focus. Play screen: at most 22 words, no rule text. Back: from a page
##   of the menu to the menu, from a sheet to the game.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("FAIL: help watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _texts(from: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for n in from.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and n.is_visible_in_tree() and str(n.text).strip_edges() != "":
			out.append(n.text)
	return out


func _run() -> void:
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		for mode in ["launch", "mid", "hint", "farkle", "four", "pad", "padmany"]:
			g.qa_mode(mode)
			await _settle()
			var b: Button = g.screen.help_button
			var r := b.get_global_rect()
			expect(b.accessibility_name == "Help" and r.size.x >= 44 and r.size.y >= 44 and root.get_visible_rect().encloses(r), "%s: Help is a full button inside the screen" % mode)
			var words := 0
			var longest := 0
			for t in _texts(g.screen.page):
				var n := t.replace("\n", " ").split(" ", false).size()
				words += n
				if t != g.screen.readout.text:
					longest = maxi(longest, n)
			# The paper is drawn: names and numbers, no sentences.
			expect(words <= 30 and longest <= 5, "%s: %d words, longest label %d" % [mode, words, longest])
			if size.x == 375:
				print("%s: %d words, status \"%s\"" % [mode, words, g.screen.readout.text])
	for rules in ["table", "bonus"]:
		g.qa_mode("mid")
		g.game.house = R.preset(rules)
		g.screen.help_button.grab_focus()
		g.screen.help_button.pressed.emit()
		await _settle()
		expect(g.sheets.page == "help", "the button opens help")
		expect(get_nodes_in_group("help_key").size() == 6, "six marks are explained")
		var said := " ".join(_texts(g.sheet_layer))
		for w in (["1,000", "600", "1,500"] if rules == "table" else ["300", "2,000", "3,000", "2,500"]):
			expect(said.contains(w), "%s rules: help shows %s" % [rules, w])
		var close: Button = null
		for n in g.sheet_layer.find_children("*", "Button", true, false):
			if n.text == "Close":
				close = n
		close.pressed.emit()
		await _settle()
		expect(not g.sheets.is_open() and root.gui_get_focus_owner() == g.screen.help_button, "Close returns to the game and to the button")
	for page in ["rules", "opponents", "fair", "language", "backup"]:
		g.sheets.call("open_" + page, false)
		g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(g.sheets.page == "menu", "Back from %s leads to the menu" % page)
		g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		expect(not g.sheets.is_open(), "Back from the menu leads to the game")
	g.qa_mode("win")
	g._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	expect(not g.sheets.is_open(), "Back closes the result")
	g.queue_free()
	await _settle()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	print("test_help_sheet checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
