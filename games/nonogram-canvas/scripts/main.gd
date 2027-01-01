extends Control
## Nonogram Canvas: paint the squares the numbers ask for, and the picture gets its colors.
## One page: the board's name (opens the pictures), "?" and menu, the canvas on the easel, one line of text,
## the tools and the keys. Rules are in rules.gd, reasons in hints.gd, boards in boards.gd, sheets in sheets.gd.

const SafeArea = preload("res://scripts/safe_area.gd")
const SafeFile = preload("res://scripts/safe_file.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Days = preload("res://scripts/days.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const Keys = preload("res://scripts/keys.gd")
const Easel = preload("res://scripts/easel.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Nonogram Canvas"
const SETTINGS_PATH := "user://settings.json"
const MAX_WIDTH := 640.0
const LINE_PX := 17
const HISTORY_LIMIT := 400
const RELEASE := 12  # the build number in export_presets.cfg
const REST_S := 3.0  # quiet seconds under a finished picture before a review may be asked for
const SMALL_SQUARE := 22.0  # below this a canvas opens close up

## The board on the easel: one of the shelves, or a tile of a day in a state of its own.
var state: Dictionary = {}
## The shelves while a tile is on the easel, otherwise empty. A tile never changes them.
var shelf_state: Dictionary = {}
var tile_date := ""  # stays the day it was opened for when midnight passes
var days: Dictionary = {}
var board: Dictionary = {}
var history: Array = []
var tool := Rules.PAINT
var close_choice := -1  # the player's choice for close-up: -1 none yet, 0 off, 1 on
var easel: Easel
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var page_scroll: ScrollContainer
var board_button: Button
var status_label: Label
var brush_button: Keys.SignKey
var note_button: Keys.SignKey
var closer_button: Keys.SignKey
var undo_button: Keys.SignKey
var restart_button: Keys.SignKey
var hint_button: Keys.SignKey
var help_button: Keys.SignKey
var menu_button: Keys.SignKey
var next_button: Button

var _margin: MarginContainer
var _line := ""
var _hint_text := ""
var _why := ""
var _shown_mistake := ""
var _after := ""  # what a hint said after it was carried out
var _solve_note := ""
var _counted := false  # this finish of the open board was already counted
var _histories: Dictionary = {}
var _stroke: Dictionary = {}  # {"before", "from", "count"} while a finger paints
var _review := ReviewBridge.new()


func _ready() -> void:
	motion.watch_buttons(self)
	Display.load_settings()
	state = Progress.load_saved()
	days = Days.load_saved()
	_read_settings()
	I18n.apply(lang)
	_review.load_state()
	_build_view()
	_load_board()
	if days["open"] != "":
		open_tile(days["open"])


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST] and easel != null:
		end_stroke()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if sheets != null and sheets.is_open():
			sheets.back()
		elif on_tile():
			close_tile()
		else:
			get_tree().quit()


# ── settings ────────────────────────────────────────────────────────────────
func _read_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	motion.reduced_motion = json.data.get("reduced_motion") is bool and json.data["reduced_motion"]
	lang = I18n.saved(json.data.get("lang", ""))
	if json.data.get("close_up") is float:
		close_choice = clampi(int(json.data["close_up"]), -1, 1)


func _write_settings() -> void:
	if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"reduced_motion": motion.reduced_motion, "lang": lang, "close_up": close_choice})):
		push_warning(TITLE + ": settings could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	easel.still = value
	_refresh()
	_write_settings()


func set_language(code: String) -> void:
	lang = code
	I18n.apply(lang)
	for text in ["_solve_note", "_hint_text", "_why", "_after"]:
		set(text, "")  # sentences in the old language
	_write_settings()


## Builds the page again in the present language; the board and its history stay.
func relocalize() -> void:
	sheets.close_all()
	for child in page_scroll.get_children():
		page_scroll.remove_child(child)
		child.queue_free()
	_build_view()
	_load_board()


## Fonts for the present language; `with_names` adds every language's own name for the list.
func font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_display], with_names):
		TranslationServer.set_locale("en")  # no font on this device draws the language: never blank text
		I18n.attach_fallbacks([f_ui, f_ui_bold, f_display], with_names)


