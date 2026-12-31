extends Control
## Star Atlas: one queen in every row, column and color. One screen: a row of stars for the ten
## boards around this one, the board, one line of text, one row of keys. Rules live in rules.gd and
## logic.gd, the boards in boards.gd, sheets in sheets.gd.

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
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const Keys = preload("res://scripts/keys.gd")
const Trail = preload("res://scripts/trail.gd")
const Plate = preload("res://scripts/plate.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Star Atlas"
const SETTINGS_PATH := "user://settings.json"
const MAX_WIDTH := 620.0
const LINE_PX := 17  # the line under the board, before Larger text
const HISTORY_LIMIT := 300
const RELEASE := 10  # the build number in export_presets.cfg
const REST_S := 2.0  # quiet seconds after a finished board before a review may be asked for

## The board on the screen: one of the books, or today's board in a state of its own.
var state: Dictionary = {}
## The books while today's board is open, otherwise empty. Today's board never changes them.
var journey_state: Dictionary = {}
## The day of the open daily board; it stays that day when midnight passes.
var daily_date := ""
var level: Dictionary = {}
var solution: Array = []
var history: Array = []
var cells: Array:
	get:
		return plate.cells if plate != null else []
var plate: Plate
var page_scroll: ScrollContainer
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var auto_cross := false  # small crosses on every square a queen rules out
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var title_label: Label
var round_label: Label
var trail: Trail
var progress_label: Label
var status_label: Label
var undo_button: Keys.IconKey
var restart_button: Keys.IconKey
var hint_button: Keys.IconKey
var help_button: Button
var menu_button: Keys.IconKey
var next_button: Button
var hint_text := ""
var _line := ""  # what the line under the board has to say, whole

var _page: ColorRect
var _margin: MarginContainer
var _why := ""
var _solve_note := ""
var _notes: Dictionary = {}  # badge lines of this session, by board
var _mistake_shown := ""
var _histories: Dictionary = {}  # steps back for every board of this session
var _counted := false  # this solve of the open board was already counted
var _stroke: Dictionary = {}  # {"before": entries, "value": cross or empty} while a finger draws
var _review := ReviewBridge.new()


func _ready() -> void:
	motion.watch_buttons(self)
	Display.load_settings()
	state = Progress.load_saved()
	_read_settings()
	I18n.apply(lang)
	_review.load_state()
	_build_view()
	_load_board()
	if DailyBoard.was_open(Daily.today()):
		open_daily()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST]:
		_on_stroke_ended()  # a stroke under way is kept when the app leaves the screen
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if sheets != null and sheets.is_open():
			sheets.back()
		elif in_daily():
			close_daily()
		else:
			get_tree().quit()


# ── settings ────────────────────────────────────────────────────────────────
## user://settings.json {"reduced_motion", "auto_cross": bool, "lang": String}, apart from the progress.
func _read_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	var data: Dictionary = json.data
	motion.reduced_motion = typeof(data.get("reduced_motion")) == TYPE_BOOL and data["reduced_motion"]
	auto_cross = typeof(data.get("auto_cross")) == TYPE_BOOL and data["auto_cross"]
	lang = I18n.saved(data.get("lang", ""))


func _write_settings() -> void:
	if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"reduced_motion": motion.reduced_motion,
			"auto_cross": auto_cross, "lang": lang})):
		push_warning(TITLE + ": settings could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	plate.still = value
	plate.show_entries(state["entries"])
	_write_settings()


func set_auto_cross(value: bool) -> void:
	auto_cross = value
	plate.auto_cross = value
	plate.show_entries(state["entries"])
	_write_settings()


func set_language(code: String) -> void:
	lang = code
	I18n.apply(lang)
	_notes = {}  # sentences in the old language
	_write_settings()


## Builds the page again in the present language; the board and its history stay.
func relocalize() -> void:
	var steps := history.duplicate()
	sheets.close_all()
	for child in page_scroll.get_children():
		page_scroll.remove_child(child)
		child.queue_free()
	_build_view()
	_load_board()
	history = steps
	_histories[_level_key()] = history
	_refresh()


## Fonts for the present language; `with_names` adds every language's own name for the list.
func font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_display], with_names):
		TranslationServer.set_locale("en")  # no font on this device draws the language: never blank text
		I18n.attach_fallbacks([f_ui, f_ui_bold, f_display], with_names)


