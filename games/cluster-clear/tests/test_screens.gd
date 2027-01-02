extends "res://tests/harness.gd"
## The game played with a finger on the real scene: choosing and collecting, the warnings, the
## shown way, the ends of a tray, the help sheet, settings, home and the back key.

const Levels = preload("res://scripts/levels.gd")
const Solver = preload("res://scripts/solver.gd")


func run() -> void:
	label = "screens"
	await _first_start()
	await _choosing()
	await _ways_and_ends()
	await _help()
	await _home_and_back()
	await _shield()


func _first_start() -> void:
	fresh()
	var main := await launch()
	expect(main.screen == "play" and main.state.number == 1, "a first start opens tray 1, not a menu")
	expect(main.status_label.text.begins_with("1 of 3."), "the lesson starts: %s" % main.status_label.text)
	expect(main.tray_view.shown_way.size() >= 2, "a group is ringed to tap")
	var cell: Vector2i = main.state.way[0]
	await tap_cell(main, cell)
	expect(main.chosen.has(cell), "one tap chooses")
	expect(main.state.history.is_empty(), "and takes nothing")
	expect(main.status_label.text.begins_with("2 of 3."), "step two: %s" % main.status_label.text)
	await tap_cell(main, cell)
	expect(main.state.history.size() == 1, "the second tap collects")
	expect(main.jar_view.inside.size() == main.jar_contents().size() and not main.jar_view.inside.is_empty(), "into the jar")
	expect(main.status_label.text.begins_with("3 of 3."), "step three: %s" % main.status_label.text)
	var second: Vector2i = main.state.way[1]
	await tap_cell(main, second)
	await tap_cell(main, second)
	expect(main.state.coach_done, "the lesson ends after the second group")
	expect(main.status_label.text.begins_with("+"), "then the points: %s" % main.status_label.text)
	await drop(main)
	main = await launch()
	expect(main.state.history.size() == 2, "closing the game loses nothing")
	expect(main.state.coach_done and not main.status_label.text.contains(" of 3"), "and the lesson stays done")
	await drop(main)


func _choosing() -> void:
	fresh()
	var main := await launch()
	# 0 0 on the left, a lone 1, then 2 2 with a third 2 that taking them would strand.
	await set_tray(main, [[0, 0], [1], [2, 2], [1, 2]])
	await tap_cell(main, Vector2i(1, 0))
	expect(main.chosen.is_empty() and main.note.contains("neighbour"), "a single says why not: %s" % main.note)
	await tap_cell(main, Vector2i(2, 0))
	expect(main.chosen.size() == 3 and main.note.contains("6 points"), "three of a kind are chosen: %s" % main.note)
	await tap_cell(main, Vector2i(0, 0))
	expect(main.chosen.size() == 2 and main.chosen.has(Vector2i(0, 1)), "tapping elsewhere changes the choice")
	await tap_cell(main, Vector2i(1, 1))
	expect(main.chosen.is_empty() and main.note == "", "an empty place clears it")
	await set_tray(main, [[2, 2], [0], [2], [1, 1]])
	await tap_cell(main, Vector2i(0, 0))
	expect(main.note_warn and main.note.contains("alone"), "taking these would strand one: %s" % main.note)
	await tap_cell(main, Vector2i(0, 0))
	expect(main.state.history.size() == 1, "the player may still do it")
	expect(main.find_child("TakeBackButton", true, false).disabled == false, "and take it back")
	await tap(find(main, "TakeBackButton"))
	expect(main.state.history.is_empty() and Rules.pieces(main.state.board) == 6, "taken back")
	main.state.two_taps = false
	await set_tray(main, [[0, 0], [1, 1]])
	await tap_cell(main, Vector2i(0, 0))
	expect(main.state.history.size() == 1, "with one tap on, a tap collects")
	await drop(main)