## The game's name stays the same in every language.
func localization_exempt() -> Array:
	return [TITLE]


# ── the page ────────────────────────────────────────────────────────────────
func _build_view() -> void:
	f_display = Look.display()
	f_ui = Look.ui(460)
	f_ui_bold = Look.ui(660)
	font_fallbacks()
	theme = Theme.new()
	theme.default_font = f_ui_bold
	theme.default_font_size = 17
	for item in ["scroll", "grabber", "grabber_highlight", "grabber_pressed"]:
		var bar := Keys.box(P.CLEAR if item == "scroll" else P.EDGE, P.CLEAR, 0, 4)
		bar.content_margin_left = 4.0
		bar.content_margin_right = 4.0
		theme.set_stylebox(item, "VScrollBar", bar)
	layout_direction = I18n.direction()
	if page_scroll == null:
		_build_room()
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_top", 6)
	_margin.add_theme_constant_override("margin_bottom", 10)
	page_scroll.add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_margin.add_child(column)
	_build_header(column)
	easel = Easel.new()
	easel.name = "Easel"
	easel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	easel.still = motion.reduced_motion
	easel.pressed_at.connect(press)
	easel.moved_to.connect(drag)
	easel.released.connect(lift)
	easel.rested.connect(_hung)
	column.add_child(easel)
	status_label = Keys.label(column, "", f_ui, LINE_PX, P.ON_WALL, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	_build_keys(column)
	_fit_column()
	Display.watch(self)


## What stays for the life of the scene: the wall, its skirting, and the layer for sheets.
func _build_room() -> void:
	var wall := ColorRect.new()
	wall.color = P.WALL
	wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	page_scroll.resized.connect(_fit_column)
	sheets = Sheets.new(self)
	sheets.layer = Control.new()
	sheets.layer.name = "SheetLayer"
	sheets.layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part in [wall, page_scroll, sheets.layer]:
		add_child(part)
		part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := page_scroll
	SafeArea.attach(scroll)
	SafeArea.attach(sheets.layer)


func _fit_column() -> void:
	if not is_instance_valid(_margin):
		return
	var side := int(maxf(8.0, (page_scroll.size.x - MAX_WIDTH) * 0.5))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	fit_easel.call_deferred()


## The easel takes the height that is left. Two lines of text always have their place.
func fit_easel() -> void:
	if not is_instance_valid(easel) or board.is_empty() or not easel.is_inside_tree():
		return
	_fit_line()
	var px := roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0))
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	var others := _margin.get_combined_minimum_size().y - easel.custom_minimum_size.y
	easel.custom_minimum_size.y = floorf(maxf(220.0, easel.height_for(minf(page_scroll.size.x - 16.0, MAX_WIDTH), page_scroll.size.y - others)))
	_settle_close_up.call_deferred()


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	board_button = Keys.wide("", func() -> void: sheets.open_pictures(board_button), "room", false, 20)
	board_button.name = "BoardKey"
	board_button.custom_minimum_size.y = 48
	header.add_child(board_button)
	help_button = Keys.sign_key("help", I18n.t("Help"), func() -> void: sheets.open_help(help_button))
	help_button.text = "?"
	help_button.add_theme_font_size_override("font_size", 24)
	menu_button = Keys.sign_key("menu", I18n.t("Menu"), func() -> void: sheets.open_menu())
	for key in [help_button, menu_button]:
		key.custom_minimum_size = Vector2(48, 48)
		key.add_theme_font_override("font", Look.ui(700))  # without the tall fallback fonts
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(key)


func _key_row(column: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "KeyRow"
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 7)
	column.add_child(row)
	return row