## The game's name stays the same in every language.
func localization_exempt() -> Array:
	return [TITLE]


# ── view ────────────────────────────────────────────────────────────────────
func _build_view() -> void:
	f_display = Look.display()
	f_ui = Look.ui(500)
	f_ui_bold = Look.ui(700)
	font_fallbacks()
	theme = Theme.new()
	theme.default_font = f_ui_bold
	theme.default_font_size = 17
	var track := Keys.box(P.CLEAR)
	track.content_margin_left = 4.0
	track.content_margin_right = 4.0
	theme.set_stylebox("scroll", "VScrollBar", track)
	for item in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var grabber := Keys.box(P.EDGE, P.CLEAR, 0, 4)
		grabber.content_margin_left = 4.0
		grabber.content_margin_right = 4.0
		theme.set_stylebox(item, "VScrollBar", grabber)
	layout_direction = I18n.direction()
	if page_scroll == null:
		_build_frame()
	var column := _build_column()
	_build_header(column)
	_build_board(column)
	_build_keys(column)
	Display.watch(self)


## What stays for the life of the scene: the page color, the scrolling frame and the sheet
## layer. A change of language rebuilds only what is inside them.
func _build_frame() -> void:
	_page = ColorRect.new()
	_page.color = P.PAGE
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.resized.connect(_fit_column)
	page_scroll = scroll
	sheets = Sheets.new(self)
	sheets.sheet_layer = Control.new()
	sheets.sheet_layer.name = "SheetLayer"
	sheets.sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer in [scroll, sheets.sheet_layer]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	SafeArea.attach(sheets.sheet_layer)


## A column that fills the safe area, at most MAX_WIDTH wide, and scrolls only when a small
## window with larger text leaves no room.
func _build_column() -> VBoxContainer:
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_top", 8)
	_margin.add_theme_constant_override("margin_bottom", 12)
	page_scroll.add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_margin.add_child(column)
	_fit_column()
	return column


func _fit_column() -> void:
	if not is_instance_valid(_margin):
		return
	var side := int(maxf(8.0, (page_scroll.size.x - MAX_WIDTH) * 0.5))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	fit_plate.call_deferred()


## The board takes the height it can use before the sky above it gets any.
func fit_plate() -> void:
	if not is_instance_valid(plate) or plate.level.is_empty() or not plate.is_inside_tree():
		return
	# Two lines of text always have their place, so a message never moves the board.
	_fit_line()
	var px := roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0))
	# Tall scripts get what is left on a small phone; there a long hint may scroll the page.
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	var n := int(level["size"])
	var least := Plate.least_side(n) * n
	var others := _margin.get_combined_minimum_size().y - plate.custom_minimum_size.y
	var width := minf(page_scroll.size.x - 16.0, MAX_WIDTH)
	var best := minf(minf(width, Plate.MAX_SIDE * n), page_scroll.size.y - others)
	plate.custom_minimum_size.y = maxf(least, floorf(best))


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	title_label = Keys.label(header, TITLE, f_display, 26)
	title_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var help := Keys.icon("help", I18n.t("Help"), func() -> void: sheets.open_help(help_button))
	help.text = "?"
	help.add_theme_font_size_override("font_size", 24)
	help_button = help
	menu_button = Keys.icon("menu", I18n.t("Menu"), func() -> void: sheets.open_menu())
	for key in [help_button, menu_button]:
		key.custom_minimum_size = Vector2(48, 48)
		key.add_theme_font_override("font", Look.ui(700))  # without the tall fallback fonts
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(key)
	round_label = Keys.label(column, "", f_ui_bold, 17, P.MUTED)
	trail = Trail.new()
	trail.name = "Trail"
	trail.custom_minimum_size = Vector2(0, 46)
	trail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	trail.size_flags_stretch_ratio = 0.45
	trail.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for item in ["normal", "hover", "pressed", "disabled"]:
		trail.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	trail.add_theme_stylebox_override("focus", Keys.box(P.CLEAR, P.CREAM, 3))
	trail.pressed.connect(func() -> void: sheets.open_books(trail))
	column.add_child(trail)

