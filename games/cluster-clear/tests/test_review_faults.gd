extends "res://tests/harness.gd"
## The faults the independent review of 2027-01-02 found, each held down.

const Levels = preload("res://scripts/levels.gd")


func run() -> void:
	label = "review_faults"
	await _switches_apply_at_once()
	await _tray_stands_still()
	await _warning()
	await _nothing_counts_twice()
	await _many_half_done_trays()
	await _after_the_end()
	await _older_day_and_focus()


func _switches_apply_at_once() -> void:
	fresh()
	var main := await launch()
	var status: Label = main.status_label
	var before := status.get_theme_font_size("font_size")
	var button_before: int = main.way_button.get_theme_font_size("font_size")
	var ink: Color = main.title_label.get_theme_color("font_color")
	main.open_sheet("settings")
	await settle()
	find(main.sheet, "LargerText").button_pressed = true
	await settle(3)
	expect(main.way_button.get_theme_font_size("font_size") > button_before, "Larger text grows the open screen at once")
	expect(status.get_theme_font_size("font_size") > before - 2, "and the status line")
	find(main.sheet, "HighContrast").button_pressed = true
	await settle(3)
	expect(main.title_label.get_theme_color("font_color") != ink, "High contrast repaints the open screen")
	find(main.sheet, "LargerText").button_pressed = false
	find(main.sheet, "HighContrast").button_pressed = false
	await settle(3)
	expect(main.way_button.get_theme_font_size("font_size") == button_before, "and both come back")
	expect(main.title_label.get_theme_color("font_color") == ink, "with the game's own colours")
	await drop(main)


func _tray_stands_still() -> void:
	for code in ["en", "de", "ru", "ms"]:
		for large in [false, true]:
			fresh()
			Display.set_large_text(large)
			var s := State.new()
			s.lang = code
			s.coach_done = true
			s.save()
			var main := await launch()
			main.open_tray(44)
			await settle(4)
			var before: Rect2 = main.tray_view.get_global_rect()
			var bed: Rect2 = main.tray_view.bed()
			for group in Rules.groups(main.state.board):
				await tap_cell(main, group[0])
				await settle(1)
				expect(main.tray_view.get_global_rect() == before and main.tray_view.bed() == bed,
					"%s%s: choosing a group does not move the tray" % [code, " large" if large else ""])
			await drop(main)


func _warning() -> void:
	fresh()
	var main := await launch()
	main.state.two_taps = false
	await set_tray(main, [[2, 2], [0], [2], [1, 1]])
	await tap_cell(main, Vector2i(0, 0))
	expect(main.state.history.is_empty() and main.note_warn, "with one tap to collect, a stranding tap still warns first")
	main.warned_wait_s = 30.0
	await tap_cell(main, Vector2i(0, 0))
	expect(main.state.history.is_empty(), "a quick second tap does not run over the warning")
	main.warned_wait_s = 0.0
	await tap_cell(main, Vector2i(0, 0))
	expect(main.state.history.size() == 1, "a later one takes the group")
	await set_tray(main, [[2, 2], [0], [2], [1, 1]])
	await tap_cell(main, Vector2i(3, 0))
	expect(main.state.history.size() == 1, "a safe tap still collects at once")
	# The lesson does not hide a refusal or a choice.
	main.state.two_taps = true
	main.state.coach_done = false
	main.state.open_number(2)
	main.state.open_number(1)
	main.state.restart()
	main.state.history = []
	main.state.board = [[0, 0], [1], [2, 2]]
	main.state.start = [[0, 0], [1], [2, 2]]
	main.state.way = [Vector2i(0, 0)]
	main.show_play()
	await settle(3)
	expect(main.status_label.text.begins_with("1 of 3."), "the lesson starts")
	await tap_cell(main, Vector2i(1, 0))
	expect(main.status_label.text.contains("neighbour"), "a single still says why not: %s" % main.status_label.text)
	await drop(main)