## One row: the tools on the left, what helps on the right.
func _build_keys(column: VBoxContainer) -> void:
	var row := _key_row(column)
	brush_button = Keys.sign_key("brush", I18n.t("do|Paint"), set_tool.bind(Rules.PAINT))
	note_button = Keys.sign_key("note", I18n.t("Mark as empty"), set_tool.bind(Rules.MARK))
	closer_button = Keys.sign_key("closer", I18n.t("Close-up"), _toggle_close_up)
	undo_button = Keys.sign_key("undo", I18n.t("Undo"), _undo)
	restart_button = Keys.sign_key("restart", I18n.t("Start again"), _restart)
	hint_button = Keys.sign_key("hint", I18n.t("Hint"), _hint)
	hint_button.accessibility_description = I18n.t("Shows where to look and why. Press again and it makes that step.")
	next_button = Keys.wide("", _next, "lead", false, 21)
	next_button.custom_minimum_size.y = 56
	next_button.size_flags_stretch_ratio = 3.2
	for key in [brush_button, note_button, closer_button, undo_button, restart_button, hint_button, next_button]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
	brush_button.size_flags_stretch_ratio = 1.35
	note_button.size_flags_stretch_ratio = 1.35


# ── the board ───────────────────────────────────────────────────────────────
func _load_board() -> void:
	board = Boards.make(int(state["level"]))
	history = _histories.get_or_add(_key_of_board(), [])
	_counted = is_solved()
	_solve_note = ""
	_stroke = {}
	tool = Rules.PAINT
	HintLog.reset_pending()
	_clear_hint()
	easel.open(board, state["marks"], is_solved())
	_refresh()
	fit_easel.call_deferred()


func is_solved() -> bool:
	return Rules.complete(board, state["marks"])


func set_tool(new_tool: int) -> void:
	end_stroke()
	tool = new_tool
	Feedback.play("tap", self)
	_refresh()


func _settle_close_up() -> void:
	if not is_instance_valid(easel) or not easel.is_inside_tree():
		return
	easel.measure()
	var wish := close_choice == 1 or close_choice == -1 and easel.has_close_up() and easel._whole_cell() < SMALL_SQUARE
	if wish != easel.close_up:
		easel.set_close_up(wish)
	_refresh_keys()


func _toggle_close_up() -> void:
	end_stroke()
	close_choice = 0 if easel.close_up else 1
	_write_settings()
	easel.set_close_up(close_choice == 1)
	Feedback.play("tap", self)
	_refresh_keys()


func press(cell: int) -> void:
	if is_solved():
		return  # a finished picture changes by Undo and "Start again" only
	if not _stroke.is_empty():
		lift()  # the keyboard paints while a finger does
	_stroke = {"before": state["marks"], "from": cell, "count": 0}
	drag(cell)


func drag(cell: int) -> void:
	if _stroke.is_empty():
		return
	var done := Rules.stroke(board, _stroke["before"], tool, _stroke["from"], cell)
	if done["state"] == state["marks"] and _stroke["count"] > 0:
		return
	_stroke["count"] = done["touched"].size()
	_clear_hint()
	HintLog.reset_pending()
	_after = ""
	state = Progress.with_marks(state, done["state"])
	easel.show_state(done["state"])
	Feedback.play("place", self)
	_say(str(_stroke["count"]) if _stroke["count"] > 1 else "")


## The stroke is over: one step for Undo.
func lift() -> void:
	if _stroke.is_empty():
		return
	var before: Array = _stroke["before"]
	var last := easel.at_cell
	_stroke = {}
	if before != state["marks"]:
		_remember(before)
		if is_solved():
			_finish(last)
		else:
			if _new_lines(before) > 0:
				Feedback.play("chime", self)
			_save()
	_refresh()


func end_stroke() -> void:
	if not _stroke.is_empty():
		easel.rest()
		lift()


func _new_lines(before: Array) -> int:
	return Rules.lines_done(board, state["marks"]) - Rules.lines_done(board, before)


