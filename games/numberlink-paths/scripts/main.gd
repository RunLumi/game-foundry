extends Control
## Numberlink Paths: join the numbers of a small town with tram lines until every square has a track.
## One screen: the board's name (opens the books), "?" and menu, the town, a plate for each line, one line of text,
## one row of keys. Rules live in rules.gd, reasons in hints.gd, boards in boards.gd, sheets in sheets.gd.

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
const Town = preload("res://scripts/town.gd")
const Strip = preload("res://scripts/strip.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Numberlink Paths"
const SETTINGS_PATH := "user://settings.json"
const MAX_WIDTH := 620.0
const LINE_PX := 17  # the line under the town, before Larger text
const HISTORY_LIMIT := 300
const RELEASE := 11  # the build number in export_presets.cfg
const REST_S := 4.5  # quiet seconds after a finished board before a review may be asked for

## The board on the screen: one of the books, or today's board in a state of its own.
var state: Dictionary = {}
## The books while today's board is open, otherwise empty. Today's board never changes them.
var journey_state: Dictionary = {}
var daily_date := ""  # stays the day it was opened on when midnight passes
var level: Dictionary = {}
var history: Array = []
var chosen := Vector2i(-1, 0)  # the line and arm a tap carries on with
var cells: Array:
	get:
		return town.cells if town != null else []
var town: Town
var motion := Motion.new()
var sheets: Sheets
var lang := ""
var f_display: Font
var f_ui: Font
var f_ui_bold: Font

var page_scroll: ScrollContainer
var board_button: Button
var strip: Strip
var status_label: Label
var undo_button: Keys.IconKey
var restart_button: Keys.IconKey
var hint_button: Keys.IconKey
var help_button: Button
var menu_button: Keys.IconKey
var next_button: Button

var _margin: MarginContainer
var _line := ""  # what the line under the town has to say, whole
var _hint_text := ""
var _why := ""
var _shown_mistake := ""
var _solve_note := ""
var _counted := false  # this solve of the open board was already counted
var _histories: Dictionary = {}  # steps back for every board of this session
var _stroke: Dictionary = {}  # {"lines" before it, "line", "arm", "path"} while a finger draws
var _pressed := -1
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
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_WM_GO_BACK_REQUEST] and town != null:
		end_stroke()  # a track under way is kept when the app leaves the screen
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
	motion.reduced_motion = json.data.get("reduced_motion") is bool and json.data["reduced_motion"]
	lang = I18n.saved(json.data.get("lang", ""))


func _write_settings() -> void:
	if not SafeFile.write_text(SETTINGS_PATH, JSON.stringify({"reduced_motion": motion.reduced_motion, "lang": lang})):
		push_warning(TITLE + ": settings could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	town.still = value
	_refresh()
	_write_settings()


func set_language(code: String) -> void:
	lang = code
	I18n.apply(lang)
	_solve_note = ""  # a sentence in the old language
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
	f_ui = Look.ui(450)
	f_ui_bold = Look.ui(650)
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
		_build_frame()
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_top", 6)
	_margin.add_theme_constant_override("margin_bottom", 10)
	page_scroll.add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_margin.add_child(column)
	_build_header(column)
	_build_town(column)
	_build_keys(column)
	_fit_column()
	Display.watch(self)


## What stays for the life of the scene; a change of language rebuilds only what is inside.
func _build_frame() -> void:
	var page := ColorRect.new()
	page.color = P.PAGE
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	page_scroll.resized.connect(_fit_column)
	sheets = Sheets.new(self)
	sheets.sheet_layer = Control.new()
	sheets.sheet_layer.name = "SheetLayer"
	sheets.sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer in [page, page_scroll, sheets.sheet_layer]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := page_scroll
	SafeArea.attach(scroll)
	SafeArea.attach(sheets.sheet_layer)


func _fit_column() -> void:
	if not is_instance_valid(_margin):
		return
	var side := int(maxf(8.0, (page_scroll.size.x - MAX_WIDTH) * 0.5))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	fit_town.call_deferred()


## The town takes the height that is left. Two lines of text always have their place, so a message
## never moves it.
func fit_town() -> void:
	if not is_instance_valid(town) or town.level.is_empty() or not town.is_inside_tree():
		return
	_fit_line()
	var px := roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0))
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	var others := _margin.get_combined_minimum_size().y - town.custom_minimum_size.y
	var width := minf(page_scroll.size.x - 16.0, MAX_WIDTH)
	town.custom_minimum_size.y = floorf(town.height_for(width, page_scroll.size.y - others))


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	column.add_child(header)
	board_button = Keys.wide("", func() -> void: sheets.open_books(board_button), "plain", false, 19)
	board_button.name = "BoardKey"
	board_button.custom_minimum_size.y = 48
	board_button.add_theme_font_override("font", f_display)
	header.add_child(board_button)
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