func _nothing_counts_twice() -> void:
	fresh()
	var s := State.new()
	s.open_number(5)
	while not s.board.is_empty():
		s.collect(s.way[s.history.size()])
	expect(s.finished == 1, "one tray finished")
	for i in 5:
		s.take_back()
		var again := s.collect(s.way[s.history.size()])
		expect(not again["news"], "ending again is not news")
	expect(s.finished == 1, "and counts once (%d)" % s.finished)
	# Starting again can be taken back, and the jar holds only this deal's pieces.
	var main := await launch()
	main.state.coach_done = true
	main.open_tray(9)
	await settle(3)
	for i in 3:
		main.state.collect(main.state.way[i])
	var halfway := Rules.copy(main.state.board)
	main.start_again()
	await settle(3)
	expect(Rules.equal(main.state.board, main.state.start) and main.jar_contents().is_empty(), "dealt again, the jar empty")
	main.take_back()
	await settle(2)
	expect(Rules.equal(main.state.board, halfway), "Take back undoes starting again")
	expect(main.jar_contents().size() == Rules.pieces(main.state.start) - Rules.pieces(halfway), "and the jar is as it was")
	await drop(main)


func _many_half_done_trays() -> void:
	fresh()
	var s := State.new()
	var left := {}
	for n in [5, 6, 7, 8]:
		s.open_number(n)
		s.collect(s.way[0])
		left[n] = Rules.copy(s.board)
	for n in [5, 6, 7, 8]:
		s.open_number(n)
		expect(Rules.equal(s.board, left[n]) and s.history.size() == 1, "tray %d is as it was left" % n)
	for n in range(20, 45):
		s.open_number(n)
		s.collect(s.way[0])
	expect(s.parked.size() == State.PARKED_KEPT, "the newest twelve are kept (%d)" % s.parked.size())
	s.parked["n3"] = {"id": 4, "mode": "shore", "day": "", "start": [[9]]}
	expect(s.open_number(3) and s.history.is_empty(), "a damaged kept tray is dealt fresh")


func _after_the_end() -> void:
	fresh()
	var main := await launch()
	await set_tray(main, [[0, 0], [1], [2]])
	await tap_cell(main, Vector2i(0, 0))
	await tap_cell(main, Vector2i(0, 0))
	expect(main.sheet_kind == "end", "it ends")
	main.go_back()
	await settle(3)
	expect(main.screen == "home" and main.sheet_kind == "", "back from the end goes to the shores")
	main.show_play()
	await settle(3)
	await tap_cell(main, Vector2i(0, 0))
	expect(main.sheet_kind == "end", "a tap on a finished tray shows its end again")
	for n in range(1, Levels.COUNT + 1):
		main.state.cleared["n%d" % n] = true
	main.open_sheet("end")
	await settle(2)
	var shown: Array = []
	texts(main.sheet, shown)
	expect(shown.any(func(c: Control) -> bool: return c.text == "100 of 100 trays emptied"), "the last tray says all are done")
	await drop(main)


func _older_day_and_focus() -> void:
	fresh()
	var main := await launch()
	main.state.coach_done = true
	main.date_now = func() -> Dictionary: return {"year": 2027, "month": 1, "day": 2}
	main.open_today()
	await settle(2)
	main.state.collect(main.state.way[0])
	main.date_now = func() -> Dictionary: return {"year": 2027, "month": 1, "day": 3}
	main.show_home()
	await settle(2)
	var go: Button = find(main, "ContinueButton")
	expect(go.text.contains("2027-01-02"), "yesterday's tray is named by its date: %s" % go.text)
	main.show_play()
	await settle(2)
	expect(main.title_label.text == "2027-01-02", "and titled by it")
	main.open_sheet("help")
	await settle(2)
	expect(main.way_button.get_focus_mode_with_override() == Control.FOCUS_NONE, "keys cannot reach what a sheet covers")
	main.close_sheet()
	await settle(2)
	expect(main.way_button.get_focus_mode_with_override() != Control.FOCUS_NONE, "and can again afterwards")
	await drop(main)
