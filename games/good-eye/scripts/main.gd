extends Control
## Good Eye: cut a paper shape in half by eye. One screen: page, line, keys, one big button.
## Rules live in game_state.gd and split_geometry.gd; sheets in sheets.gd.

const SafeArea = preload("res://scripts/safe_area.gd")
const SafeFile = preload("res://scripts/safe_file.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Model = preload("res://scripts/game_state.gd")
const Factory = preload("res://scripts/shape_factory.gd")
const Geometry = preload("res://scripts/split_geometry.gd")
const Save = preload("res://scripts/local_store.gd")
const ShapeBoard = preload("res://scripts/shape_board.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Chapters = preload("res://scripts/chapters.gd")
const EyeLog = preload("res://scripts/eye_log.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Keys = preload("res://scripts/keys.gd")
const Strip = preload("res://scripts/strip.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const SETTINGS_PATH := "user://settings.json"
const MOVE_STEP := 0.03
const TURN_STEP := 10.0
const MAX_WIDTH := 620.0
const UNDO_LIMIT := 200
const RELEASE := 10  # the build number in export_presets.cfg
const REST_S := 2.0  # quiet seconds after a result before a review may be asked for

var state: Dictionary = {}
var board: ShapeBoard
var page_scroll: ScrollContainer
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var title_label: Label
var round_label: Label
var strip: Strip
var result_label: Label
var status_label: Label
var undo_button: Keys.IconKey
var retry_button: Button
var hint_button: Keys.IconKey
var help_button: Button
var menu_button: Keys.IconKey
var move_buttons: Array = []
var turn_buttons: Array = []
var cut_button: Button
var next_button: Button

var _rng := RandomNumberGenerator.new()
var _undo: Array[Vector2] = []
var _margin: MarginContainer
var _hint_why := ""
var _line_touched := false  # the example stroke on board 1 has done its work
var _review := ReviewBridge.new()


func _ready() -> void:
	motion.watch_buttons(self)
	_rng.randomize()
	state = Save.read(Model.fresh(_today_utc(), _random_seed()))
	var shared_seed := _seed_from_browser_url()
	if shared_seed > 0:
		state["mode"] = "practice"
		state["practice_seed"] = shared_seed
		state["practice_percent"] = -1.0
		Save.write(state)
	else:
		state["mode"] = "levels"  # the journey is the first screen on every launch
	_read_settings()
	I18n.apply(lang)
	_review.load_state()
	_build_view()
	_load_round()
	# Today's Daily five was open when the app closed: open it again.
	if shared_seed <= 0 and DailyBoard.was_open(_today_utc()):
		_switch_mode("daily")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if sheets != null and sheets.is_open():
			sheets.back()
		elif state.get("mode", "levels") != "levels":
			_switch_mode("levels")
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
		push_warning("Good Eye settings could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	board.coach_still = value
	board.coach = board.coach
	_write_settings()


func set_language(code: String) -> void:
	lang = code
	I18n.apply(lang)
	_write_settings()


## Builds the page again in the present language; the round and the line stay as they are.
func relocalize() -> void:
	var line := Vector2(board.angle_degrees, board.offset)
	var steps := _undo.duplicate()
	sheets.close_all()
	for child in page_scroll.get_children():
		page_scroll.remove_child(child)
		child.queue_free()
	_build_view()
	_load_round()
	if not Model.revealed(state):
		board.set_line(line.x, line.y)
		_undo = steps
		_refresh_keys()


## Fonts for the present language; `with_names` adds every language's own name for the list.
func font_fallbacks(with_names: bool = false) -> void:
	I18n.attach_fallbacks([f_ui, f_ui_bold, f_display], with_names)


## The game's name stays the same in every language.
func localization_exempt() -> Array:
	return ["Good Eye"]


# ── view ────────────────────────────────────────────────────────────────────
func _build_view() -> void:
	f_display = Look.display()
	f_ui = Look.ui(500)
	f_ui_bold = Look.ui(700)
	font_fallbacks()
	theme = Theme.new()
	theme.default_font = f_ui_bold
	theme.default_font_size = 17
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
	var page := ColorRect.new()
	page.color = P.PAGE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	title_label = Keys.label(header, "Good Eye", f_display, 28)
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
	strip = Strip.new()
	strip.name = "Strip"
	strip.custom_minimum_size = Vector2(0, 44)
	strip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	for item in ["normal", "hover", "pressed", "disabled"]:
		strip.add_theme_stylebox_override(item, StyleBoxEmpty.new())
	strip.add_theme_stylebox_override("focus", Keys.box(P.CLEAR, P.INK, 3))
	strip.pressed.connect(func() -> void: sheets.open_map(strip))
	column.add_child(strip)


func _build_board(column: VBoxContainer) -> void:
	board = ShapeBoard.new()
	board.custom_minimum_size = Vector2(0, 190)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.layout_direction = Control.LAYOUT_DIRECTION_LTR
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	board.clip_contents = true
	board.number_font = f_ui_bold
	board.coach_still = motion.reduced_motion
	board.accessibility_name = I18n.t("Page with a paper shape and a line")
	board.aim_changed.connect(_update_aim_feedback)
	board.line_changed.connect(func(angle: float, offset: float) -> void:
		_remember(Vector2(angle, offset))
		motion.pop(board, 0.2)
		_save_pending_line_if_daily())
	column.add_child(board)
	result_label = Keys.label(column, "", f_ui_bold, 22, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	status_label = Keys.label(column, "", f_ui, 17, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.custom_minimum_size.y = 44
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func _build_keys(column: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.name = "KeyRow"
	row.custom_minimum_size.y = 52
	row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	row.add_theme_constant_override("separation", 6)
	column.add_child(row)
	undo_button = Keys.icon("undo", I18n.t("Undo"), _undo_line)
	retry_button = Keys.wide(I18n.t("Same shape again"), _retry_shape)
	turn_buttons = [Keys.icon("turn_left", I18n.t("Turn the line left"), _rotate.bind(-TURN_STEP)),
		Keys.icon("turn_right", I18n.t("Turn the line right"), _rotate.bind(TURN_STEP))]
	move_buttons = [Keys.icon("move", "", _move.bind(-MOVE_STEP)), Keys.icon("move", "", _move.bind(MOVE_STEP))]
	hint_button = Keys.icon("hint", I18n.t("Hint"), _hint)
	hint_button.accessibility_description = I18n.t("Points at the keys to use. Press again and it makes one step for you.")
	for key in [undo_button, retry_button] + turn_buttons + move_buttons + [hint_button]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(key)
	cut_button = Keys.wide(I18n.t("Cut"), _cut_shape, "primary", false, 22)
	next_button = Keys.wide(I18n.t("Next"), _primary_after_cut, "primary", false, 22)
	for b in [cut_button, next_button]:
		b.custom_minimum_size.y = 58
		column.add_child(b)


# ── the round ───────────────────────────────────────────────────────────────
func _load_round() -> void:
	HintLog.reset_pending()
	_hint_why = ""
	_undo.clear()
	var chapter := 0
	if Model.is_levels(state):
		board.set_round(Factory.make_level(state["level_index"]))
		chapter = Chapters.index_of(state["level_index"] + 1)
	else:
		board.set_round(Factory.make(Model.current_seed(state)))
		chapter = int(state["daily_index"]) if state["mode"] == "daily" else Model.current_seed(state)
	board.colors = P.paper_of(chapter)
	if Model.revealed(state):
		var cut: Array = Model.current_cut(state)
		board.set_line(float(cut[0]), float(cut[1]))
	elif state["mode"] == "daily":
		_restore_pending_line()
	board.revealed = Model.revealed(state)
	board.reveal_split(0.0)
	board.coach = _is_first_board() and not _line_touched
	_refresh()


## Nothing cut yet on this device: the page shows how to draw.
func _is_first_board() -> bool:
	return Model.is_levels(state) and not Model.revealed(state) and state["level_index"] == 0 \
		and Model.level_best_error(state, 0) < 0.0


func _refresh() -> void:
	round_label.text = _round_line()
	strip.visible = Model.is_levels(state)
	if strip.visible:
		_refresh_strip()
	_refresh_keys()
	if not Model.revealed(state):
		_update_aim_feedback()
		return
	board.number_px = roundi(20 * (Display.LARGE_SCALE if Display.large_text else 1.0))
	board.show_half = not Model.is_levels(state) or Model.level_passed(state, state["level_index"])
	board.queue_redraw()
	result_label.text = Words.off_half(absf(50.0 - Model.current_percent(state)))
	var note := HintLog.solved_note(_hint_key())
	status_label.text = _result_line() + ("" if note.is_empty() else " " + note)


func _round_line() -> String:
	match state["mode"]:
		"daily":
			return "%s · %d / %d" % [I18n.t("Daily five"), int(state["daily_index"]) + 1, Model.DAILY_ROUNDS]
		"practice":
			return I18n.t("Practice")
	var number: int = int(state["level_index"]) + 1
	return "%s · %s" % [I18n.t("Board %d") % number, Chapters.name_of(number)]


func _refresh_strip() -> void:
	var first := int(state["level_index"]) / Chapters.SIZE * Chapters.SIZE
	var marks: Array = Model.journey_marks(state).slice(first, first + Chapters.SIZE)
	var here: int = int(state["level_index"]) - first
	if Model.level_passed(state, state["level_index"]):
		marks[here] = "current_passed"
	strip.show_marks(marks, P.paper_of(first / Chapters.SIZE), "%s. %s" % [I18n.t("Map of the boards"),
		I18n.t("Boards done: %d of %d") % [Model.passed_count(state), Factory.COUNT]])


func _refresh_keys() -> void:
	var finished := Model.revealed(state)
	var daily: bool = state["mode"] == "daily"
	cut_button.visible = not finished
	cut_button.disabled = finished
	next_button.visible = finished
	next_button.disabled = not finished
	next_button.text = _primary_text()
	next_button.accessibility_name = next_button.text
	undo_button.visible = not finished
	undo_button.disabled = finished or _undo.is_empty()
	retry_button.disabled = not finished or daily
	# "Try again" is the big button itself after a miss.
	retry_button.visible = not retry_button.disabled and next_button.text != I18n.t("Try again")
	for key in turn_buttons + move_buttons + [hint_button]:
		key.disabled = finished
		key.visible = not finished
	_refresh_directions()
	for key in _all_keys():
		key.queue_redraw()


func _all_keys() -> Array:
	return [undo_button, hint_button] + turn_buttons + move_buttons


## The move keys show and say which way they push the line at its present angle.
func _refresh_directions() -> void:
	var sides := Geometry.side_names(board.angle_degrees)
	for i in 2:
		var side: String = sides[1 - i]  # Move + goes towards part A
		move_buttons[i].direction = ShapeBoard.DIRECTIONS[side]
		move_buttons[i].accessibility_name = Words.move(side)
		move_buttons[i].tooltip_text = move_buttons[i].accessibility_name
		move_buttons[i].queue_redraw()


func _primary_text() -> String:
	if state["mode"] == "daily":
		return I18n.t("Back to the boards") if Model.daily_complete(state) else I18n.t("Next")
	if Model.is_levels(state) and not Model.can_advance(state):
		return I18n.t("Back to the map") if Model.level_passed(state, state["level_index"]) else I18n.t("Try again")
	return I18n.t("Next")


func _primary_after_cut() -> void:
	if state["mode"] == "daily" and Model.daily_complete(state):
		_switch_mode("levels")
	elif Model.is_levels(state) and not Model.can_advance(state):
		if Model.level_passed(state, state["level_index"]):
			sheets.open_map(next_button)
		else:
			_retry_shape()
	else:
		_next_shape()


func _result_line() -> String:
	var percent_a := Model.current_percent(state)
	var sides := Geometry.side_names(board.angle_degrees)
	var larger := Words.larger(sides[0] if percent_a > 50.0 else sides[1])
	if absf(50.0 - percent_a) < 0.05:
		larger = I18n.t("Almost even.")
	board.accessibility_description = "%.1f%% / %.1f%%. %s" % [percent_a, 100.0 - percent_a, larger]
	if state["mode"] == "daily":
		if not Model.daily_complete(state):
			return larger
		var total := 0.0
		for percent in state["daily_percents"]:
			total += absf(50.0 - float(percent))
		return I18n.t("All five done: %s points off half on average.") % ("%.1f" % (total / Model.DAILY_ROUNDS))
	if not Model.is_levels(state):
		return larger
	var index: int = state["level_index"]
	var inside := absf(50.0 - percent_a) <= Model.current_target(state)
	if not inside:
		return larger
	if index == Factory.COUNT - 1:
		return I18n.t("That was the last board. All %d are open.") % Factory.COUNT
	var open := I18n.t("Board %d is open.") % (index + 2)
	if Chapters.is_last_in_chapter(index + 1, Factory.COUNT):
		return I18n.t("Chapter complete: %s.") % Chapters.name_of(index + 1) + " " + open
	return open


func _update_aim_feedback() -> void:
	if status_label == null or state.is_empty() or Model.revealed(state):
		return
	board.accessibility_description = I18n.t("Draw a line across the paper, or use the keys below. Nothing is cut until you press Cut.")
	_refresh_directions()
	for key in _all_keys():
		key.lit = false
	var cut: Dictionary = board.measure()
	var levels := Model.is_levels(state)
	result_label.text = Words.range_line(Model.current_target(state)) if levels else I18n.t("Aim for half")
	if not cut.get("valid", false):
		status_label.text = I18n.t("The line misses the paper.")
	elif _is_first_board():
		status_label.text = I18n.t("Draw a line across the paper.") if board.coach else I18n.t("Adjust the line, or press Cut.")
	elif state["mode"] == "practice":
		var percent_a: float = cut["percent_a"]
		var sides := Geometry.side_names(board.angle_degrees)
		status_label.text = I18n.t("Almost even.") if absf(50.0 - percent_a) <= 2.0 \
			else Words.larger(sides[0] if percent_a > 50.0 else sides[1])
	elif state["mode"] == "daily":
		status_label.text = I18n.t("The first cut counts.")
	else:
		status_label.text = ""


# ── cut ─────────────────────────────────────────────────────────────────────
func _cut_shape() -> void:
	if Model.revealed(state):
		return
	var cut: Dictionary = board.measure()
	if not cut.get("valid", false):
		status_label.text = I18n.t("The line misses the paper.")
		motion.shake(board)
		return
	board.coach = false
	# Judged exactly as it is shown, with one decimal: 46.0% is inside "46% to 54%".
	var percent := roundf(float(cut["percent_a"]) * 10.0) / 10.0
	var levels := Model.is_levels(state)
	var index: int = state["level_index"]
	var first_cut := not levels or Model.level_best_error(state, index) < 0.0
	var was_passed := levels and Model.level_passed(state, index)
	if not Model.record_cut(state, percent, board.angle_degrees, board.offset):
		return
	if first_cut and HintLog.used(_hint_key()) == 0 and state.get("hinted", "") != _hint_key():
		EyeLog.add(EyeLog.entry(_hint_key(), percent, board.angle_degrees))
	board.revealed = true
	board.reveal_split(0.0 if motion.reduced_motion else Motion.SWEEP_MS / 1000.0)
	_persist()
	var badge := _record_solve_rewards()
	var error := absf(50.0 - percent)
	if (levels and not was_passed and Model.level_passed(state, index)) or error <= 1.0:
		motion.celebrate(self, board.get_global_rect().get_center(),
			[board.colors["paper"], board.colors["thread"], board.colors["light"]])
	else:
		Feedback.play("place", self)
	_refresh()
	if not badge.is_empty():
		status_label.text += " " + badge
	next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
	_count_for_review()


## Every finished cut counts, whatever its result; the store decides whether it shows anything.
func _count_for_review() -> void:
	_review.record_completion(_review.completions() + 1)
	get_tree().create_timer(REST_S).timeout.connect(_at_rest)


## Asks only while a saved result is on the page and nothing else is open.
func _at_rest() -> void:
	_review.maybe_request_review(RELEASE, Model.revealed(state) and not sheets.is_open())


## A passed board counts once for the badges, a complete daily set once for its day.
func _record_solve_rewards() -> String:
	if Model.is_levels(state) and Model.level_passed(state, state["level_index"]):
		return Milestones.record(str(state["level_index"]), Factory.COUNT)
	if state["mode"] == "daily" and Model.daily_complete(state):
		Daily.record_solve(state["daily_day"])
	return ""


# ── the line ────────────────────────────────────────────────────────────────
func _move(amount: float) -> void:
	_step(func() -> void: board.move_line(amount))


func _rotate(degrees: float) -> void:
	_step(func() -> void: board.rotate_line(degrees))


func _step(change: Callable) -> void:
	var before := Vector2(board.angle_degrees, board.offset)
	board.coach = false
	change.call()
	if before == Vector2(board.angle_degrees, board.offset):
		return
	_remember(before)
	motion.pop(board, 0.2)
	_save_pending_line_if_daily()


func _remember(before: Vector2) -> void:
	_line_touched = true
	_undo.append(before)
	if _undo.size() > UNDO_LIMIT:
		_undo.pop_front()
	_refresh_keys()


func _undo_line() -> void:
	if _undo.is_empty() or Model.revealed(state):
		return
	var back: Vector2 = _undo.pop_back()
	board.set_line(back.x, back.y)
	_refresh_keys()
	_save_pending_line_if_daily()


## The line of the current daily round that is placed but not cut lives in the shared
## daily-board file, with its round and shape seed.
func _save_pending_line_if_daily() -> void:
	if state["mode"] == "daily" and not Model.revealed(state):
		_save_pending_line(true)


func _save_pending_line(open: bool) -> void:
	DailyBoard.save(state["daily_day"], open, {
		"daily_index": state["daily_index"],
		"seed": Model.current_seed(state),
		"angle": board.angle_degrees,
		"offset": board.offset,
	})


func _restore_pending_line() -> void:
	var raw: Dictionary = DailyBoard.state_for(state["daily_day"])
	var line: Array = Model.pending_line(raw, state["daily_index"], Model.current_seed(state))
	if not line.is_empty():
		board.set_line(float(line[0]), float(line[1]))


# ── moving between rounds ───────────────────────────────────────────────────
func _switch_mode(mode: String) -> void:
	if state["mode"] == "daily" and mode != "daily":
		_save_pending_line(false)
	Model.switch_mode(state, mode, _today_utc())
	_persist()
	_load_round()
	if state["mode"] == "daily":
		_save_pending_line(true)


func _next_shape() -> void:
	if Model.advance(state, _random_seed()):
		_persist()
		_load_round()
		motion.slide_swap(board, 1)


func _previous_level() -> void:
	if Model.level_previous(state):
		_persist()
		_load_round()
		motion.slide_swap(board, -1)


func _retry_shape() -> void:
	if Model.retry(state):
		_persist()
		_load_round()


## Opens a board from the map; closed boards stay closed.
func open_level(index: int) -> void:
	if state["mode"] == "daily":
		_save_pending_line(false)
	if Model.go_to_level(state, index):
		_persist()
		_load_round()


func _persist() -> void:
	if not Save.write(state):
		push_warning("Good Eye progress could not be saved. The current round stays playable.")


# ── hint ────────────────────────────────────────────────────────────────────
## One key per shape: each board, each daily round of a day, each practice seed.
func _hint_key() -> String:
	if Model.is_levels(state):
		return "level-%d" % (int(state["level_index"]) + 1)
	if state["mode"] == "daily":
		return "daily-%s-%d" % [state["daily_day"], int(state["daily_index"]) + 1]
	return "practice-%d" % Model.current_seed(state)


## The first press rings the keys to use; a second press on the same line makes one step.
func _hint() -> void:
	if board == null or Model.revealed(state):
		return
	var hint: Dictionary = Hints.next_hint(board.shape, board.angle_degrees, board.offset)
	var fingerprint := "%s|%s" % [board.angle_degrees, board.offset]
	var action := HintLog.step(_hint_key(), fingerprint, hint)
	_hint_why = str(hint.get("why", ""))
	if action == "reveal":
		var pressed := _press_step(hint["step"])
		motion.pulse(pressed, 0.08)
		status_label.text = str(hint["reveal_text"])
	else:
		if action == "nudge":
			state["hinted"] = _hint_key()  # "Your eye" leaves this shape out
			_persist()
			for key in _group_buttons(str(hint["group"])):
				key.lit = true
				motion.pulse(key, 0.08)
		status_label.text = str(hint["text"])
	Feedback.play("tap", self)


## Why the last hint said what it said, for the "?" sheet; "" when there was none.
func why_text() -> String:
	return _hint_why


func _press_step(step: Dictionary) -> Button:
	var amount := float(step["amount"])
	var index := 1 if amount > 0.0 else 0
	if step["kind"] == "turn":
		_rotate(amount)
		return turn_buttons[index]
	_move(amount)
	return move_buttons[index]


func _group_buttons(group: String) -> Array:
	return move_buttons if group == "move" else turn_buttons


# ── small things ────────────────────────────────────────────────────────────
func _today_utc() -> String:
	var date: Dictionary = Time.get_date_dict_from_system(true)
	return "%04d-%02d-%02d" % [date["year"], date["month"], date["day"]]


func _random_seed() -> int:
	return _rng.randi_range(1, Model.MAX_SEED)


func _seed_from_browser_url() -> int:
	if not OS.has_feature("web"):
		return 0
	var query: Variant = JavaScriptBridge.eval("window.location.search", true)
	if typeof(query) != TYPE_STRING:
		return 0
	for component in str(query).trim_prefix("?").split("&"):
		var parts: PackedStringArray = component.split("=")
		if parts.size() == 2 and parts[0] == "seed" and parts[1].is_valid_int():
			var candidate := int(parts[1])
			if candidate > 0 and candidate <= Model.MAX_SEED:
				return candidate
	return 0


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if sheets.is_open():
		if event.keycode == KEY_ESCAPE:
			sheets.back()
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_LEFT:
			_rotate(-TURN_STEP)
		KEY_RIGHT:
			_rotate(TURN_STEP)
		KEY_UP:
			_move(-MOVE_STEP)
		KEY_DOWN:
			_move(MOVE_STEP)
		KEY_BACKSPACE:
			_undo_line()
		KEY_ENTER, KEY_KP_ENTER:
			if Model.revealed(state):
				_primary_after_cut()
			else:
				_cut_shape()
		_:
			return
	get_viewport().set_input_as_handled()


## States for store pictures and checks (tools/qa_shot.gd); never called by the game.
func qa_mode(mode: String) -> void:
	Qa.show(self, mode)
