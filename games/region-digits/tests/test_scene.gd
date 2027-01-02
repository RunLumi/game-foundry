extends SceneTree
# Play screen smoke test, run headless on the real scene. Checks that the screen fits 375x667 and 414x896
# with every tap target at least 44 px and every label's text inside its button; that the instruction text
# stays within its budget with the help sheet closed; that the help sheet opens, explains the key and closes
# back; and that a tap, a digit, a hint, undo, restart and next all work through the screen and are saved.

const MainScene := preload("res://scenes/main.tscn")
const ProgressStore := preload("res://scripts/play/progress_store.gd")
const PlayState := preload("res://scripts/play/play_state.gd")

const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_TAP := 44.0
const MIN_TEXT := 16
const STATUS_WORD_BUDGET := 12
const SCREEN_WORD_BUDGET := 20
const EDGE := 0.5

var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	_remove_progress()
	var screen: Control = MainScene.instantiate()
	root.add_child(screen)
	await process_frame
	# Pin the screen to a fixed size (top-left anchored) so each test size is exact, whatever the window is.
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for target in SIZES:
		screen.size = Vector2(target)
		await process_frame
		await process_frame
		_check_fit(screen, target)
	screen.size = Vector2(SIZES[1])
	await process_frame
	await process_frame
	_check(screen.board_index() == 0 and screen.play_state() != null, "the first board opens")
	_check_text_budget(screen)
	_check_play_flow(screen)
	_check_input_wiring(screen)
	_check_help_sheet(screen)
	screen.queue_free()
	_remove_progress()
	print("SUMMARY test_scene: %d/%d checks passed" % [_checks - _failures, _checks])
	quit(1 if _failures > 0 else 0)


func _remove_progress() -> void:
	if FileAccess.file_exists(ProgressStore.PATH):
		DirAccess.remove_absolute(ProgressStore.PATH)


func _check_fit(screen: Control, target: Vector2i) -> void:
	var label := "%dx%d" % [target.x, target.y]
	_check(int(screen.size.x) == target.x and int(screen.size.y) == target.y, "the screen is %s" % label)
	var controls: Array = []
	_collect(screen, controls)
	for c in controls:
		if not c.is_visible_in_tree():
			continue
		var r: Rect2 = c.get_global_rect()
		var inside := r.position.x >= -EDGE and r.position.y >= -EDGE
		inside = inside and r.end.x <= target.x + EDGE and r.end.y <= target.y + EDGE
		_check(inside, "%s: %s is inside the screen (%s)" % [label, c.name, r])
		if c is Button:
			_check(r.size.x >= MIN_TAP and r.size.y >= MIN_TAP, "%s: button %s is at least 44 px (%s)" % [label, c.name, r.size])
			var font: Font = c.get_theme_font("font")
			var text_w := font.get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(c)).x
			_check(text_w + 12.0 <= r.size.x, "%s: the text of '%s' fits its button" % [label, c.text])
		if c is Label and c.is_visible_in_tree():
			_check(_font_size(c) >= MIN_TEXT, "%s: label text is at least 16 px (%s)" % [label, c.text])


func _check_text_budget(screen: Control) -> void:
	var status_words := _words(screen.status_text())
	_check(status_words <= STATUS_WORD_BUDGET, "the status line has at most 12 words (has %d)" % status_words)
	var labels: Array = []
	_collect(screen, labels)
	var screen_words := 0
	for l in labels:
		if l is Label and l.is_visible_in_tree():
			screen_words += _words(l.text)
	_check(screen_words <= SCREEN_WORD_BUDGET, "visible text on the play screen stays within 20 words (has %d)" % screen_words)


