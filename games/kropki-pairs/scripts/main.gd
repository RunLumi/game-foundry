extends Control
## Kropki Pairs: every row is a string of beads that already holds all its numbers. Two beads of a row
## change places until every pearl, every jet and every pair without a dot is true and no number is
## twice in a column. One screen: ten beads for the ten boards around this one, the board, two lines
## of text, the tools. Rules live in rules.gd and logic.gd, the boards in boards.gd, the drawing in
## strings.gd and amber.gd, sheets in sheets.gd.

const SafeArea = preload("res://scripts/safe_area.gd")
const SafeFile = preload("res://scripts/safe_file.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Boards = preload("res://scripts/boards.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Says = preload("res://scripts/says.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const Keys = preload("res://scripts/keys.gd")
const Trail = preload("res://scripts/trail.gd")
const Strings = preload("res://scripts/strings.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Kropki Pairs"
const SETTINGS_PATH := "user://settings.json"
const MAX_WIDTH := 600.0
const LINE_PX := 17  # the lines under the board, before Larger text
const LEAST_SQUARE := 44.0
const HISTORY_LIMIT := 400
const RELEASE := 10  # the build number in export_presets.cfg
const REST_S := 2.0  # quiet seconds after a finished board before a review may be asked for

## The board on the screen: one of the books, or today's board in a state of its own.
var state: Dictionary = {}
## The books while today's board is open, otherwise empty. Today's board never changes them.
var journey_state: Dictionary = {}
var daily_date := ""  # the day of the open daily board; it stays that day when midnight passes
var level: Dictionary = {}
var solution: Array = []
var history: Array = []  # steps back: [beads, knots, chosen bead, hints, swaps]
var board: Strings
var page_scroll: ScrollContainer
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var title_label: Label
var round_label: Label
var trail: Trail
var status_label: Label
var undo_button: Keys.IconKey
var knot_button: Keys.IconKey
var hint_button: Keys.IconKey
var help_button: Button
var menu_button: Keys.IconKey
var next_button: Button

var _margin: MarginContainer
var _line := ""  # what the lines under the board have to say, whole
var _thoughts: Array = []  # the hint being shown, thought by thought
var _thought := -1
var _why := PackedStringArray()
var _solve_note := ""
var _notes_said: Dictionary = {}  # badge lines of this session, by board
var _histories: Dictionary = {}  # steps back for every board of this session
var _counted := false  # this solve of the open board was already counted
var _review := ReviewBridge.new()


func _ready() -> void:
	motion.watch_buttons(self)
	Display.load_settings()
	state = Progress.load_saved()
	_count_badges()
	_read_settings()
	I18n.apply(lang)
	_review.load_state()
	_build_view()
	_load_board()
	if DailyBoard.was_open(Daily.today()):
		open_daily()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if sheets != null and sheets.is_open():
			sheets.back()
		elif in_daily():
			close_daily()
		else:
			get_tree().quit()


# ── settings ────────────────────────────────────────────────────────────────
## user://settings.json {"reduced_motion": bool, "lang": String}, apart from the progress.
func _read_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	var data: Dictionary = json.data
	motion.reduced_motion = typeof(data.get("reduced_motion")) == TYPE_BOOL and data["reduced_motion"]
	lang = I18n.saved(data.get("lang", ""))


func _write_settings() -> void:
	if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"reduced_motion": motion.reduced_motion, "lang": lang})):
		push_warning(TITLE + ": settings could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	board.still = value
	_write_settings()


func set_language(code: String) -> void:
	lang = code
	I18n.apply(lang)
	_notes_said = {}  # sentences in the old language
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
	_build_tools(column)
	Display.watch(self)


## What stays for the life of the scene: the page color, the scrolling frame and the sheet layer.
func _build_frame() -> void:
	var page := ColorRect.new()
	page.color = P.PAGE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	page_scroll.resized.connect(_fit_column)
	sheets = Sheets.new(self)
	sheets.sheet_layer = Control.new()
	sheets.sheet_layer.name = "SheetLayer"
	sheets.sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer in [page_scroll, sheets.sheet_layer]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		SafeArea.attach(layer)


## A column that fills the safe area, at most MAX_WIDTH wide. It scrolls only when a small window
## with larger text leaves no room.
func _build_column() -> VBoxContainer:
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_top", 8)
	_margin.add_theme_constant_override("margin_bottom", 10)
	page_scroll.add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_margin.add_child(column)
	_fit_column()
	return column


func _fit_column() -> void:
	if not is_instance_valid(_margin):
		return
	var side := int(maxf(10.0, (page_scroll.size.x - MAX_WIDTH) * 0.5))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	fit_board.call_deferred()


## The board is as large as the width and the free height allow, never with squares below 44.
func fit_board() -> void:
	if not is_instance_valid(board) or board.level.is_empty() or not board.is_inside_tree():
		return
	_fit_line()
	var px := roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0))
	# Two lines of text always have their place, so a message never moves the board.
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	# In a tall script on a small phone the row of ten gives its place to the board and the keys.
	trail.visible = true
	if _margin.get_combined_minimum_size().y - board.custom_minimum_size.y + LEAST_SQUARE * float(level["size"]) + 8.0 > page_scroll.size.y:
		trail.visible = false
	var others := _margin.get_combined_minimum_size().y - board.custom_minimum_size.y
	var width := minf(page_scroll.size.x - 20.0, MAX_WIDTH)
	var least := LEAST_SQUARE * float(level["size"]) + 8.0
	board.custom_minimum_size.y = maxf(minf(least, width), floorf(minf(width, page_scroll.size.y - others)))


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	title_label = Keys.label(header, TITLE, f_display, 27, P.ACCENT)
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
	trail.custom_minimum_size = Vector2(0, 44)
	trail.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for item in ["normal", "hover", "pressed", "disabled"]:
		trail.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	trail.add_theme_stylebox_override("focus", Keys.box(P.CLEAR, P.INK, 3))
	trail.pressed.connect(func() -> void: sheets.open_books(trail))
	column.add_child(trail)