func _finish(from: int) -> void:
	if not _counted:  # taking the last square away and painting it again is no second round
		_review.record_completion(_review.completions() + 1)
		if on_tile():
			Daily.record_solve(tile_date)
			if not tile_date in days["done"]:
				days["done"].append(tile_date)
		else:
			_solve_note = Milestones.record(str(int(state["level"])), Boards.COUNT)
	_counted = true
	_save()
	easel.finish(maxi(0, from))
	Feedback.play("solve", self)
	next_button.visible = true
	next_button.disabled = false
	next_button.grab_focus(true)


func _hung() -> void:
	get_tree().create_timer(REST_S).timeout.connect(_at_rest)


## Asks only while a finished, saved picture is on the page and nothing else is open.
func _at_rest() -> void:
	_review.maybe_request_review(RELEASE, is_solved() and not sheets.is_open())


func _remember(before: Array) -> void:
	history.append(before)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


func _undo() -> void:
	end_stroke()
	if not history.is_empty():
		_replace(history.pop_back())


## Starting again can itself be undone.
func _restart() -> void:
	end_stroke()
	if Rules.is_blank(state["marks"]):
		return
	_remember(state["marks"])
	_counted = false
	HintLog.forget(_key_of_board())
	_replace(Rules.blank(board))


func _replace(marks: Array) -> void:
	HintLog.reset_pending()
	_clear_hint()
	_after = ""
	state = Progress.with_marks(state, marks)
	_save()
	easel.solved = is_solved()
	easel.show_state(marks)
	easel.measure()
	Feedback.play("tap", self)
	_refresh()


# ── hint ────────────────────────────────────────────────────────────────────
## The first press shows a line, the squares and the reason; a second press on the same board does it.
func _hint() -> void:
	end_stroke()
	if is_solved():
		return
	var hint := Hints.next_hint(board, state["marks"])
	if hint["kind"] == "none":
		return
	var action := HintLog.step(_key_of_board(), str(state["marks"]), hint)
	var clear: bool = hint["kind"] == "mistake" and _shown_mistake == str(state["marks"])
	if action == "reveal" or clear:
		var marks: Array = state["marks"].duplicate()
		for c in hint["cells"]:
			marks[c] = hint["value"]
		_remember(state["marks"])
		_replace(marks)
		_why = hint["text"] if action == "reveal" else ""
		_after = hint["reveal_text"]
		if is_solved():
			_after = ""
			_finish(hint["cells"][0])
		_refresh()
		return
	_clear_hint()
	_shown_mistake = str(state["marks"]) if hint["kind"] == "mistake" else ""
	_why = hint["text"]
	_hint_text = hint["text"]
	easel.hint_cells = hint["cells"]
	easel.hint_value = hint["value"]
	easel.hint_line = Vector2i(hint["line"], int(hint["down"]))
	easel._bring_in(hint["cells"][-1])
	easel._bring_in(hint["cells"][0])
	Feedback.play("tap", self)
	_refresh()


func _clear_hint() -> void:
	_shown_mistake = ""
	_hint_text = ""
	_why = ""
	easel.hint_cells = []
	easel.hint_line = Vector2i(-1, 0)


## Why the last hint said what it said, for the "?" sheet; "" when there was none.
func why_text() -> String:
	return _why


func _key_of_board() -> String:
	return Daily.level_key(tile_date) if on_tile() else str(int(state["level"]))


# ── moving between boards ───────────────────────────────────────────────────
func _next() -> void:
	if on_tile():
		sheets.open_wall(next_button)
		return
	var mural := Boards.mural_of(int(state["level"]))
	var index := Progress.next_open(state, int(state["level"]))
	if mural >= 0:
		sheets.open_mural(mural, next_button)
	elif index < 0:
		sheets.open_pictures(next_button)
	else:
		open_board(index)


## Opens any board of the shelves; one that was begun keeps its squares.
func open_board(index: int) -> void:
	close_tile()
	if index < 0 or index >= Boards.COUNT or index == int(state["level"]):
		return
	if is_solved():
		_histories.erase(_key_of_board())  # it opens empty next time, and so does Undo
		HintLog.forget(_key_of_board())
	var way := 1 if index >= int(state["level"]) else -1
	state = Progress.with_level(state, index)
	_save()
	_load_board()
	motion.slide_swap(easel, way)