func _build_board(column: VBoxContainer) -> void:
	plate = Plate.new()
	plate.name = "Plate"
	plate.size_flags_vertical = Control.SIZE_EXPAND_FILL
	plate.still = motion.reduced_motion
	plate.auto_cross = auto_cross
	plate.tapped.connect(_tap)
	plate.stroke_started.connect(_on_stroke_started)
	plate.stroked.connect(_on_stroked)
	plate.stroke_ended.connect(_on_stroke_ended)
	column.add_child(plate)
	progress_label = Keys.label(column, "", f_ui_bold, 20, P.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	status_label = Keys.label(column, "", f_ui, 17, P.CREAM, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.custom_minimum_size.y = 44
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE  # hints and warnings are read aloud


func _build_keys(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.name = "KeyRow"
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	undo_button = Keys.icon("undo", I18n.t("Undo"), _undo)
	restart_button = Keys.icon("restart", I18n.t("Start again"), _restart)
	hint_button = Keys.icon("hint", I18n.t("Hint"), _hint)
	hint_button.accessibility_description = I18n.t("Shows where to look and why. Press again and it makes that step.")
	next_button = Keys.wide("", _next, "primary", false, 22)
	next_button.custom_minimum_size.y = 56
	next_button.size_flags_stretch_ratio = 3.0
	for key in [undo_button, restart_button, hint_button, next_button]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)


# ── the board ───────────────────────────────────────────────────────────────
func _load_board() -> void:
	level = Boards.make(int(state["level"]))
	solution = Boards.queens(int(state["level"]))
	history = _histories.get_or_add(_level_key(), [])
	_counted = is_solved()
	_stroke = {}
	_solve_note = str(_notes.get(_level_key(), ""))
	HintLog.reset_pending()
	_clear_hint()
	plate.solved = is_solved()
	plate.open(level, state["entries"])
	_refresh()
	fit_plate.call_deferred()


func is_solved() -> bool:
	return Rules.complete(level, state["entries"])


## A tap goes round: cross, queen, empty. Where a small cross already says "ruled out", the first
## tap brings the queen: the note is there.
func _tap(index: int) -> void:
	if is_solved():
		return  # a finished board changes by Undo and "Start again" only
	var value := int(state["entries"][index])
	var noted: bool = auto_cross and value == 0 and Rules.ruled_out(level, state["entries"]).has(index)
	_set_entry(index, 1 if noted else [2, 0, 1][value])


func _set_entry(index: int, value: int) -> void:
	change([index], value)


## One change that can be undone, of one square or several: a tap, a hint.
func change(squares: Array, value: int) -> void:
	var entries: Array = state["entries"].duplicate()
	for i in squares:
		entries[i] = value
	_commit(entries, value)


func _commit(entries: Array, value: int) -> void:
	if entries == state["entries"]:
		return
	var before: Array = state["entries"]
	var was_solved := is_solved()
	_clear_hint()
	HintLog.reset_pending()
	_remember(before.duplicate())
	state = Progress.with_entries(state, entries)
	var solved := is_solved()
	if solved and not was_solved:
		_record_solve()
	_save()
	plate.solved = solved
	plate.show_entries(entries)
	_refresh()
	if solved and not was_solved:
		motion.celebrate(self, plate.middle(), [P.GOLD, P.CROWN, P.CREAM])
		next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
		get_tree().create_timer(REST_S).timeout.connect(_at_rest)
	else:
		Feedback.play(_sound_of(value), self)


# ── a finger across squares ─────────────────────────────────────────────────
## The first square decides: from a cross the stroke wipes crosses away, from anywhere else it
## crosses out. Queens stay. The whole stroke is one change for Undo.
func _on_stroke_started(index: int) -> void:
	if is_solved():
		return
	_stroke = {"before": state["entries"].duplicate(), "value": 0 if int(state["entries"][index]) == Rules.CROSS else Rules.CROSS}
	_clear_hint()
	HintLog.reset_pending()
	_on_stroked(index)


func _on_stroked(index: int) -> void:
	if _stroke.is_empty() or int(state["entries"][index]) == Rules.QUEEN or int(state["entries"][index]) == int(_stroke["value"]):
		return
	var entries: Array = state["entries"].duplicate()
	entries[index] = _stroke["value"]
	state = Progress.with_entries(state, entries)
	plate.show_entries(entries)
	Feedback.play("tap", self)


func _on_stroke_ended() -> void:
	if _stroke.is_empty():
		return
	var before: Array = _stroke["before"]
	_stroke = {}
	if before != state["entries"]:
		_remember(before)
		_save()
	_refresh()


func _sound_of(value: int) -> String:
	if value != Rules.QUEEN:
		return "tap"
	return "error" if not Rules.clashes(level, state["entries"]).is_empty() else "place"


func _remember(before: Array) -> void:
	history.append(before)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


## Today's board counts for its day, a board of the books for the badges.
func _record_solve() -> void:
	if not _counted:  # taking back the last queen and placing it again is no second round
		_review.record_completion(_review.completions() + 1)
	_counted = true
	if in_daily():
		Daily.record_solve(daily_date)
		return
	var note := Milestones.record(str(int(state["level"])), Boards.COUNT)
	if note != "":
		_notes[_level_key()] = note
	_solve_note = str(_notes.get(_level_key(), ""))


## Asks only while a finished, saved board is on the page and nothing else is open.
func _at_rest() -> void:
	_review.maybe_request_review(RELEASE, is_solved() and not sheets.is_open())


func _undo() -> void:
	if history.is_empty():
		return
	_replace_entries(history.pop_back())


## Starting again can itself be undone.
func _restart() -> void:
	var blank := Rules.blank(level)
	if state["entries"] == blank:
		return
	_remember(state["entries"].duplicate())
	_counted = false
	_replace_entries(blank)


func _replace_entries(entries: Array) -> void:
	HintLog.reset_pending()
	_clear_hint()
	state = Progress.with_entries(state, entries)
	_save()
	plate.solved = is_solved()
	plate.show_entries(entries)
	Feedback.play("tap", self)
	_refresh()


# ── hint ────────────────────────────────────────────────────────────────────
## The first press rings the place and says why; a second press on the same board makes the step.
func _hint() -> void:
	if is_solved():
		return
	var hint: Dictionary = Hints.next_hint(level, state["entries"], solution)
	var action := HintLog.step(_level_key(), str(state["entries"]), hint)
	var reason := str(hint["text"])
	if hint["kind"] == "mistake" and _mistake_shown == str(state["entries"]):
		_set_entry(int(hint["cells"][0]), 0)  # shown before: the second press takes the wrong mark away
		return
	_mistake_shown = str(state["entries"]) if hint["kind"] == "mistake" else ""
	if action == "reveal":
		var cell := int(hint["cells"][0])
		change(hint["cells"], int(hint["value"]))
		if not is_solved():
			_why = reason
			_ring(hint)
			_say(str(hint["reveal_text"]))
			plate.cells[cell].grab_focus(true)
		return
	_why = reason
	hint_text = reason
	_ring(hint)
	Feedback.play("tap", self)
	_refresh()
	if not hint["cells"].is_empty():
		plate.cells[int(hint["cells"][0])].grab_focus(true)


func _ring(hint: Dictionary) -> void:
	plate.hint_cells = hint["cells"]
	plate.hint_area = hint["area"] if hint["kind"] == "reveal" else []
	plate.queue_redraw()


func _clear_hint() -> void:
	_mistake_shown = ""
	hint_text = ""
	_why = ""
	plate.hint_cells = []
	plate.hint_area = []


## Why the last hint said what it said, for the "?" sheet; "" when there was none.
func why_text() -> String:
	return _why


## Key for the hint count: the board of the books, or today's date.
func _level_key() -> String:
	return Daily.level_key(daily_date) if in_daily() else str(int(state["level"]))


# ── moving between boards ───────────────────────────────────────────────────
func _next() -> void:
	if in_daily():
		close_daily()
		return
	var index := Progress.next_open(state, int(state["level"]))
	if index < 0:
		sheets.open_books(next_button)
	else:
		open_board(index)


## Opens any board of the books; an unfinished one keeps its marks.
func open_board(index: int) -> void:
	if in_daily():
		close_daily()
	if index < 0 or index >= Boards.COUNT or index == int(state["level"]):
		return  # the board one is on keeps its marks and its history
	var way := 1 if index >= int(state["level"]) else -1
	state = Progress.with_level(state, index)
	_save()
	_load_board()
	motion.slide_swap(plate, way)


func in_daily() -> bool:
	return not journey_state.is_empty()


func open_daily() -> void:
	if in_daily():
		return
	journey_state = state
	daily_date = Daily.today()
	var index := Boards.day_index(daily_date)
	state = Progress.daily_state(index)
	var saved: Dictionary = DailyBoard.state_for(daily_date)
	if int(saved.get("level", -1)) == index:
		state = Progress.with_entries(state, Progress.validated(saved, Boards.COUNT + Boards.DAY_COUNT - 1)["entries"])
	_save()
	_load_board()


func close_daily() -> void:
	if not in_daily():
		return
	DailyBoard.save(daily_date, false, state)
	state = journey_state
	journey_state = {}
	_load_board()


func _save() -> void:
	if in_daily():
		if not DailyBoard.save(daily_date, true, state):
			push_warning(TITLE + ": today's board could not be saved.")
	elif not Progress.save(state):
		push_warning(TITLE + ": progress could not be saved.")


# ── what the page says ──────────────────────────────────────────────────────
func _refresh() -> void:
	var index := int(state["level"])
	var solved := is_solved()
	round_label.text = "%s · %s" % [I18n.t("Today's board"), day_kind(daily_date)] if in_daily() \
		else "%s · %s" % [Boards.book_name(Boards.book_of(index)), I18n.t("Board %d") % Boards.number_of(index)]
	trail.show_marks([] if in_daily() else _ten_marks(index), index / Boards.PER_PAGE, I18n.t("Books"))
	progress_label.text = I18n.t("Every queen is in place") if solved \
		else I18n.t("Queens: %d of %d") % [Rules.stars(state["entries"]).size(), int(level["size"])]
	_say(_status_line(solved))
	plate.set_coach(_coach_cell())
	undo_button.disabled = history.is_empty()
	restart_button.disabled = state["entries"] == Rules.blank(level)
	hint_button.disabled = solved
	hint_button.visible = not solved
	next_button.visible = solved
	next_button.disabled = not solved
	next_button.text = _next_text()
	next_button.accessibility_name = next_button.text
	for key in [undo_button, restart_button, hint_button]:
		key.queue_redraw()
	_name_squares()


func _say(text: String) -> void:
	_line = text
	_fit_line()


## The line never takes more than two rows, so the board never moves. What is too long first loses
## the extra size of Larger text, then everything after its first sentence: the board shows the rest
## with rings, and the "?" sheet has the whole reason. A screen reader always gets it all.
func _fit_line() -> void:
	status_label.accessibility_name = _line
	var whole := _line
	for words in [whole, first_sentence(whole)]:
		status_label.text = words
		for px in range(roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0)), LINE_PX - 1, -1):
			if status_label.get_theme_font_size("font_size") != px:
				status_label.add_theme_font_size_override("font_size", px)
			if status_label.size.x < 60.0 or status_label.get_line_count() <= 2:
				return


