extends "res://tests/base.gd"
## Faults found by the independent review of 1.1.0, each with the check that would have caught it.
const Feedback = preload("res://scripts/feedback.gd")
const HelpSheet = preload("res://scripts/help_sheet.gd")


func run() -> void:
	await _hint_on_nine()
	await _touch_taken_away()
	await _next_waits()
	await _focus_and_language()
	_old_day_and_badges()
	await _badge_file_survives()
	await _backup_settings()


func _write(name: String, data: Variant) -> void:
	var file := FileAccess.open("user://%s.json" % name, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


## A hint on 3x3 names its tile and place; the help explains the arrow; showing it counts as a hint.
func _hint_on_nine() -> void:
	clean()
	var g := await open_game()
	g.hint_button.pressed.emit()
	var value: int = int(g.part["entries"][g.board.hint_push])
	expect(g.board.hint_tiles == [value] and g.board.hint_cells == [g.tray["goal"].find(value)], "a 3x3 hint rings its tile and marks its place")
	expect(HelpSheet.SIGNS.any(func(s: Array) -> bool: return s[0] == "arrow"), "the help explains the arrow")
	while not g.is_solved():  # the player only looks at the hint and taps the tile
		if g.board.hint_push < 0:
			g.hint_button.pressed.emit()
		g.push(g.board.hint_push)
	expect(not g.state["best"].has("0"), "a solve by looking at hints is no best")
	await close_game(g)


func _touch_taken_away() -> void:
	clean()
	var g := await open_game()
	var cell := range(9).filter(func(c: int) -> bool: return Rules.line(3, g.part["entries"], c).size() == 1)[0] as int
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = g.board.cell_rect(cell).get_center()
	event.pressed = true
	g.board._gui_input(event)
	var end := event.duplicate() as InputEventMouseButton
	end.pressed = false
	end.canceled = true
	g.board._gui_input(end)
	await settle()
	expect(int(g.part["moves"]) == 0, "a touch that the system takes away pushes nothing")
	await close_game(g)


## The last tap on Hint must not press Next, which takes its place.
func _next_waits() -> void:
	clean()
	var g := await open_game()
	while not g.is_solved():
		g.hint_button.pressed.emit()
	expect(g.next_button.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Next takes no finger right after the end")
	await create_timer(g.SETTLE_S + 0.2).timeout
	expect(g.next_button.mouse_filter == Control.MOUSE_FILTER_STOP, "then it does")
	g.next_button.pressed.emit()
	await settle()
	var owner := root.gui_get_focus_owner()
	expect(owner != null and owner.is_visible_in_tree(), "the keyboard keeps its place after Next")
	await close_game(g)


func _focus_and_language() -> void:
	clean()
	var g := await open_game()
	g.hint_button.pressed.emit()
	var english: String = g.why_text()
	g.set_language("de")
	g.relocalize()
	expect(g.why_text() != "" and g.why_text() != english, "the reason follows the language")
	g.state = g.state.merged({"day": {"date": "2026-12-30", "entries": Trays.day("2026-12-30")["start"], "moves": 0, "back": [], "open": true}}, true)
	g._load_board()
	await settle()
	expect(g.round_label.accessibility_name.contains("2026-12-30"), "a board played past midnight shows its date")
	g.set_language("")
	await close_game(g)


func _old_day_and_badges() -> void:
	clean()
	var start: Array = Trays.make(20)["start"]
	var cell := range(9).filter(func(c: int) -> bool: return Rules.line(3, start, c).size() == 1)[0] as int
	var half := Rules.push(3, start, cell)
	_write("sliding_tiles_v1", {"version": 1, "level": 3, "unlocked": 4, "entries": Trays.make(3)["start"]})
	_write("daily_board", {"date": "2027-01-01", "open": true, "state": {"version": 1, "level": 20, "unlocked": 180, "entries": half}})
	_write("milestones", {"solved": range(180).map(func(i: int) -> String: return str(i))})
	var state := Save.read()
	expect(state["boards"].get("20", {}).get("entries") == half, "the day board of 1.0 keeps its tiles on its board")
	var said := " ".join(PackedStringArray(preload("res://scripts/words.gd").badges(state)))
	expect(said.contains("Every Board (180)"), "the badge for all boards of 1.0 stays: %s" % said)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://daily_board.json"))


func _badge_file_survives() -> void:
	clean()
	_write("milestones", {"solved": ["0", "1", "2"]})
	_write("sliding_tiles_v2", {"version": 2, "done": "x", "level": 4})
	Milestones._loaded = false
	var g := await open_game()
	expect(g.state["done"].size() == 3 and Milestones.solved_count() == 3, "a broken list of solved boards is mended from the badge file")
	await close_game(g)


func _backup_settings() -> void:
	clean()
	var g := await open_game()
	Display.set_large_text(true)
	Feedback.set_sound(false)
	HintLog.add("7")
	var text := Save.backup(g.state)
	Display.set_large_text(false)
	Feedback.set_sound(true)
	HintLog.clear_all()
	expect(g.adopt_backup(text), "the backup is taken")
	await settle()
	expect(Display.large_text and not Feedback.sound_on and HintLog.used("7") == 1, "with sound, text size and hint counts")
	var owner := root.gui_get_focus_owner()
	expect(owner != null and owner.is_visible_in_tree(), "the keyboard has a place after it")
	Display.set_large_text(false)
	Feedback.set_sound(true)
	await close_game(g)