func on_tile() -> bool:
	return not shelf_state.is_empty()


func open_tile(date_key: String) -> void:
	if on_tile():
		if date_key == tile_date:
			return
		_leave_tile()
	shelf_state = state
	tile_date = date_key
	state = Progress.with_marks(Progress.on_board(Boards.day_index(date_key)), Days.squares_of(days, date_key))
	_save()
	_load_board()


func close_tile() -> void:
	if on_tile():
		_leave_tile()
		_save_days("")
		_load_board()


func _leave_tile() -> void:
	_keep_tile()
	state = shelf_state
	shelf_state = {}


func _keep_tile() -> void:
	if Rules.is_blank(state["marks"]) or is_solved():
		days["kept"].erase(tile_date)
	else:
		days["kept"][tile_date] = state["marks"]


## "Today's board is solved" only when its tile is done, also on the day version 1.0 was updated.
func day_text(date_key: String) -> String:
	if Daily.is_solved(date_key) and not date_key in days["done"]:
		return I18n.t("A new board is ready today.")
	return Daily.status_text(date_key)


func _save_days(open_date: String) -> void:
	days["open"] = open_date
	if not Days.save(days):
		push_warning(TITLE + ": the tile could not be saved.")


func _save() -> void:
	if on_tile():
		_keep_tile()
		_save_days(tile_date)
	elif not Progress.save(state):
		push_warning(TITLE + ": progress could not be saved.")


# ── what the page says ──────────────────────────────────────────────────────
func board_title() -> String:
	if on_tile():
		return "%s · %s" % [I18n.t("wall|Tiles"), I18n.t("Today's board") if tile_date == Daily.today() else short_date(tile_date)]
	var index := int(state["level"])
	var mural := Boards.mural_of(index)
	if mural >= 0:
		return "%s · %d" % [sheets.mural_name(mural), index - Boards.mural_first(mural) + 1]
	return "%s · %d" % [Boards.shelf_name(Boards.shelf_of(index)), Boards.number_of(index)]


## Day and month in figures, as 5.12.: the same in every language.
static func short_date(date_key: String) -> String:
	var parts := date_key.split("-")
	return "%d.%d." % [int(parts[2]), int(parts[1])]


func _refresh() -> void:
	var solved := is_solved()
	board_button.text = board_title()
	board_button.add_theme_font_override("font", sheets.title_font(board_button.text))
	board_button.accessibility_name = "%s. %s" % [board_button.text, I18n.t("Books")]
	easel.set_coach(_coach_row())
	if _stroke.is_empty():
		_say(_status_line(solved))
		_name_squares()
	_refresh_keys()
	easel.queue_redraw()


func _refresh_keys() -> void:
	var solved := is_solved()
	undo_button.disabled = history.is_empty()
	restart_button.disabled = Rules.is_blank(state["marks"])
	for key in [brush_button, note_button, hint_button]:
		key.visible = not solved
		key.disabled = solved
	closer_button.visible = easel.has_close_up()
	brush_button.chosen = tool == Rules.PAINT
	note_button.chosen = tool == Rules.MARK
	closer_button.chosen = easel.close_up
	for pair in [[brush_button, tool == Rules.PAINT], [note_button, tool == Rules.MARK], [closer_button, easel.close_up]]:
		pair[0].toggle_mode = true
		pair[0].set_pressed_no_signal(pair[1])
	next_button.visible = solved
	next_button.disabled = not solved
	next_button.text = _next_text()
	next_button.accessibility_name = next_button.text
	for key in [undo_button, restart_button, hint_button]:
		key.queue_redraw()


func _next_text() -> String:
	if on_tile():
		return I18n.t("See the wall")
	if Boards.mural_of(int(state["level"])) >= 0:
		return I18n.t("See the mural")
	return I18n.t("Next") if Progress.next_open(state, int(state["level"])) >= 0 else I18n.t("Books")


func _say(text: String) -> void:
	_line = text
	_fit_line()