static func first_sentence(text: String) -> String:
	for i in text.length() - 1:
		if text[i] in "。።" or (text[i] in ".।۔။។:։" and text[i + 1] == " "):
			return text.substr(0, i + 1)
	return text


## "Easy" to "Expert": how hard the board of a date is.
func day_kind(date_key: String) -> String:
	return Boards.book_name(Boards.DAY_BOOKS[Boards.weekday(date_key)])


func _status_line(solved: bool) -> String:
	if solved:
		return _solved_line()
	if hint_text != "":
		return hint_text
	var clashes := Rules.clashes(level, state["entries"])
	if not clashes.is_empty():
		match clashes[0][2]:
			"row":
				return I18n.t("Two queens stand in the same row.")
			"column":
				return I18n.t("Two queens stand in the same column.")
			"region":
				return I18n.t("Two queens stand on the same color.")
		return I18n.t("Two queens touch.")
	return _coach_line()


func _solved_line() -> String:
	var hints := HintLog.solved_note(_level_key())
	if in_daily():
		return " ".join(PackedStringArray([Daily.status_text(daily_date), hints])).strip_edges()
	return " ".join(PackedStringArray([_solve_note, hints])).strip_edges()


## On board 1 the page teaches while the hands play: each queen brings the next sentence.
func _coach_line() -> String:
	if in_daily() or int(state["level"]) != 0:
		return ""
	match Rules.stars(state["entries"]).size():
		0:
			if state["entries"].has(Rules.CROSS):
				return I18n.t("A cross means: no queen here. Tap it again for a queen.")
			return I18n.t("Tap a square.")
		1:
			return I18n.t("One queen in every row, every column and every color.")
		2:
			return I18n.t("Queens never touch, not even at a corner.")
	return I18n.t("Draw a finger across squares to cross out several.")