func _build_board(column: VBoxContainer) -> void:
	board = Strings.new()
	board.name = "Strings"
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.layout_direction = Control.LAYOUT_DIRECTION_LTR
	board.font = Look.figures()
	board.still = motion.reduced_motion
	board.tapped.connect(_tap)
	board.dropped.connect(swap)
	column.add_child(board)
	status_label = Keys.label(column, "", f_ui, LINE_PX, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.name = "Status"
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE  # hints and warnings are read aloud


func _build_tools(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.name = "ToolRow"
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 10)
	column.add_child(row)
	undo_button = Keys.icon("undo", I18n.t("Undo"), _undo)
	knot_button = Keys.icon("knot", I18n.t("Tie"), _tie)
	hint_button = Keys.icon("hint", I18n.t("Hint"), _hint)
	hint_button.accessibility_description = I18n.t("Shows where to look and why. The last press puts the bead in its place and ties it.")
	next_button = Keys.wide("", _next, "primary", false, 22)
	next_button.size_flags_stretch_ratio = 3.0
	for key in [undo_button, knot_button, hint_button, next_button]:
		key.custom_minimum_size.y = 62
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)


# ── the board ───────────────────────────────────────────────────────────────
func _load_board() -> void:
	level = Boards.make(int(state["level"]))
	solution = Boards.solution(int(state["level"]))
	history = _histories.get_or_add(_level_key(), [])
	if history.is_empty() and not can_restart():
		_set_hints(0)  # a new round
	_counted = is_solved()
	_solve_note = str(_notes_said.get(_level_key(), ""))
	_forget_hint()
	board.solved = is_solved()
	board.open(level, state["entries"], state["knots"])
	_refresh()
	fit_board.call_deferred()


func is_solved() -> bool:
	return Rules.complete(level, state["entries"])


func can_restart() -> bool:
	return Progress.is_touched(state, int(state["level"]))


## The first tap lifts a bead, a tap on another one of its row swaps the two. A tap on the same bead
## puts it down, a tap in another row lifts a bead there.
func _tap(cell: int) -> void:
	if is_solved():
		return
	var from := board.selected
	var n: int = level["size"]
	if from >= 0 and from != cell and from / n == cell / n and not board.is_tied(from) and not board.is_tied(cell):
		swap(from, cell)
		return
	board.selected = -1 if from == cell else cell
	var why := _why
	_forget_hint()
	_why = why  # the "?" sheet keeps it until the board changes
	Feedback.play("tap", self)
	_refresh()