## The line never takes more than two rows, so the canvas never moves. What is too long first loses the
## extra size of Larger text, then everything after its first sentence; "?" and a screen reader have it all.
func _fit_line() -> void:
	status_label.accessibility_name = _line
	for words in [_line, first_sentence(_line)]:
		status_label.text = words
		for px in range(roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0)), LINE_PX - 1, -1):
			if status_label.get_theme_font_size("font_size") != px:
				status_label.add_theme_font_size_override("font_size", px)
			if status_label.size.x < 60.0 or status_label.get_line_count() <= 2:
				return


static func first_sentence(text: String) -> String:
	for i in text.length() - 1:
		if text[i] in "。।" or (text[i] in ".!?།။።։۔" and text[i + 1] == " "):
			return text.substr(0, i + 1)
	return text


func _status_line(solved: bool) -> String:
	if solved:
		var words := [I18n.t("The picture is done."), day_text(tile_date) if on_tile() and tile_date == Daily.today() else _solve_note,
			HintLog.solved_note(_key_of_board())]
		return " ".join(PackedStringArray(words.filter(func(s: String) -> bool: return s != "")))
	if _hint_text != "":
		return _hint_text
	if _after != "":
		return _after
	var marks: Array = state["marks"]
	if _is_lesson():
		if _coach_row() >= 0:
			return I18n.t("The 5 means: five squares side by side. Paint the whole row.")
		return I18n.t("Good. Every number is a stretch of painted squares.")
	if Rules.is_blank(marks):
		return ""
	return I18n.t("Lines done: %d of %d") % [Rules.lines_done(board, marks), int(board["n"]) * 2]


func _is_lesson() -> bool:
	return not on_tile() and int(state["level"]) == Boards.START and not Progress.is_done(state, Boards.START)


## The row of the first board that is all painted, until it is.
func _coach_row() -> int:
	if not _is_lesson() or _hint_text != "":
		return -1
	for k in int(board["n"]):
		if board["rows"][k] == [int(board["n"])]:
			return -1 if Rules.line_done(board, state["marks"], k, false) else k
	return -1


## "done", "begun" or "open", with "here_" in front of the board of the shelves one is on.
func mark_of(index: int) -> String:
	var shelves: Dictionary = shelf_state if on_tile() else state
	var mark := "done" if Progress.is_done(shelves, index) else ("begun" if Progress.is_begun(shelves, index) else "open")
	return "here_" + mark if index == int(shelves["level"]) else mark


## What a screen reader says for each square.
func _name_squares() -> void:
	var n: int = board["n"]
	var words := {0: I18n.t("Empty"), Rules.PAINT: I18n.t("Painted"), Rules.MARK: I18n.t("Stays empty")}
	var hint := I18n.t("The hint means this square")
	var place := I18n.t("Row %d, column %d")
	var beside := I18n.t("Numbers of the row: %s")
	var above := I18n.t("Numbers of the column: %s")
	for c in easel.cells.size():
		var text := "%s. %s. %s. %s" % [words[state["marks"][c]], place % [c / n + 1, c % n + 1],
			beside % _figures(board["rows"][c / n]), above % _figures(board["cols"][c % n])]
		easel.cells[c].accessibility_name = text + (". " + hint if c in easel.hint_cells else "")
		easel.cells[c].focus_mode = Control.FOCUS_NONE if is_solved() else Control.FOCUS_ALL


static func _figures(numbers: Array) -> String:
	return " ".join(PackedStringArray(numbers.map(func(v: int) -> String: return str(v)))) if not numbers.is_empty() else "0"


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if sheets.is_open():
		if event.keycode == KEY_ESCAPE:
			sheets.back()
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_BACKSPACE:
			_undo()
		KEY_H:
			_hint()
		KEY_X:
			if not is_solved():
				set_tool(Rules.PAINT if tool == Rules.MARK else Rules.MARK)
		_:
			return
	get_viewport().set_input_as_handled()


## States for store pictures and checks (tools/qa_shot.gd); never called by the game.
func qa_mode(mode: String) -> void:
	Qa.show(self, mode)
