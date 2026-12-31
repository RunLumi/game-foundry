extends Control
## Akari Evening: put lamps in a lane at night until every square is lit. One screen: street, board,
## one line of text, one row of keys. Rules live in rules.gd and logic.gd, sheets in sheets.gd.

const SafeArea = preload("res://scripts/safe_area.gd")
const SafeFile = preload("res://scripts/safe_file.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Chapters = preload("res://scripts/chapters.gd")
const I18n = preload("res://scripts/i18n.gd")
const Keys = preload("res://scripts/keys.gd")
const Street = preload("res://scripts/street.gd")
const Lane = preload("res://scripts/lane.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Akari Evening"
const SETTINGS_PATH := "user://settings.json"
const MAX_WIDTH := 620.0
const HISTORY_LIMIT := 300
const RELEASE := 10  # the build number in export_presets.cfg
const REST_S := 2.0  # quiet seconds after a finished board before a review may be asked for

## The board on the screen: the journey, or today's board in a state of its own.
var state: Dictionary = {}
## The journey while today's board is open, otherwise empty. Today's board never changes it.
var journey_state: Dictionary = {}
## The day of the open daily board; it stays that day when midnight passes.
var daily_date := ""
var level: Dictionary = {}
var solution: Array = []
var history: Array = []
var cells: Array:
	get:
		return lane.cells if lane != null else []
var lane: Lane
var page_scroll: ScrollContainer
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var title_label: Label
var round_label: Label
var street: Street
var progress_label: Label
var status_label: Label
var undo_button: Keys.IconKey
var restart_button: Keys.IconKey
var hint_button: Keys.IconKey
var help_button: Button
var menu_button: Keys.IconKey
var next_button: Button
var hint_text := ""

var _page: ColorRect
var _margin: MarginContainer
var _why := ""
var _solve_note := ""
var _notes: Dictionary = {}  # badge and chapter lines of this session, by board
var _mistake_shown := ""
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
	lane.still = value
	lane.show_entries(state["entries"])
	_write_settings()


func set_language(code: String) -> void:
	lang = code
	I18n.apply(lang)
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


## What stays for the life of the scene: the page colour, the scrolling frame and the sheet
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
	var side := int(maxf(14.0, (page_scroll.size.x - MAX_WIDTH) * 0.5))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	fit_lane.call_deferred()


## The board takes the height it can use before the sky above the street gets any.
func fit_lane() -> void:
	if not is_instance_valid(lane) or lane.level.is_empty() or not lane.is_inside_tree():
		return
	# Two lines of text always have their place, so a message never moves the board.
	var px := status_label.get_theme_font_size("font_size")
	# Tall scripts get what is left on a small phone; there a long hint may scroll the page.
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	var n := int(level["size"])
	var least := Lane.MIN_SIDE * n
	var others := _margin.get_combined_minimum_size().y - lane.custom_minimum_size.y
	var width := minf(page_scroll.size.x - 28.0, MAX_WIDTH)
	var best := minf(minf(width, Lane.MAX_SIDE * n), page_scroll.size.y - others)
	lane.custom_minimum_size.y = maxf(least, floorf(best))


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
	street = Street.new()
	street.name = "Street"
	street.custom_minimum_size = Vector2(0, 46)
	street.size_flags_vertical = Control.SIZE_EXPAND_FILL
	street.size_flags_stretch_ratio = 0.45
	street.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for item in ["normal", "hover", "pressed", "disabled"]:
		street.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	street.add_theme_stylebox_override("focus", Keys.box(P.CLEAR, P.CREAM, 3))
	street.pressed.connect(func() -> void: sheets.open_map(street))
	column.add_child(street)


func _build_board(column: VBoxContainer) -> void:
	lane = Lane.new()
	lane.name = "Lane"
	lane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lane.still = motion.reduced_motion
	lane.font = Look.ui(800)
	lane.tapped.connect(_tap)
	column.add_child(lane)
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
	level = Factory.make(int(state["level"]))
	solution = Rules.lamps(Factory.reference_solution(int(state["level"])))
	history = []
	_solve_note = str(_notes.get(_level_key(), ""))
	HintLog.reset_pending()
	_clear_hint()
	var hour := P.hour_of(Chapters.index_of(int(state["level"]) + 1))
	_page.color = hour["page"]
	lane.dark = hour["square"]
	lane.solved = is_solved()
	lane.open(level, state["entries"])
	_refresh()
	fit_lane.call_deferred()


func is_solved() -> bool:
	return Rules.complete(level, state["entries"])


## A tap goes round: lamp, cross, empty.
func _tap(index: int) -> void:
	if Rules.wall_map(level).has(index):
		return
	_set_entry(index, (int(state["entries"][index]) + 1) % 3)


## One change that can be undone, from a tap or a hint.
func _set_entry(index: int, value: int) -> void:
	var before: Array = state["entries"].duplicate()
	var was_solved := is_solved()
	var met := _met_houses()
	if not Progress.update(state, index, value):
		return
	_clear_hint()
	HintLog.reset_pending()
	_remember(before)
	if in_daily():
		state["unlocked"] = Factory.COUNT
	var solved := is_solved()
	if solved and not was_solved:
		_record_solve()
	_save()
	lane.solved = solved
	lane.show_entries(state["entries"], index if value == 1 else -1)
	_refresh()
	if solved and not was_solved:
		motion.celebrate(self, lane.middle(), [P.LAMP, P.LIT_NEAR, P.CREAM])
		next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
		get_tree().create_timer(REST_S).timeout.connect(_at_rest)
	else:
		Feedback.play(_sound_of(value, met), self)


func _sound_of(value: int, met_before: int) -> String:
	if value == 1 and Rules.problem(level, state["entries"])["kind"] != "":
		return "error"
	if _met_houses() > met_before:
		return "chime"
	return "place" if value == 1 else "tap"


func _met_houses() -> int:
	var walls := Rules.wall_map(level)
	return walls.keys().filter(func(w: int) -> bool: return Rules.wall_state(level, state["entries"], w) == "met").size()


func _remember(before: Array) -> void:
	history.append(before)
	if history.size() > HISTORY_LIMIT:
		history.pop_front()


## Today's board counts for its day, a board of the journey for the badges.
func _record_solve() -> void:
	_review.record_completion(_review.completions() + 1)
	if in_daily():
		Daily.record_solve(daily_date)
		return
	var number := int(state["level"]) + 1
	var note := Milestones.record(str(number - 1), Factory.COUNT)
	if Chapters.is_last_in_chapter(number, Factory.COUNT):
		note = (I18n.t("Chapter complete: %s.") % Chapters.name_of(number) + " " + note).strip_edges()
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
	_replace_entries(blank)


func _replace_entries(entries: Array) -> void:
	HintLog.reset_pending()
	_clear_hint()
	state["entries"] = entries
	_save()
	lane.solved = is_solved()
	lane.show_entries(entries)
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
		_set_entry(cell, int(hint["value"]))
		if not is_solved():
			_why = reason
			_ring(hint)
			_say(str(hint["reveal_text"]))
			lane.cells[cell].grab_focus(true)
		return
	_why = reason
	hint_text = reason
	_ring(hint)
	Feedback.play("tap", self)
	_refresh()
	if lane.hint_cell >= 0:
		lane.cells[lane.hint_cell].grab_focus(true)


func _ring(hint: Dictionary) -> void:
	lane.hint_cell = int(hint["cells"][0]) if not hint["cells"].is_empty() else -1
	lane.hint_area = hint["area"]
	lane.queue_redraw()


func _clear_hint() -> void:
	_mistake_shown = ""
	hint_text = ""
	_why = ""
	lane.hint_cell = -1
	lane.hint_area = []


## Why the last hint said what it said, for the "?" sheet; "" when there was none.
func why_text() -> String:
	return _why


## Key for the hint count: the journey board, or today's date.
func _level_key() -> String:
	return Daily.level_key(daily_date) if in_daily() else str(int(state["level"]))


# ── moving between boards ───────────────────────────────────────────────────
func _next() -> void:
	if in_daily():
		close_daily()
	elif Progress.can_advance(state):
		open_board(int(state["level"]) + 1)
	else:
		sheets.open_map(next_button)


## Opens a board of the journey; closed boards stay closed, an unfinished one keeps its lamps.
func open_board(index: int) -> void:
	if in_daily():
		close_daily()
	if index < 0 or index >= int(state["unlocked"]) or index == int(state["level"]):
		return  # the board one is on keeps its lamps and its history
	var way := 1 if index >= int(state["level"]) else -1
	Progress.set_level(state, index)
	_save()
	_load_board()
	motion.slide_swap(lane, way)


func in_daily() -> bool:
	return not journey_state.is_empty()


func open_daily() -> void:
	if in_daily():
		return
	journey_state = state
	daily_date = Daily.today()
	var saved: Dictionary = DailyBoard.state_for(daily_date)
	# A board begun today stays today's board, also when an update brought more boards.
	var index := int(saved.get("level", -1))
	if index < 0 or index >= Factory.COUNT:
		index = Daily.index_for(daily_date, Factory.COUNT)
	state = Progress.daily_state(index)
	if int(saved.get("level", -1)) == int(state["level"]):
		var checked: Dictionary = Progress.validated(saved.merged({"unlocked": Factory.COUNT}, true))
		if int(checked["level"]) == int(state["level"]):
			state["entries"] = checked["entries"]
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
	var number := int(state["level"]) + 1
	var solved := is_solved()
	round_label.text = I18n.t("Today's board") if in_daily() \
		else "%s · %s" % [I18n.t("Board %d") % number, Chapters.name_of(number)]
	street.hour = float(number - 1) / Factory.COUNT
	street.show_marks([] if in_daily() else street_marks(Chapters.index_of(number)), "%s. %s" % [I18n.t("Map of the boards"),
		I18n.t("Boards done: %d of %d") % [Progress.done_count(state), Factory.COUNT]])
	var count := Rules.lit_count(level, state["entries"])
	progress_label.text = I18n.t("Every square is lit") if solved else I18n.t("Dark squares: %d") % (count[1] - count[0])
	_say(_status_line(solved))
	lane.set_coach(_coach_cell())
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
	status_label.text = text


func _status_line(solved: bool) -> String:
	if solved:
		return _solved_line()
	if hint_text != "":
		return hint_text
	match Rules.problem(level, state["entries"])["kind"]:
		"clash":
			return I18n.t("Two lamps shine on each other.")
		"house":
			return I18n.t("Too many lamps beside a house.")
	return _coach_line()


func _solved_line() -> String:
	var hints := HintLog.solved_note(_level_key())
	if in_daily():
		return " ".join(PackedStringArray([Daily.status_text(daily_date), hints])).strip_edges()
	var open := I18n.t("Board %d is open.") % (int(state["level"]) + 2)
	if int(state["level"]) == Factory.COUNT - 1:
		open = I18n.t("That was the last board.")
	return " ".join(PackedStringArray([_solve_note if _solve_note != "" else open, hints])).strip_edges()


## On board 1 the page teaches while the hands play: each lamp brings the next sentence.
func _coach_line() -> String:
	if in_daily() or int(state["level"]) != 0:
		return ""
	match Rules.lamps(state["entries"]).size():
		0:
			return I18n.t("Tap a dark square to hang a lamp.")
		1:
			return I18n.t("Its light runs until a house stops it.")
		2:
			return I18n.t("A house with a 1 wants one lamp beside it.")
	return I18n.t("Light every square. Lamps must not shine on each other.")


## The square the pointer rests on: the first lamp of board 1, before anything is placed.
func _coach_cell() -> int:
	var fresh: bool = not in_daily() and int(state["level"]) == 0 and int(state["unlocked"]) == 1 \
		and state["entries"] == Rules.blank(level) and hint_text == ""
	return int(solution[0]) if fresh else -1


func _next_text() -> String:
	if in_daily():
		return I18n.t("Back to the boards")
	return I18n.t("Next") if Progress.can_advance(state) else I18n.t("Back to the map")


## Marks of the ten boards of a chapter, for the street and the map.
func street_marks(chapter: int) -> Array:
	var journey: Dictionary = journey_state if in_daily() else state
	var out: Array = []
	for index in range(chapter * Chapters.SIZE, mini((chapter + 1) * Chapters.SIZE, Factory.COUNT)):
		var done := Progress.is_done(journey, index)
		var mark := "done" if done else ("open" if index < int(journey["unlocked"]) else "closed")
		if index == int(journey["level"]):
			mark = "here_done" if done else "here"
		out.append(mark)
	return out


## What a screen reader says for each square.
func _name_squares() -> void:
	var n := Rules.size_of(level)
	var walls := Rules.wall_map(level)
	var problem := Rules.problem(level, state["entries"])
	for i in lane.cells.size():
		var cell: Button = lane.cells[i]
		var what := ""
		if walls.has(i):
			var states := {"none": "house without a number", "short": "house %d, not enough lamps yet",
				"met": "house %d, enough lamps", "over": "house %d, too many lamps"}
			what = I18n.t(states[Rules.wall_state(level, state["entries"], i)])
			if walls[i] >= 0:
				what = what % walls[i]
		elif int(state["entries"][i]) == 1:
			what = I18n.t("lamp, shines on another lamp") if problem["kind"] == "clash" and i in problem["cells"] else I18n.t("lamp")
		else:
			var lit := Rules.illuminated(level, state["entries"], i)
			if int(state["entries"][i]) == 2:
				what = I18n.t("cross, lit") if lit else I18n.t("cross, dark")
			else:
				what = I18n.t("lit") if lit else I18n.t("dark")
		cell.disabled = walls.has(i)
		cell.set_meta("lamp", int(state["entries"][i]) == 1)
		cell.accessibility_name = I18n.t("Row %d, column %d: %s") % [i / n + 1, i % n + 1, what]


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