func _build_town(column: VBoxContainer) -> void:
	town = Town.new()
	town.name = "Town"
	town.size_flags_vertical = Control.SIZE_EXPAND_FILL
	town.still = motion.reduced_motion
	town.pressed_at.connect(press)
	town.moved_to.connect(drag)
	town.released.connect(lift)
	column.add_child(town)
	strip = Strip.new()
	strip.name = "Strip"
	strip.custom_minimum_size.y = 34
	strip.layout_direction = Control.LAYOUT_DIRECTION_LTR
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(strip)
	status_label = Keys.label(column, "", f_ui, LINE_PX, P.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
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
	history = _histories.get_or_add(_level_key(), [])
	_counted = is_solved()
	_solve_note = ""
	_stroke = {}
	chosen = Vector2i(-1, 0)
	HintLog.reset_pending()
	_clear_hint()
	town.solved = is_solved()
	town.open(level, state["lines"])
	_refresh()
	fit_town.call_deferred()


func is_solved() -> bool:
	return Rules.complete(level, state["lines"])


## A finger lands. What it holds is decided here; nothing changes before it moves.
func press(cell: int) -> void:
	_pressed = cell
	_stroke = {}
	if is_solved():
		return  # a finished town changes by Undo and "Start again" only
	var hold := Rules.grab(state["lines"], cell)
	if not hold.is_empty():
		_stroke = hold.merged({"lines": state["lines"], "hold": hold["path"], "moved": false})
		town.held = Vector2i(hold["line"], hold["arm"])


## The finger has come to another square. The whole stroke is laid anew over the lines as they were
## before it, so tracks that were cut come back when the finger slides back.
func drag(cell: int) -> void:
	_pressed = -1
	if _stroke.is_empty() or is_solved():
		return
	var before: Array = _stroke["lines"]
	var k: int = _stroke["line"]
	var path := Rules.extend(level, before, k, _stroke["arm"], _stroke["path"], cell)
	if path == _stroke["path"]:
		return  # the way is blocked: nothing changes
	_stroke = _stroke.merged({"path": path, "moved": true}, true)
	chosen = Vector2i(k, _stroke["arm"])
	# Back where the finger landed: all is as it was, also a line that had been joined.
	_show(before if path == _stroke["hold"] else Rules.draw(level, before, k, _stroke["arm"], path), before)


## Ends what a finger is doing without taking its resting place for a tap.
func end_stroke() -> void:
	_pressed = -1
	if not _stroke.is_empty() and not _stroke["moved"]:
		_stroke = {}
	town.let_go()
	if not _stroke.is_empty():
		lift()


## The stroke is over: one step for Undo. A finger that never moved was a tap.
func lift() -> void:
	town.held = Vector2i(-1, 0)
	var stroke := _stroke
	_stroke = {}
	if not stroke.is_empty() and stroke["moved"]:
		if state["lines"] != stroke["lines"]:
			_remember(stroke["lines"])
			_save()
	elif _pressed >= 0 and not is_solved():
		_tap(_pressed)
	_pressed = -1
	_refresh()


## Tapping instead of drawing: a stop or a track chooses its line; a square in a straight free line
## from its end carries it on, and so does its twin.
func _tap(cell: int) -> void:
	var lines: Array = state["lines"]
	var hold := Rules.grab(lines, cell)
	var path: Array = []
	if chosen.x >= 0 and not Rules.is_joined(lines[chosen.x]) and not cell in lines[chosen.x][chosen.y]:
		path = Rules.straight(level, lines, chosen.x, chosen.y, cell)
	if not path.is_empty():
		_remember(lines)
		_show(Rules.draw(level, lines, chosen.x, chosen.y, path), lines)
		_save()
	elif not hold.is_empty():
		chosen = Vector2i(hold["line"], hold["arm"])
		_clear_hint()
		HintLog.reset_pending()  # the next press shows the reason again
		Feedback.play("tap", self)


## Puts new lines on the board and tells what came of them.
func _show(lines: Array, before: Array) -> void:
	var joined := Rules.joined_count(state["lines"])
	_clear_hint()
	HintLog.reset_pending()
	state = Progress.with_lines(state, lines)
	town.solved = is_solved()
	town.show_lines(lines)
	if is_solved():
		_finish(before)
	elif Rules.joined_count(lines) > joined:
		for k in lines.size():
			if Rules.is_joined(lines[k]) and not Rules.is_joined(before[k]):
				town.send_tram(k)
		Feedback.play("chime", self)
	else:
		Feedback.play("place", self)
	_refresh()


func _finish(before: Array) -> void:
	if not _stroke.is_empty():
		_remember(before)
		_stroke = {}
	town.held = Vector2i(-1, 0)
	if not _counted:  # opening the last track and closing it again is no second round
		_review.record_completion(_review.completions() + 1)
		if in_daily():
			Daily.record_solve(daily_date)
		else:
			_solve_note = Milestones.record(str(int(state["level"])), Boards.COUNT)
	_counted = true
	_save()
	town.parade()
	Feedback.play("solve", self)
	next_button.visible = true
	next_button.disabled = false
	next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
	get_tree().create_timer(REST_S).timeout.connect(_at_rest)


## Asks only while a finished, saved board is on the page and nothing else is open.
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
	if Progress.is_empty(state):
		return
	_remember(state["lines"])
	_counted = false
	_replace(Rules.blank(level))


func _replace(lines: Array) -> void:
	HintLog.reset_pending()
	_clear_hint()
	_stroke = {}
	state = Progress.with_lines(state, lines)
	_save()
	town.solved = is_solved()
	town.show_lines(lines)
	Feedback.play("tap", self)
	_refresh()


# ── hint ────────────────────────────────────────────────────────────────────
## The first press rings a square and says why; a second press on the same board draws it.
func _hint() -> void:
	end_stroke()
	if is_solved():
		return
	var hint := Hints.next_hint(level, state["lines"])
	var action := HintLog.step(_level_key(), str(state["lines"]), hint)
	var back: bool = hint["kind"] == "mistake" and _shown_mistake == str(state["lines"])
	if action == "reveal" or back:
		var before: Array = state["lines"]
		_remember(before)
		chosen = Vector2i(hint["line"], hint["arm"])
		if back:
			_replace(Rules.draw(level, before, hint["line"], hint["arm"], hint["path"]))
			return
		_show(Rules.draw(level, before, hint["line"], hint["arm"], hint["path"]), before)
		_save()
		if not is_solved():
			_why = hint["text"]
			_say(hint["reveal_text"])
		return
	_clear_hint()
	_shown_mistake = str(state["lines"]) if hint["kind"] == "mistake" else ""
	_why = hint["text"]
	_hint_text = hint["text"]
	town.hint_cells = hint["cells"]
	town.crossed = hint["crossed"]
	Feedback.play("tap", self)
	_refresh()


func _clear_hint() -> void:
	_shown_mistake = ""
	_hint_text = ""
	_why = ""
	town.hint_cells = []
	town.crossed = []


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


## Opens any board of the books; an unfinished one keeps its tracks.
func open_board(index: int) -> void:
	if in_daily():
		close_daily()
	if index < 0 or index >= Boards.COUNT or index == int(state["level"]):
		return
	if is_solved():
		_histories.erase(_level_key())  # it opens empty next time, and so does Undo
	var way := 1 if index >= int(state["level"]) else -1
	state = Progress.with_level(state, index)
	_save()
	_load_board()
	motion.slide_swap(town, way)


func in_daily() -> bool:
	return not journey_state.is_empty()


func open_daily() -> void:
	if in_daily():
		return
	journey_state = state
	daily_date = Daily.today()
	var index := Boards.day_index(daily_date)
	state = Progress.board_state(index)
	var saved := Progress.validated(DailyBoard.state_for(daily_date), Boards.COUNT + Boards.DAY_COUNT - 1)
	if int(saved["level"]) == index:
		state = saved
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
	if not (DailyBoard.save(daily_date, true, state) if in_daily() else Progress.save(state)):
		push_warning(TITLE + ": progress could not be saved.")


# ── what the page says ──────────────────────────────────────────────────────
func _refresh() -> void:
	var index := int(state["level"])
	var lines: Array = state["lines"]
	var solved := is_solved()
	board_button.text = "%s · %s" % [I18n.t("Today's board"), day_kind(daily_date)] if in_daily() \
		else "%s · %s" % [Boards.book_name(Boards.book_of(index)), I18n.t("Board %d") % Boards.number_of(index)]
	board_button.add_theme_font_override("font", sheets.title_font(board_button.text))
	board_button.accessibility_name = "%s. %s" % [board_button.text, I18n.t("Books")]
	var all: int = int(level["w"]) * int(level["h"])
	var covered := 0
	for line in lines:
		for arm in line:
			covered += arm.size() if arm.size() > 1 else 0
	var loose := Rules.joined_count(lines) == lines.size() and not solved
	strip.show_state(lines.map(Rules.is_joined), "%d/%d" % [covered, all],
		I18n.t("Lines joined: %d of %d. Squares with a track: %d of %d.") % [Rules.joined_count(lines), lines.size(), covered, all])
	var at := Rules.owners(level, lines)
	town.bare = range(all).filter(func(c: int) -> bool: return at[c] < 0) if loose else []
	town.set_coach(_coach_way())
	_say(_status_line(solved, loose))
	undo_button.disabled = history.is_empty()
	restart_button.disabled = Progress.is_empty(state)
	hint_button.disabled = solved
	hint_button.visible = not solved
	next_button.visible = solved
	next_button.disabled = not solved
	next_button.text = _next_text()
	next_button.accessibility_name = next_button.text
	for key in [undo_button, restart_button, hint_button]:
		key.queue_redraw()
	if _stroke.is_empty():
		_name_squares(at)
	town.queue_redraw()


func _say(text: String) -> void:
	_line = text
	_fit_line()


## The line never takes more than two rows, so the town never moves. What is too long first loses
## the extra size of Larger text, then everything after its first sentence; the "?" sheet and a
## screen reader always have it all.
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
		if text[i] in "。።" or (text[i] in ".।۔။።:։" and text[i + 1] == " "):
			return text.substr(0, i + 1)
	return text


## The book the board of a date is like.
func day_kind(date_key: String) -> String:
	return Boards.book_name(Boards.DAY_BOOKS[Boards.weekday(date_key)])


func _status_line(solved: bool, loose: bool) -> String:
	if solved:
		var words := [I18n.t("Every tram runs."), Daily.status_text(daily_date) if in_daily() else _solve_note, HintLog.solved_note(_level_key())]
		return " ".join(PackedStringArray(words.filter(func(s: String) -> bool: return s != "")))
	if _hint_text != "":
		return _hint_text
	if loose:
		return I18n.t("All numbers are joined, but some squares have no track yet.")
	if in_daily() or int(state["level"]) != Boards.START or Progress.is_done(state, Boards.START):
		return ""
	match Rules.joined_count(state["lines"]):
		0:
			return I18n.t("Put your finger on a number and draw to its twin.")
		1, 2:
			return I18n.t("Now the others. Two tracks may not cross.")
	return I18n.t("Every square needs a track.")


## The squares the pointer travels on the first board, before anything is drawn.
func _coach_way() -> Array:
	if in_daily() or int(state["level"]) != Boards.START or not Progress.is_empty(state) or _hint_text != "" \
			or Progress.is_done(state, Boards.START):
		return []
	var ways: Array = level["answer"].duplicate()
	ways.sort_custom(func(a: Array, b: Array) -> bool: return a.size() < b.size())
	return ways[0]


func _next_text() -> String:
	if in_daily():
		return I18n.t("Back to the boards")
	return I18n.t("Next") if Progress.next_open(state, int(state["level"])) >= 0 else I18n.t("Books")


## "done", "begun" or "open", with "here_" in front of the board of the books one is on.
func mark_of(index: int) -> String:
	var journey: Dictionary = journey_state if in_daily() else state
	var mark := "done" if Progress.is_done(journey, index) else ("begun" if Progress.is_begun(journey, index) else "open")
	return "here_" + mark if index == int(journey["level"]) else mark


## What a screen reader says for each square.
func _name_squares(at: PackedInt32Array) -> void:
	var w: int = level["w"]
	for c in town.cells.size():
		var text := I18n.t("Row %d, column %d") % [c / w + 1, c % w + 1]
		if level["stop_at"].has(c):
			text += ". " + I18n.t("Stop of line %d") % (int(level["stop_at"][c]) + 1)
		elif at[c] >= 0:
			text += ". " + I18n.t("Track of line %d") % (at[c] + 1)
		else:
			text += ". " + I18n.t("This square has no track yet" if c in town.bare else "Empty")
		if c in town.hint_cells:
			text += ". " + I18n.t("The hint means this square")
		elif c in town.crossed:
			text += ". " + I18n.t("This way does not work")
		town.cells[c].accessibility_name = text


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