## The square the pointer rests on: the first queen of board 1, before any queen stands.
func _coach_cell() -> int:
	if in_daily() or int(state["level"]) != 0 or Progress.is_done(state, 0) or hint_text != "":
		return -1
	return int(solution[0]) if Rules.stars(state["entries"]).is_empty() else -1


func _next_text() -> String:
	if in_daily():
		return I18n.t("Back to the boards")
	return I18n.t("Next") if Progress.next_open(state, int(state["level"])) >= 0 else I18n.t("Books")


## "done", "begun" or "open", with "here_" in front of the board of the books one is on.
func mark_of(index: int) -> String:
	var journey: Dictionary = journey_state if in_daily() else state
	var mark := "done" if Progress.is_done(journey, index) else ("begun" if Progress.is_begun(journey, index) else "open")
	return "here_" + mark if index == int(journey["level"]) else mark


func _ten_marks(index: int) -> Array:
	var first := index / Boards.PER_PAGE * Boards.PER_PAGE
	return range(first, first + Boards.PER_PAGE).map(mark_of)


## What a screen reader says for each square. Colors are called by letters, in reading order.
func _name_squares() -> void:
	var n := Rules.side(level)
	var letters := {}
	for region in level["regions"]:
		if not letters.has(region):
			letters[region] = char(65 + letters.size())
	var clashing := {}
	for pair in Rules.clashes(level, state["entries"]):
		clashing[pair[0]] = true
		clashing[pair[1]] = true
	for i in plate.cells.size():
		var what := I18n.t(["empty", "queen", "cross"][int(state["entries"][i])])
		if clashing.has(i):
			what = I18n.t("queen, clashes with another queen")
		plate.cells[i].accessibility_name = I18n.t("Row %d, column %d, color %s: %s") % [i / n + 1, i % n + 1, letters[level["regions"][i]], what]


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
		_:
			return
	get_viewport().set_input_as_handled()


## States for store pictures and checks (tools/qa_shot.gd); never called by the game.
func qa_mode(mode: String) -> void:
	Qa.show(self, mode)