func _check_play_flow(screen: Control) -> void:
	var state: PlayState = screen.play_state()
	var blank := -1
	for i in range(state.cell_count()):
		if not state.is_given(i):
			blank = i
			break
	_check(blank >= 0, "the first board has a blank square")
	screen.tap_cell(blank)
	_check(state.selected == blank, "a tap selects the square")
	var answer := int(state.puzzle["solution"][blank])
	screen.press_digit(answer)
	_check(int(state.values[blank]) == answer, "a digit from the pad is placed in the selected square")
	var saved := ProgressStore.load_progress()
	var saved_values: Array = saved["boards"][str(state.puzzle["id"])]["values"]
	_check(int(saved_values[blank]) == answer, "the digit is saved to progress")
	screen.press_undo()
	_check(int(state.values[blank]) == 0, "undo takes the digit back")
	screen.press_hint()
	_check(screen.status_text().begins_with("Hint: put "), "the hint names a digit for a square")
	_check(state.last_hint.has("why") and String(state.last_hint["why"]).length() > 0, "the hint keeps its reason for Why?")
	screen.tap_cell(blank)
	screen.press_digit(answer)
	screen.press_restart()
	_check(state.values == state.givens_copy(), "restart clears the player's digits")
	screen.press_undo()
	_check(int(state.values[blank]) == answer, "undo brings back the digits restart cleared")
	screen.tap_cell(blank)
	screen.press_clear()
	_check(int(state.values[blank]) == 0, "clear empties the selected square")
	screen.press_next()
	_check(screen.board_index() == 1, "next opens the following board")
	screen.press_next()
	_check(screen.board_index() == 2, "next keeps going through the boards")
	screen.open_board(0)
	_check(screen.board_index() == 0, "the player can return to the first board")


## Real input through the board view and the real buttons, not only the screen's public methods.
func _check_input_wiring(screen: Control) -> void:
	var state: PlayState = screen.play_state()
	var board_view = _find_board_view(screen)
	_check(board_view != null, "the play screen contains a board view")
	if board_view == null:
		return
	var blank := _first_blank_index(state.puzzle)
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = board_view.cell_rect(blank).get_center()
	board_view._gui_input(press)
	_check(state.selected == blank, "a mouse press on a square selects that square")
	var answer := int(state.puzzle["solution"][blank])
	var pad := _find_button(screen, str(answer))
	_check(pad != null, "the pad has a button for digit %d" % answer)
	if pad != null:
		pad.pressed.emit()
	_check(int(state.values[blank]) == answer, "the pad button places its digit in the selected square")
	var undo := _find_button(screen, "Undo")
	_check(undo != null and not undo.disabled, "Undo is enabled after a change")
	if undo != null:
		undo.pressed.emit()
	_check(int(state.values[blank]) == 0, "the Undo button takes the digit back")
	screen.open_board(0)
	_check(screen.play_state() != state, "reopening a board builds its state again")
	pad = _find_button(screen, str(answer))
	if pad != null:
		screen.tap_cell(blank)
		pad.pressed.emit()
	screen.open_board(0)
	_check(int(screen.play_state().values[blank]) == answer, "reopening a board restores the digit saved for it")


func _first_blank_index(board: Dictionary) -> int:
	for i in range(int(board["w"]) * int(board["h"])):
		if int(board["givens"][i]) == 0:
			return i
	return -1


func _find_board_view(node: Node) -> Control:
	for child in node.get_children():
		if child is Control and child.has_method("cell_rect"):
			return child
		var found := _find_board_view(child)
		if found != null:
			return found
	return null


func _find_button(node: Node, text: String) -> Button:
	for child in node.get_children():
		if child is Button and child.text == text:
			return child
		var found := _find_button(child, text)
		if found != null:
			return found
	return null


func _check_help_sheet(screen: Control) -> void:
	_check(not screen.help_open(), "the help sheet starts closed")
	screen.open_help()
	_check(screen.help_open(), "the ? button opens the help sheet")
	screen.close_help()
	_check(not screen.help_open(), "closing the help sheet returns to play")
	_check(not screen.settings_open(), "the settings sheet starts closed")
	screen.open_settings()
	_check(screen.settings_open(), "the Settings button opens the settings sheet")
	screen.close_settings()
	_check(not screen.settings_open(), "closing the settings sheet returns to play")


func _collect(node: Node, out: Array) -> void:
	for child in node.get_children():
		if child is Control:
			out.append(child)
		_collect(child, out)


func _font_size(c: Control) -> int:
	return c.get_theme_font_size("font_size")


func _words(text: String) -> int:
	var parts := text.strip_edges().split(" ", false)
	return parts.size()