func _ways_and_ends() -> void:
	fresh()
	var main := await launch()
	main.state.coach_done = true
	main.open_tray(15)
	await settle()
	await tap(find(main, "WayButton"))
	expect(main.tray_view.shown_way.size() >= 2 and main.tray_view.shown_way.has(main.state.way[0]), "the way's tap is ringed")
	expect(main.why != "", "and the help sheet can say why")
	await tap_cell(main, main.state.way[0])
	await tap_cell(main, main.state.way[0])
	expect(main.state.history.size() == 1 and main.tray_view.shown_way.is_empty(), "the ring goes with the tap")
	# Play the rest of the way out by touch.
	var guard := 0
	while not main.state.board.is_empty() and guard < 60:
		guard += 1
		var cell: Vector2i = main.state.way[main.state.history.size()]
		await tap_cell(main, cell)
		await tap_cell(main, cell)
	await settle()
	expect(main.sheet_kind == "end" and find(main, "NextButton") != null, "an emptied tray ends: %s" % main.sheet_kind)
	expect(find(main, "EndTitle").text == "Tray emptied!", "it says so")
	await tap(find(main, "NextButton"))
	await settle()
	expect(main.sheet_kind == "" and main.state.number == 16 and main.state.history.is_empty(), "on to the next tray")
	# A tray that ends with pieces left.
	await set_tray(main, [[0, 0], [1], [2]])
	await tap_cell(main, Vector2i(0, 0))
	await tap_cell(main, Vector2i(0, 0))
	expect(main.sheet_kind == "end" and find(main, "EndTitle").text == "Pieces left: 2", "stuck with two")
	expect(find(main, "NextButton") == null, "no next tray from there")
	await tap(find(main, "EndTakeBack"))
	expect(main.sheet_kind == "" and Rules.pieces(main.state.board) == 4, "take back from the end sheet")
	# No way from here: the sheet offers to go back to one. Taking the ones first empties this
	# tray; taking the pair at the bottom first strands a zero.
	await set_tray(main, [[0, 1, 1, 0], [0]], [Vector2i(0, 1), Vector2i(0, 0)])
	await tap_cell(main, Vector2i(0, 0))
	await tap_cell(main, Vector2i(0, 0))
	expect(Solver.search(main.state.board)["answer"] == Solver.NO, "the hand-made tray is hopeless after that tap")
	await tap(find(main, "WayButton"))
	expect(main.sheet_kind == "stuck", "it says it cannot be emptied: %s" % main.sheet_kind)
	await tap(find(main, "BackToWayButton"))
	expect(main.sheet_kind == "" and main.state.way_step(main.state.board) >= 0, "and takes back to the way")
	await drop(main)


func _help() -> void:
	fresh()
	var main := await launch()
	await tap(find(main, "HelpButton"))
	expect(main.sheet_kind == "help", "the ? button opens help")
	var shown: Array = []
	texts(main.sheet, shown)
	var all := " ".join(shown.map(func(c: Control) -> String: return c.text))
	for word in ["Aqua", "Amber", "Green", "Blue", "Rose", "last of its kind", "Empty the tray"]:
		expect(all.contains(word), "help explains %s" % word)
	await tap(find(main, "CloseButton"))
	expect(main.sheet_kind == "" and main.screen == "play", "and closes back to play")
	await tap(find(main, "SettingsButton"))
	for switch_name in ["TwoTaps", "SoundSwitch", "VibrationSwitch", "ReduceMotion", "LargerText", "HighContrast",
			"LanguageButton", "PrivacyButton"]:
		expect(find(main.sheet, switch_name) != null, "settings has %s" % switch_name)
	find(main.sheet, "TwoTaps").button_pressed = false
	find(main.sheet, "ReduceMotion").button_pressed = true
	await settle()
	var saved := State.new()
	saved.load_file()
	expect(not saved.two_taps and saved.reduce_motion, "the switches are saved")
	main.open_sheet("language")
	await settle()
	expect(find(main.sheet, "Lang_device") != null and find(main.sheet, "Lang_en") != null, "languages are listed")
	await drop(main)


func _home_and_back() -> void:
	fresh()
	var main := await launch()
	var quits := [0]
	main.quit_app = func() -> void: quits[0] += 1
	await tap(find(main, "ShoreButton"))
	expect(main.screen == "home" and find(main, "Shore10") != null, "the grid button shows the ten shores")
	await tap(find(main, "Shore1"))
	expect(main.sheet_kind == "shore" and find(main.sheet, "Tray10") != null, "a shore shows its trays")
	main.go_back()
	await settle()
	expect(main.sheet_kind == "" and main.screen == "home", "back closes the sheet")
	await tap(find(main, "TodayButton"))
	expect(main.screen == "play" and main.state.mode == "day" and main.title_label.text == "Today's tray", "today's tray")
	main.go_back()
	await settle()
	expect(main.screen == "home", "back from the tray goes to the shores")
	await tap(find(main, "ContinueButton"))
	expect(main.screen == "play", "continue returns to it")
	main.go_back()
	await settle()
	main.go_back()
	await settle()
	expect(quits[0] == 1, "back on the shores leaves the game")
	# The same request twice in one frame counts once.
	main.show_play()
	await settle()
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await settle()
	expect(main.screen == "home", "a doubled back key goes one step")
	await drop(main)


func _shield() -> void:
	fresh()
	var main := await launch(Vector2i(375, 667), false)
	main.state.coach_done = true
	await create_timer(0.4).timeout
	await tap(find(main, "HelpButton"))
	await tap(find(main, "CloseButton"))
	expect(main.sheet_kind == "help", "a second tap right after opening does nothing")
	await create_timer(0.4).timeout
	await tap(find(main, "CloseButton"))
	expect(main.sheet_kind == "", "a later one works")
	await drop(main)