func swap(from: int, to: int) -> void:
	board.selected = -1
	if is_solved() or from == to or board.is_tied(from) or board.is_tied(to):
		_refresh()
		if not is_solved() and level["tied"].has(to):
			_say(I18n.t("This bead has silver ends. It is right and stays."))
		elif not is_solved() and board.is_tied(to):
			_say(I18n.t("A knot: you tied this bead to its place"))
		return
	change(_swapped(from, to), state["knots"], int(state["moves"]) + 1)


func _swapped(from: int, to: int) -> Array:
	var entries: Array = state["entries"].duplicate()
	entries[from] = state["entries"][to]
	entries[to] = state["entries"][from]
	return entries


## Ties the chosen bead to its place, or unties it. Silver ends stay.
func _tie() -> void:
	var cell := board.selected
	if is_solved():
		return
	if cell < 0:
		_say(I18n.t("Tap a bead first."))
		return
	if level["tied"].has(cell):
		_say(I18n.t("This bead has silver ends. It is right and stays."))
		return
	var knots: Array = state["knots"].duplicate()
	knots[cell] = 1 - int(knots[cell])
	change(state["entries"], knots, int(state["moves"]))
	board.selected = -1
	_refresh()


## One change that can be undone.
func change(entries: Array, knots: Array, moves: int) -> void:
	if entries == state["entries"] and knots == state["knots"]:
		return
	var moved: bool = entries != state["entries"]
	var was_solved := is_solved()
	_forget_hint()
	_remember()
	state = Progress.with_board(state, entries, knots, moves)
	var solved := is_solved()
	if solved and not was_solved:
		_record_solve()
	_save()
	board.solved = solved
	var fresh := board.show_entries(entries, knots)
	_refresh()
	if solved and not was_solved:
		motion.celebrate(self, board.get_global_rect().get_center(), [P.GOLD, P.AMBER, P.RING, P.CLOUDY])
		next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
		get_tree().create_timer(REST_S).timeout.connect(_at_rest)
	elif fresh > 0:
		Feedback.play("chime", self)
	else:
		Feedback.play("place" if moved else "tap", self)


func _remember() -> void:
	history.append([state["entries"], state["knots"], board.selected, HintLog.used(_level_key()), state["moves"]])
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


## Today's board counts for its day, a board of the books for the badges.
func _record_solve() -> void:
	if not _counted:  # taking back the last number and setting it again is no second round
		_review.record_completion(_review.completions() + 1)
	_counted = true
	if in_daily():
		Daily.record_solve(daily_date)
		return
	state = Progress.with_done(state, int(state["level"]))
	var note := Milestones.record(str(int(state["level"])), Boards.COUNT)
	if note != "":
		_notes_said[_level_key()] = note
	_solve_note = str(_notes_said.get(_level_key(), ""))


## The badges count the boards that the save calls done; the badge file of 1.0 counted other boards.
func _count_badges() -> void:
	Milestones.solved_count()  # reads the file on first use
	if Milestones._solved != state["done"]:
		if not Progress.save(state):  # first the save, which now knows the boards of 1.0
			return
		Milestones._solved = state["done"].duplicate()
		Milestones._save()


## Asks only while a finished, saved board is on the page and nothing else is open.
func _at_rest() -> void:
	_review.maybe_request_review(RELEASE, is_solved() and not sheets.is_open())


func _undo() -> void:
	if history.is_empty():
		return
	var step: Array = history.pop_back()
	if not can_restart():
		_set_hints(step[3])  # back in the round before "Start again"
	_replace(step[0], step[1], step[2], step[4])


## Starting again can itself be undone.
func _restart() -> void:
	if not can_restart():
		return
	_remember()
	_counted = false
	_set_hints(0)
	var knots: Array = state["knots"].map(func(_k: int) -> int: return 0)
	_replace(Rules.blank(level), knots, -1, 0)


func _replace(entries: Array, knots: Array, chosen: int, moves: int) -> void:
	_forget_hint()
	state = Progress.with_board(state, entries, knots, moves)
	_save()
	board.solved = is_solved()
	board.selected = chosen
	board.show_entries(entries, knots)
	Feedback.play("tap", self)
	_refresh()


