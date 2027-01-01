extends Control
## Cage Hearth: fill the grid so that no number repeats in a row or column and every cage makes its
## clue. One screen: ten tiles for the ten boards around this one, the board, two lines of text, the
## numbers, the tools. Rules live in rules.gd and logic.gd, the boards in boards.gd, the drawing in
## kiln.gd and glaze.gd, sheets in sheets.gd.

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
const Kiln = preload("res://scripts/kiln.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Cage Hearth"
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
var history: Array = []  # steps back: [numbers, notes, chosen square]
var kiln: Kiln
var page_scroll: ScrollContainer
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var show_sets := true
var noting := false
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var title_label: Label
var round_label: Label
var trail: Trail
var status_label: Label
var undo_button: Keys.IconKey
var notes_button: Keys.IconKey
var erase_button: Keys.IconKey
var hint_button: Keys.IconKey
var help_button: Button
var menu_button: Keys.IconKey
var next_button: Button
var number_row: HBoxContainer
var number_keys: Array[Button] = []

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
## user://settings.json {"reduced_motion", "show_sets": bool, "lang": String}, apart from the progress.
func _read_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return
	var data: Dictionary = json.data
	motion.reduced_motion = typeof(data.get("reduced_motion")) == TYPE_BOOL and data["reduced_motion"]
	show_sets = data["show_sets"] if typeof(data.get("show_sets")) == TYPE_BOOL else true
	lang = I18n.saved(data.get("lang", ""))


func _write_settings() -> void:
	if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"reduced_motion": motion.reduced_motion,
			"show_sets": show_sets, "lang": lang})):
		push_warning(TITLE + ": settings could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	kiln.still = value
	_write_settings()


func set_show_sets(value: bool) -> void:
	show_sets = value
	_refresh()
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
	_build_keys(column)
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
	if not is_instance_valid(kiln) or kiln.level.is_empty() or not kiln.is_inside_tree():
		return
	_fit_line()
	var px := roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0))
	# Two lines of text always have their place, so a message never moves the board.
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	# In a tall script on a small phone the row of ten gives its place to the board and the keys.
	trail.visible = true
	if _margin.get_combined_minimum_size().y - kiln.custom_minimum_size.y + LEAST_SQUARE * float(level["size"]) + 8.0 > page_scroll.size.y:
		trail.visible = false
	var others := _margin.get_combined_minimum_size().y - kiln.custom_minimum_size.y
	var width := minf(page_scroll.size.x - 20.0, MAX_WIDTH)
	var least := LEAST_SQUARE * float(level["size"]) + 8.0
	kiln.custom_minimum_size.y = maxf(minf(least, width), floorf(minf(width, page_scroll.size.y - others)))


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	title_label = Keys.label(header, TITLE, f_display, 27, P.EMBER)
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
	kiln = Kiln.new()
	kiln.name = "Kiln"
	kiln.size_flags_vertical = Control.SIZE_EXPAND_FILL
	kiln.layout_direction = Control.LAYOUT_DIRECTION_LTR
	kiln.font = Look.figures()
	kiln.still = motion.reduced_motion
	kiln.chosen.connect(_choose)
	column.add_child(kiln)
	status_label = Keys.label(column, "", f_ui, LINE_PX, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.name = "Status"
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE  # hints and warnings are read aloud


func _build_keys(column: VBoxContainer) -> void:
	number_row = HBoxContainer.new()
	number_row.name = "NumberRow"
	number_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	number_row.add_theme_constant_override("separation", 6)
	column.add_child(number_row)
	number_keys = []
	for d in range(1, Rules.LARGEST + 1):
		var key := Keys.wide(str(d), enter.bind(d), "plain", false, 26)
		key.name = "Number%d" % d
		key.autowrap_mode = TextServer.AUTOWRAP_OFF
		key.custom_minimum_size = Vector2(44, 56)
		key.add_theme_font_override("font", Look.ui(700))
		for item in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var box: StyleBoxFlat = key.get_theme_stylebox(item).duplicate()
			box.content_margin_left = 2.0
			box.content_margin_right = 2.0
			if item != "disabled":
				box.border_width_bottom = 4
			key.add_theme_stylebox_override(item, box)
		number_row.add_child(key)
		number_keys.append(key)
	var row := HBoxContainer.new()
	row.name = "ToolRow"
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	undo_button = Keys.icon("undo", I18n.t("Undo"), _undo)
	notes_button = Keys.icon("notes", I18n.t("Notes"), _toggle_notes)
	erase_button = Keys.icon("erase", I18n.t("Erase"), func() -> void: enter(0))
	hint_button = Keys.icon("hint", I18n.t("Hint"), _hint)
	hint_button.accessibility_description = I18n.t("Shows where to look and why. Press again for the next thought; the last one fills in the number.")
	next_button = Keys.wide("", _next, "primary", false, 22)
	next_button.custom_minimum_size.y = 56
	next_button.size_flags_stretch_ratio = 3.0
	for key in [undo_button, notes_button, erase_button, hint_button, next_button]:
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
	kiln.solved = is_solved()
	kiln.open(level, state["entries"], state["notes"])
	_refresh()
	fit_board.call_deferred()


func is_solved() -> bool:
	return Rules.complete(level, state["entries"])


func can_restart() -> bool:
	var blank := Rules.blank(level)
	return state["entries"] != blank or state["notes"] != blank


func _choose(cell: int) -> void:
	if is_solved():
		return
	kiln.selected = cell
	var why := _why
	_forget_hint()
	_why = why  # the "?" sheet keeps it until the board changes
	Feedback.play("tap", self)
	_refresh()


## A number key: the number goes into the chosen square, a second press takes it out; with notes on
## it is pencilled in small. 0 clears the square.
func enter(value: int) -> void:
	var cell := kiln.selected
	if is_solved():
		return
	if cell < 0:
		_say(I18n.t("Tap a square first."))
		return
	var entries: Array = state["entries"].duplicate()
	var notes: Array = state["notes"].duplicate()
	if value == 0:
		entries[cell] = 0
		notes[cell] = 0
	elif noting:
		if int(entries[cell]) > 0:
			return
		notes[cell] = int(notes[cell]) ^ (1 << (value - 1))
	else:
		entries[cell] = 0 if int(entries[cell]) == value else value
		if entries[cell]:
			notes = _tidy(notes, cell, value)
	change(entries, notes)


## The notes after a number went down: none left in its square, the number gone from its lines.
func _tidy(notes: Array, cell: int, value: int) -> Array:
	var n: int = level["size"]
	var out := notes.duplicate()
	out[cell] = 0
	for other in out.size():
		if Rules.same_line(other, cell, n):
			out[other] = int(out[other]) & ~(1 << (value - 1))
	return out


## One change that can be undone.
func change(entries: Array, notes: Array) -> void:
	if entries == state["entries"] and notes == state["notes"]:
		return
	var before: Array = state["entries"]
	var was_solved := is_solved()
	_forget_hint()
	_remember()
	state = Progress.with_board(state, entries, notes)
	var solved := is_solved()
	if solved and not was_solved:
		_record_solve()
	_save()
	kiln.solved = solved
	var had_faults := kiln.has_faults()
	var fired := kiln.show_entries(entries, notes)
	_refresh()
	if solved and not was_solved:
		motion.celebrate(self, kiln.get_global_rect().get_center(), P.GLAZES)
		next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
		get_tree().create_timer(REST_S).timeout.connect(_at_rest)
	elif kiln.has_faults() and not had_faults:
		Feedback.play("error", self)
	elif fired > 0:
		Feedback.play("chime", self)
	else:
		Feedback.play("tap" if entries == before else "place", self)


func _remember() -> void:
	history.append([state["entries"], state["notes"], kiln.selected, HintLog.used(_level_key())])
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
	var note := Milestones.record(str(int(state["level"])), Boards.COUNT)
	if note != "":
		_notes_said[_level_key()] = note
	_solve_note = str(_notes_said.get(_level_key(), ""))


## Asks only while a finished, saved board is on the page and nothing else is open.
func _at_rest() -> void:
	_review.maybe_request_review(RELEASE, is_solved() and not sheets.is_open())


func _undo() -> void:
	if history.is_empty():
		return
	var step: Array = history.pop_back()
	if not can_restart():
		_set_hints(step[3])  # back in the round before "Start again"
	_replace(step[0], step[1], step[2])


## Starting again can itself be undone.
func _restart() -> void:
	if not can_restart():
		return
	_remember()
	_counted = false
	_set_hints(0)
	_replace(Rules.blank(level), Rules.blank(level), -1)


func _replace(entries: Array, notes: Array, chosen: int) -> void:
	_forget_hint()
	state = Progress.with_board(state, entries, notes)
	_save()
	kiln.solved = is_solved()
	kiln.selected = chosen
	kiln.show_entries(entries, notes)
	Feedback.play("tap", self)
	_refresh()


## "Solved with 2 hints" counts this round only.
func _set_hints(number: int) -> void:
	if HintLog.used(_level_key()) != number:
		HintLog._counts[_level_key()] = number
		HintLog._save()


func _toggle_notes() -> void:
	noting = not noting
	_refresh()


# ── hint ────────────────────────────────────────────────────────────────────
## Each press shows the next thought; the press after the last one fills in the number.
func _hint() -> void:
	if is_solved():
		return
	if _thought < 0:
		_thoughts = Hints.thoughts(level, state["entries"], solution)
		_why = PackedStringArray()
		if _thoughts.is_empty():
			return
	elif _thought == _thoughts.size() - 1:
		_fill_in(_thoughts[-1])
		return
	_thought += 1
	var thought: Dictionary = _thoughts[_thought]
	_why.append(thought["text"])
	kiln.selected = -1
	kiln.hint_cells = thought["cells"]
	kiln.hint_area = thought["area"]
	Feedback.play("tap", self)
	_refresh()


func _fill_in(thought: Dictionary) -> void:
	var why := _why
	var cell: int = thought["cell"]
	var value: int = thought["value"]
	var entries: Array = state["entries"].duplicate()
	entries[cell] = value
	if value > 0:
		HintLog.add(_level_key())
	change(entries, _tidy(state["notes"], cell, value) if value > 0 else state["notes"])
	if not is_solved():
		kiln.selected = cell
		_refresh()
	_why = why


func _forget_hint() -> void:
	_thoughts = []
	_thought = -1
	_why = PackedStringArray()
	kiln.hint_cells = []
	kiln.hint_area = []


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
	kiln.squares[0].grab_focus(true)  # for the keyboard: the Next key is gone
	motion.slide_swap(kiln, way)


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
	if int(saved.get("level", -1)) == index:
		var old := Progress.validated(saved, Boards.COUNT + Boards.DAY_COUNT - 1)
		state = Progress.with_board(state, old["entries"], old["notes"])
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
		kiln.selected = -1
	kiln.queue_redraw()
	_say(_status_line(solved))
	undo_button.disabled = history.is_empty()
	hint_button.disabled = solved
	erase_button.disabled = kiln.selected < 0 or int(state["entries"][kiln.selected]) + int(state["notes"][kiln.selected]) == 0
	if notes_button.on != noting:
		Keys.switch(notes_button, noting)
	notes_button.accessibility_name = "%s: %s" % [I18n.t("Notes"), I18n.t("on") if noting else I18n.t("off")]
	for key in [notes_button, erase_button, hint_button]:
		key.visible = not solved
	next_button.visible = solved
	next_button.disabled = not solved
	next_button.text = _next_text()
	next_button.accessibility_name = next_button.text
	for d in number_keys.size():
		number_keys[d].visible = d < int(level["size"])
		number_keys[d].disabled = solved
	for key in [undo_button, notes_button, erase_button, hint_button]:
		key.queue_redraw()
	Says.name_squares(self)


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
	var faults := Rules.problems(level, state["entries"])
	if not faults.is_empty():
		match faults[0]["kind"]:
			"row":
				return I18n.t("The number %d is twice in one row.") % faults[0]["digit"]
			"column":
				return I18n.t("The number %d is twice in one column.") % faults[0]["digit"]
		return I18n.t("These numbers do not make %s.") % I18n.clue(faults[0]["label"])
	var coach := _coach_line()
	return coach if coach != "" else Says.sets(self)


func _solved_line() -> String:
	var hints := HintLog.solved_note(_level_key())
	var first := Daily.status_text(daily_date) if in_daily() else (_solve_note if _solve_note != "" else I18n.t("Every cage is glazed."))
	return " ".join(PackedStringArray([first, hints])).strip_edges()


## On board 1 the page teaches while the hands play: each number brings the next sentence.
func _coach_line() -> String:
	if in_daily() or int(state["level"]) != 0 or Progress.is_done(state, 0):
		return ""
	match state["entries"].filter(func(v: int) -> bool: return v > 0).size():
		0:
			if kiln.selected < 0:
				return I18n.t("Tap a square.")
			return I18n.t("The clue %s: the numbers in this cage add up to %d.") % [I18n.clue(Rules.label(_chosen_cage())), int(_chosen_cage()["target"])]
		1, 2, 3:
			return I18n.t("No number may repeat in a row or a column.")
		4, 5, 6:
			return I18n.t("A cage that makes its clue is fired and shines.")
	return ""


func _chosen_cage() -> Dictionary:
	return level["cages"][kiln.cage_at(kiln.selected)]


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
	var digit: int = event.keycode - KEY_0 if event.keycode >= KEY_1 and event.keycode <= KEY_7 else event.keycode - KEY_KP_0
	if digit >= 1 and digit <= int(level["size"]):
		_choose_focused()
		enter(digit)
	else:
		match event.keycode:
			KEY_BACKSPACE, KEY_DELETE:
				_choose_focused()
				enter(0)
			KEY_Z:
				_undo()
			KEY_N:
				_toggle_notes()
			KEY_H:
				_hint()
			_:
				return
	get_viewport().set_input_as_handled()


func _choose_focused() -> void:
	var cell := kiln.squares.find(get_viewport().gui_get_focus_owner() as Button)
	if cell >= 0 and not is_solved():
		kiln.selected = cell


## States for store pictures and checks (tools/qa_shot.gd); never called by the game.
func qa_mode(mode: String) -> void:
	Qa.show(self, mode)