## "Solved with 2 hints" counts this round only.
func _set_hints(number: int) -> void:
	if HintLog.used(_level_key()) != number:
		HintLog._counts[_level_key()] = number
		HintLog._save()


# ── hint ────────────────────────────────────────────────────────────────────
## Each press shows the next thought; the press after the last one puts the bead in place and ties it.
func _hint() -> void:
	if is_solved():
		return
	if _thought < 0:
		_thoughts = Hints.thoughts(level, state["entries"], state["knots"], solution)
		_why = PackedStringArray()
		if _thoughts.is_empty():
			return
	elif _thought == _thoughts.size() - 1:
		_follow(_thoughts[-1])
		return
	_thought += 1
	var thought: Dictionary = _thoughts[_thought]
	_why.append(thought["text"])
	board.selected = -1
	board.hint_cells = thought["cells"]
	board.hint_area = thought["area"]
	Feedback.play("tap", self)
	_refresh()


func _follow(thought: Dictionary) -> void:
	var why := _why
	var cell: int = thought["cell"]
	var value: int = thought["value"]
	var knots: Array = state["knots"].duplicate()
	knots[cell] = 1 if value > 0 else 0
	if value > 0:
		HintLog.add(_level_key())
	if value > 0 and int(state["entries"][cell]) != value:
		var n: int = level["size"]
		var row := cell - cell % n
		change(_swapped(row + state["entries"].slice(row, row + n).find(value), cell), knots, int(state["moves"]) + 1)
	else:
		change(state["entries"], knots, int(state["moves"]))
	_why = why


func _forget_hint() -> void:
	_thoughts = []
	_thought = -1
	_why = PackedStringArray()
	board.hint_cells = []
	board.hint_area = []


## The thoughts of the last hint, for the "?" sheet; "" when there was none.
func why_text() -> String:
	return "\n".join(_why)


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


## Opens any board of the books; an unfinished one keeps its numbers and notes.
func open_board(index: int) -> void:
	if in_daily():
		close_daily()
	if index < 0 or index >= Boards.COUNT or index == int(state["level"]):
		return  # the board one is on keeps its numbers and its history
	if is_solved():
		_histories.erase(_level_key())  # opened again it is a new round, without the steps of the last one
	var way := 1 if index >= int(state["level"]) else -1
	state = Progress.with_level(state, index)
	_save()
	_load_board()
	board.places[0].grab_focus(true)  # for the keyboard: the Next key is gone
	motion.slide_swap(board, way)


func in_daily() -> bool:
	return not journey_state.is_empty()


func open_daily() -> void:
	if in_daily():
		return
	journey_state = state
	daily_date = Daily.today()
	var index := Boards.day_index(daily_date)
	state = Progress.open_at(index)
	var saved: Dictionary = DailyBoard.state_for(daily_date)
	if saved.get("level") is float and int(saved["level"]) == index:
		var old := Progress.validated(saved, Boards.COUNT + Boards.DAY_COUNT - 1)
		state = Progress.with_board(state, old["entries"], old["knots"], old["moves"])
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
	trail.show_marks([] if in_daily() else _ten_marks(index), _first_of_ten(index), I18n.t("Books"))
	trail.disabled = in_daily()
	trail.focus_mode = Control.FOCUS_NONE if in_daily() else Control.FOCUS_ALL
	if solved:
		board.selected = -1
	board.queue_redraw()
	_say(_status_line(solved))
	undo_button.disabled = history.is_empty()
	hint_button.disabled = solved
	var knotted: bool = board.selected >= 0 and int(state["knots"][board.selected]) > 0
	if knot_button.on != knotted:
		Keys.switch(knot_button, knotted)
	knot_button.accessibility_name = I18n.t("Untie") if knotted else I18n.t("Tie")
	for key in [knot_button, hint_button]:
		key.visible = not solved
	next_button.visible = solved
	next_button.disabled = not solved
	next_button.text = _next_text()
	next_button.accessibility_name = next_button.text
	for key in [undo_button, knot_button, hint_button]:
		key.queue_redraw()
	Says.name_places(self)


func _say(text: String) -> void:
	_line = text
	_fit_line()


## Never more than two rows, so the board never moves. What is too long first loses the extra size
## of Larger text, then everything after its first sentence, last the count of a hint: the board
## shows the rest with rings, and the "?" sheet has it all. A screen reader always gets the whole line.
func _fit_line() -> void:
	status_label.accessibility_name = _line
	var whole := _line
	var first := Says.first_sentence(whole)
	for words in [whole, first, first.trim_prefix("%d/%d · " % [_thought + 1, _thoughts.size()])]:
		status_label.text = words
		for px in range(roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0)), LINE_PX - 1, -1):
			if status_label.get_theme_font_size("font_size") != px:
				status_label.add_theme_font_size_override("font_size", px)
			if status_label.size.x < 60.0 or status_label.get_line_count() <= 2:
				return


## "Medium" to "Expert": how hard the board of a date is.
func day_kind(date_key: String) -> String:
	return Boards.book_name(Boards.DAY_BOOKS[Boards.weekday(date_key)])


func _status_line(solved: bool) -> String:
	if solved:
		return _solved_line()
	if _thought >= 0:
		var text: String = _thoughts[_thought]["text"]
		return text if _thoughts.size() == 1 else "%d/%d · %s" % [_thought + 1, _thoughts.size(), text]
	var coach := _coach_line()
	return coach if coach != "" else Says.fault(self, board.selected)


## Swaps are told, never judged: the shortest way is a fact to come back for.
func _solved_line() -> String:
	var first := Daily.status_text(daily_date) if in_daily() else (_solve_note if _solve_note != "" else I18n.t("Every bead is clear."))
	var swaps := I18n.t("Swaps: %d. Shortest way: %d.") % [int(state["moves"]), Rules.fewest(level, level["start"], solution)]
	var hints := HintLog.solved_note(_level_key())
	return "%s\n%s" % [first, swaps] if hints == "" else " ".join(PackedStringArray([first, swaps, hints]))


## On board 1 the page teaches while the hands play: each swap brings the next sentence.
func _coach_line() -> String:
	if in_daily() or int(state["level"]) != 0 or Progress.is_done(state, 0):
		return ""
	if board.selected >= 0 and not board.is_tied(board.selected) and int(state["moves"]) < 2:
		return I18n.t("Now tap another bead of the same row. The two swap.")
	match int(state["moves"]):
		0:
			return I18n.t("Tap a bead.")
		1:
			return I18n.t("A white pearl joins numbers one apart. A black pearl joins a number and its double.")
		2:
			return I18n.t("No pearl: neither. And no number is twice in a column.")
		3:
			return I18n.t("A bead turns clear when everything around it is right.")
	return ""


func _next_text() -> String:
	if in_daily():
		return I18n.t("Back to the boards")
	return I18n.t("Next") if Progress.next_open(state, int(state["level"])) >= 0 else I18n.t("Books")


## "done", "begun" or "open", with "here_" in front of the board of the books one is on.
func mark_of(index: int) -> String:
	var journey: Dictionary = journey_state if in_daily() else state
	var mark := "done" if Progress.is_done(journey, index) else ("begun" if Progress.is_begun(journey, index) else "open")
	return "here_" + mark if index == int(journey["level"]) else mark


func _first_of_ten(index: int) -> int:
	var book: int = Boards.FIRST[Boards.book_of(index)]
	return book + (index - book) / Boards.PER_PAGE * Boards.PER_PAGE


func _ten_marks(index: int) -> Array:
	return range(_first_of_ten(index), _first_of_ten(index) + Boards.PER_PAGE).map(mark_of)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if sheets.is_open():
		if event.keycode == KEY_ESCAPE:
			sheets.back()
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_K, KEY_T:
			_choose_focused()
			_tie()
		KEY_Z:
			_undo()
		KEY_H:
			_hint()
		_:
			return
	get_viewport().set_input_as_handled()


func _choose_focused() -> void:
	var cell := board.places.find(get_viewport().gui_get_focus_owner() as Button)
	if cell >= 0 and not is_solved():
		board.selected = cell


## States for store pictures and checks (tools/qa_shot.gd); never called by the game.
func qa_mode(mode: String) -> void:
	Qa.show(self, mode)
