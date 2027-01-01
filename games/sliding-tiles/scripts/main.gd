extends Control
## Sliding Tiles: bring the tiles of a walnut tray in order. One page: a plan of the finished board,
## the tray, two lines of text, and a workbench with four tools. Rules live in rules.gd, boards in
## trays.gd, hints in guide.gd, drawing and touch in board_view.gd, sheets in sheets.gd.

const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Trays = preload("res://scripts/trays.gd")
const Rules = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const Save = preload("res://scripts/save.gd")
const Motion = preload("res://scripts/motion.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Pictures = preload("res://scripts/pictures.gd")
const I18n = preload("res://scripts/i18n.gd")
const Keys = preload("res://scripts/keys.gd")
const BoardView = preload("res://scripts/board_view.gd")
const PlanView = preload("res://scripts/plan_view.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Look = preload("res://scripts/fonts.gd")
const P = preload("res://scripts/palette.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Qa = preload("res://scripts/qa.gd")

const TITLE := "Sliding Tiles"
const MAX_WIDTH := 640.0
const LINE_PX := 18
const LEAST_CELL := 44.0
const RELEASE := 10  # the build number in export_presets.cfg
const SETTLE_S := 0.7  # Next takes the place of Hint: a tap meant for Hint must not press it
const REST_S := 2.0  # quiet seconds after a finished board before a review may be asked for
const FACES := ["numbers", "picture", "both"]

var state: Dictionary = {}   # see save.gd
var tray: Dictionary = {}    # the open board, see trays.gd
var part: Dictionary = {}    # {"entries", "moves", "back"} of the open board
var board: BoardView
var plan: PlanView
var page_scroll: ScrollContainer
var motion := Motion.new()
var sheets: Sheets
var f_display: Font
var f_ui: Font
var f_ui_bold: Font
var title_label: Label
var round_label: Label
var count_label: Label
var status_label: Label
var undo_button: Keys.Tool
var face_button: Keys.Tool
var hint_button: Keys.Tool
var boards_button: Keys.Tool
var help_button: Keys.Tool
var menu_button: Keys.Tool
var next_button: Button

var _wall: Control
var _tools: HBoxContainer
var _margin: MarginContainer
var _route: Dictionary = {}   # the hint being shown
var _step := 0
var _why: Dictionary = {}      # the last hint, explained in the "?" sheet
var _note := ""               # a badge earned on this board
var _message := ""            # said once, until the next change
var _line := ""
var _counted := false         # this solve of the open board has already been counted
var _review := ReviewBridge.new()


func _ready() -> void:
	motion.watch_buttons(self)
	Display.load_settings()
	_take_over(Save.read(), false)
	_review.load_state()
	_build_view()
	_load_board()


## Takes over a save at the start, or a backup, which replaces the badges as well.
func _take_over(new_state: Dictionary, replaces: bool) -> void:
	state = new_state
	if not replaces:
		state = Save.with_solved(state, _solved_keys())
	motion.reduced_motion = state["reduced_motion"]
	I18n.apply(state["lang"])
	if state["day"]["open"] and state["day"]["date"] != Daily.today():
		state = state.merged({"day": state["day"].merged({"open": false}, true)}, true)
	_count_badges()


## The boards the badge file knows; the save may have lost some of them.
func _solved_keys() -> Array:
	Milestones.solved_count()  # reads its file on first use
	return Milestones._solved.keys()


## Badges count what the save calls done.
func _count_badges() -> void:
	Milestones.solved_count()  # reads its file on first use
	if Milestones._solved.keys().size() != state["done"].size() or not Milestones._solved.has_all(state["done"].keys()):
		Milestones._solved = state["done"].duplicate()
		Milestones._save()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if sheets != null and sheets.is_open():
			sheets.back()
		elif in_daily():
			close_daily()
		else:
			get_tree().quit()


# ── settings ────────────────────────────────────────────────────────────────
func persist() -> void:
	if not Save.write(state):
		push_warning(TITLE + ": progress could not be saved.")


func set_reduced_motion(value: bool) -> void:
	motion.reduced_motion = value
	board.still = value
	state = state.merged({"reduced_motion": value}, true)
	persist()


func set_language(code: String) -> void:
	state = state.merged({"lang": code}, true)
	I18n.apply(code)
	_note = ""  # a sentence in the old language
	persist()


## Builds the page again in the present language; the board stays.
func relocalize() -> void:
	sheets.close_all()
	for child in page_scroll.get_children():
		page_scroll.remove_child(child)
		child.queue_free()
	_build_view()
	_load_board()


## Replaces everything with a backup; the caller has asked first.
func adopt_backup(text: String) -> bool:
	var found := Save.restore(text)
	if found.is_empty():
		return false
	Save.write_days(found["days"])
	_take_over(found["state"], true)
	Save.write_settings(found)
	persist()
	board.still = motion.reduced_motion
	relocalize()
	menu_button.grab_focus(true)
	return true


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
	f_ui = Look.ui()
	f_ui_bold = Look.ui(true)
	font_fallbacks()
	theme = Theme.new()
	theme.default_font = f_ui
	theme.default_font_size = 18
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
	_margin = MarginContainer.new()
	_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_theme_constant_override("margin_top", 10)
	_margin.add_theme_constant_override("margin_bottom", 12)
	page_scroll.add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_margin.add_child(column)
	_build_header(column)
	_build_board(column)
	_build_bench(column)
	_fit_column()
	Display.watch(self)


## What stays for the life of the scene: the wall with its bench, the scrolling page, the sheets.
func _build_frame() -> void:
	_wall = Control.new()
	_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wall.draw.connect(_draw_wall)
	add_child(_wall)
	_wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_scroll = ScrollContainer.new()
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	page_scroll.resized.connect(_fit_column)
	page_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _wall.queue_redraw())
	sheets = Sheets.new(self)
	sheets.sheet_layer = Control.new()
	sheets.sheet_layer.name = "SheetLayer"
	sheets.sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer in [page_scroll, sheets.sheet_layer]:
		add_child(layer)
		layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		SafeArea.attach(layer)


## Plaster above, and the bench from the tools down to the edge of the screen.
func _draw_wall() -> void:
	var all := Rect2(Vector2.ZERO, _wall.size)
	_wall.draw_rect(all, P.WALL)
	if not is_instance_valid(_tools):
		return
	var top := _tools.global_position.y - _wall.global_position.y - 14.0
	var fade := PackedVector2Array([Vector2(0, top * 0.45), Vector2(all.end.x, top * 0.45), Vector2(all.end.x, top), Vector2(0, top)])
	_wall.draw_polygon(fade, PackedColorArray([P.WALL, P.WALL, P.WALL_LOW, P.WALL_LOW]))
	_wall.draw_rect(Rect2(0, top, all.end.x, all.end.y - top), P.BENCH)
	_wall.draw_rect(Rect2(0, top, all.end.x, 4.0), P.BENCH_EDGE)


func _fit_column() -> void:
	if not is_instance_valid(_margin):
		return
	var side := int(maxf(10.0, (page_scroll.size.x - MAX_WIDTH) * 0.5))
	_margin.add_theme_constant_override("margin_left", side)
	_margin.add_theme_constant_override("margin_right", side)
	fit_board.call_deferred()


## The tray is as large as the width and the free height allow, never with cells below 44.
func fit_board() -> void:
	if not is_instance_valid(board) or board.entries.is_empty() or not board.is_inside_tree():
		return
	_fit_line()
	_fit_header()
	var px := roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0))
	# Two lines of text always have their place, so a message never moves the tray.
	status_label.custom_minimum_size.y = ceilf(minf(status_label.get_theme_font("font").get_height(px) * 2.0 + 3.0, px * 3.0))
	var others := _margin.get_combined_minimum_size().y - board.custom_minimum_size.y
	var width := minf(page_scroll.size.x - 20.0, MAX_WIDTH)
	var least := LEAST_CELL * board.n / (1.0 - 2.0 * BoardView.FRAME) + 2.0
	board.custom_minimum_size.y = maxf(minf(least, width), floorf(minf(width, page_scroll.size.y - others)))
	_wall.queue_redraw()


func _build_header(column: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	column.add_child(header)
	plan = PlanView.new()
	plan.name = "Plan"
	plan.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	plan.layout_direction = Control.LAYOUT_DIRECTION_LTR
	plan.pressed.connect(func() -> void: sheets.open_plan(plan))
	header.add_child(plan)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(words)
	title_label = Keys.label(words, TITLE, f_display, 24, P.INK)
	round_label = Keys.label(words, "", f_ui, 16, P.MUTED)
	for line in [title_label, round_label]:  # always one line each: see _fit_header
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.clip_text = true
	help_button = Keys.tool("help", I18n.t("Help"), func() -> void: sheets.open_help(help_button), false)
	help_button.text = "?"
	help_button.add_theme_font_size_override("font_size", 24)
	help_button.add_theme_font_override("font", Look.ui(true))  # without the tall fallback fonts
	menu_button = Keys.tool("menu", I18n.t("Menu"), func() -> void: sheets.open_menu(), false)
	for key in [help_button, menu_button]:
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		header.add_child(key)


func _build_board(column: VBoxContainer) -> void:
	_spacer(column, 1.0)
	board = BoardView.new()
	board.name = "Tray"
	board.layout_direction = Control.LAYOUT_DIRECTION_LTR
	board.font = Look.figures()
	board.still = motion.reduced_motion
	board.pushed.connect(push)
	board.refused.connect(_refuse)
	column.add_child(board)
	_spacer(column, 0.3)
	count_label = Keys.label(column, "", f_ui_bold, 18, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	count_label.name = "Count"
	status_label = Keys.label(column, "", f_ui, LINE_PX, P.INK, HORIZONTAL_ALIGNMENT_CENTER)
	status_label.name = "Status"
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE  # hints are read aloud
	_spacer(column, 1.0)


func _spacer(column: VBoxContainer, share: float) -> void:
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	space.size_flags_stretch_ratio = share
	column.add_child(space)


func _build_bench(column: VBoxContainer) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(gap)
	_tools = HBoxContainer.new()
	_tools.name = "Tools"
	_tools.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_tools.add_theme_constant_override("separation", 10)
	_tools.item_rect_changed.connect(func() -> void: _wall.queue_redraw())
	column.add_child(_tools)
	undo_button = Keys.tool("undo", I18n.t("Undo"), _undo)
	face_button = Keys.tool("numbers", I18n.t("Numbers or picture"), _turn_face)
	hint_button = Keys.tool("hint", I18n.t("Hint"), _hint)
	hint_button.accessibility_description = I18n.t("Shows the next tile and where it belongs. Press again and it makes that push.")
	boards_button = Keys.tool("boards", I18n.t("Boards"), func() -> void: sheets.open_books(boards_button))
	next_button = Keys.wide("", _next, "bench", false, 20)
	next_button.size_flags_stretch_ratio = 2.35
	for key in [undo_button, face_button, hint_button, boards_button, next_button]:
		key.custom_minimum_size.y = 62
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tools.add_child(key)


# ── the open board ──────────────────────────────────────────────────────────
func in_daily() -> bool:
	return state["day"]["open"]


func index() -> int:
	return int(state["level"])


func is_solved() -> bool:
	return Rules.complete(part["entries"], tray["goal"])


func _load_board() -> void:
	if in_daily():
		tray = Trays.day(state["day"]["date"])
		part = {"entries": state["day"]["entries"], "moves": state["day"]["moves"], "back": state["day"]["back"]}
	else:
		tray = Trays.make(index())
		part = Save.board(state, index())
	_counted = is_solved()
	_note = ""
	_message = ""
	_forget_hint()
	_dress_board()
	board.open(tray["n"], part["entries"], tray["goal"])
	_refresh()
	fit_board.call_deferred()


func _dress_board() -> void:
	board.face = state["face"]
	board.picture = Pictures.picture(tray["picture"])
	board.plank = Pictures.plank(tray["picture"])
	plan.show_plan(tray["n"], tray["goal"], null if state["face"] == "numbers" else board.picture)
	board.queue_redraw()


## Pushes the tile at `cell` toward the gap with everything between; `how_far` a finger has
## already carried it.
func push(cell: int, how_far: float = 0.0) -> void:
	var next := Rules.push(tray["n"], part["entries"], cell)
	if next.is_empty() or is_solved():
		return
	var gap: int = part["entries"].find(0)
	var tiles := Rules.line(tray["n"], part["entries"], cell).size()
	var followed: bool = not _route.is_empty() and _step < _route["pushes"].size() and _route["pushes"][_step] == cell
	var homes := Rules.home(part["entries"], tray["goal"])
	part = {"entries": next, "moves": int(part["moves"]) + tiles, "back": Save.capped(part["back"] + [gap])}
	_message = ""
	if followed:
		_step += 1
		if _step >= _route["pushes"].size():
			_forget_hint()
	else:
		_forget_hint()
	if is_solved():
		_record_solve()
	_keep()
	_show_hint()
	board.show_entries(next, how_far)
	_refresh()
	if is_solved():
		_celebrate()
	else:
		Feedback.play("chime" if Rules.home(next, tray["goal"]) > homes else "place", self)


func _celebrate() -> void:
	_forget_hint()
	Feedback.play("solve", self)
	next_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	get_tree().create_timer(SETTLE_S).timeout.connect(func() -> void: next_button.mouse_filter = Control.MOUSE_FILTER_STOP)
	next_button.grab_focus(true)  # for the keyboard; no ring until a key is used
	get_tree().create_timer(REST_S).timeout.connect(_at_rest)


func _refuse(cell: int) -> void:
	if cell == part["entries"].find(0) or is_solved():
		return
	board.bump(cell)
	_say_once(I18n.t("Only tiles in line with the gap can move."))


func _say_once(text: String) -> void:
	_message = text
	_refresh()


func _keep() -> void:
	if in_daily():
		state = state.merged({"day": state["day"].merged(part, true)}, true)
	else:
		state = Save.with_board(state, index(), part)
	persist()


## Today's board counts for its day, a board of the books for the badges.
func _record_solve() -> void:
	if not _counted:
		_review.record_completion(_review.completions() + 1)
	_counted = true
	if in_daily():
		Daily.record_solve(state["day"]["date"])
		return
	state = Save.with_done(state, index(), part["moves"], HintLog.used(level_key()) == 0 and _from_start())
	_note = Milestones.record(str(index()), Trays.COUNT)


## Every slide since the start was counted: going all the way back leads to the start. (A board
## taken over from 1.0 has no count; more than 400 steps back are not kept and not questioned.)
func _from_start() -> bool:
	if part["back"].size() >= Save.MOST_BACK:
		return true
	var entries: Array = part["entries"]
	for i in range(part["back"].size() - 1, -1, -1):
		entries = Rules.push(tray["n"], entries, part["back"][i])
	return entries == tray["start"]


## Asks only while a finished, saved board is on the page and nothing else is open.
func _at_rest() -> void:
	_review.maybe_request_review(RELEASE, is_solved() and not sheets.is_open())


func _undo() -> void:
	if part["back"].is_empty():
		return
	var back: Array = part["back"].duplicate()
	var gap_was: int = back.pop_back()
	var tiles := Rules.line(tray["n"], part["entries"], gap_was).size()
	var entries := Rules.push(tray["n"], part["entries"], gap_was)
	part = {"entries": entries, "moves": maxi(0, int(part["moves"]) - tiles), "back": back}
	_forget_hint()
	_message = ""
	_keep()
	board.show_entries(entries)
	Feedback.play("place", self)
	_refresh()


func can_restart() -> bool:
	return part["entries"] != tray["start"]


func restart() -> void:
	part = {"entries": tray["start"].duplicate(), "moves": 0, "back": []}
	HintLog._counts.erase(level_key())
	HintLog._save()
	_counted = false
	_note = ""
	_message = ""
	_forget_hint()
	_keep()
	board.open(tray["n"], part["entries"], tray["goal"])
	_refresh()


func _turn_face() -> void:
	state = state.merged({"face": FACES[(FACES.find(state["face"]) + 1) % FACES.size()]}, true)
	persist()
	_dress_board()
	Feedback.play("tap", self)
	_say_once(Words.face(state["face"]))


# ── hint ────────────────────────────────────────────────────────────────────
## The first press shows the tile, its place and the push; each further press makes one push.
func _hint() -> void:
	if is_solved():
		return
	if _route.is_empty():
		_route = Guide.route(tray["n"], part["entries"], tray["goal"])
		_step = 0
		if _route.is_empty():
			return
		_why = {"route": _route, "n": tray["n"]}
		HintLog.add(level_key())
		_message = ""
		_show_hint()
		Feedback.play("tap", self)
		_refresh()
		return
	HintLog.add(level_key())
	push(_route["pushes"][_step])


func _show_hint() -> void:
	var on := not _route.is_empty()
	board.hint_push = _route["pushes"][_step] if on else -1
	board.hint_tiles = _route["tiles"] if on else []
	board.hint_cells = _route["cells"] if on else []
	if on and _route["cells"].size() >= 9:  # the last nine: the tile of this push and its place
		var value := int(part["entries"][board.hint_push])
		board.hint_tiles = [value]
		board.hint_cells = [tray["goal"].find(value)]
	board.queue_redraw()


func _forget_hint() -> void:
	_route = {}
	_step = 0
	board.hint_tiles = []
	board.hint_cells = []
	board.hint_push = -1


## The reason of the last hint, for the "?" sheet; "" when there was none.
func why_text() -> String:
	return "" if _why.is_empty() else Words.why(_why["route"], _why["n"])


func level_key() -> String:
	return Daily.level_key(state["day"]["date"]) if in_daily() else str(index())


# ── moving between boards ───────────────────────────────────────────────────
func _next() -> void:
	if in_daily():
		close_daily()
		return
	var to := Save.next_open(state, index())
	if to < 0:
		sheets.open_books(next_button)
	else:
		open_board(to)


## Opens any board of the books; each keeps its tiles and its steps back.
func open_board(to: int) -> void:
	if to < 0 or to >= Trays.COUNT:
		return
	var way := 1 if to >= index() else -1
	var day: Dictionary = state["day"].merged({"open": false}, true)
	state = Save.leave(state, index()).merged({"level": to, "day": day}, true)
	_why = {}
	persist()
	_load_board()
	if is_solved():
		restart()  # opened again, a finished board is played again
	motion.slide_swap(board, way)
	board.places[0].grab_focus(true)  # for the keyboard: the key that led here may be gone


func open_daily() -> void:
	var today := Daily.today()
	var day: Dictionary = state["day"]
	if day["date"] != today:
		day = {"date": today, "entries": Trays.day(today)["start"].duplicate(), "moves": 0, "back": []}
	state = state.merged({"day": day.merged({"open": true}, true)}, true)
	_why = {}
	persist()
	_load_board()


func close_daily() -> void:
	state = state.merged({"day": state["day"].merged({"open": false}, true)}, true)
	_why = {}
	persist()
	_load_board()


# ── what the page says ──────────────────────────────────────────────────────
func _refresh() -> void:
	var solved := is_solved()
	_fit_header()
	count_label.text = Words.count(part, tray)
	_say(Words.status(self))
	undo_button.disabled = part["back"].is_empty()
	face_button.kind = state["face"]
	face_button.accessibility_description = Words.face(state["face"])
	for key in [hint_button, boards_button]:
		key.visible = not solved
	next_button.visible = solved
	next_button.text = I18n.t("Back to the boards") if in_daily() else (I18n.t("Next") if Save.next_open(state, index()) >= 0 else I18n.t("Boards"))
	next_button.accessibility_name = next_button.text
	for key in [undo_button, face_button, hint_button, boards_button]:
		key.queue_redraw()
	plan.accessibility_name = I18n.t("The finished board")
	Words.name_places(self)


func _say(text: String) -> void:
	_line = text.replace(": ", ":\u00a0")  # a number stays with its word
	_fit_line()


## Never more than two rows, so the tray never moves. What is too long first loses the extra size
## of Larger text, then everything after its first sentence. A screen reader gets the whole line.
func _fit_line() -> void:
	status_label.accessibility_name = _line
	for words in [_line, Words.first_sentence(_line)]:
		status_label.text = words
		for px in range(roundi(LINE_PX * (Display.LARGE_SCALE if Display.large_text else 1.0)), 15, -1):
			if status_label.get_theme_font_size("font_size") != px:
				status_label.add_theme_font_size_override("font_size", px)
			if status_label.size.x < 60.0 or status_label.get_line_count() <= 2:
				return


## Name and board keep one line each: smaller letters first, then a shorter name for the board.
func _fit_header() -> void:
	var scale := Display.LARGE_SCALE if Display.large_text else 1.0
	var room := title_label.size.x
	if room < 60.0:
		return
	_one_line(title_label, [TITLE], roundi(24 * scale), 16, room)
	_one_line(round_label, Words.round_names(self), roundi(16 * scale), 16, room)
	round_label.accessibility_name = Words.round_names(self)[0]


func _one_line(label: Label, texts: Array, most: int, least: int, room: float) -> void:
	var font := label.get_theme_font("font")
	for text in texts:
		label.text = text
		for px in range(most, least - 1, -1):
			if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= room:
				label.add_theme_font_size_override("font_size", px)
				return
	label.add_theme_font_size_override("font_size", least)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if sheets.is_open():
		if event.keycode == KEY_ESCAPE:
			sheets.back()
			get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_Z:
			_undo()
		KEY_H:
			_hint()
		KEY_P:
			_turn_face()
		_:
			return
	get_viewport().set_input_as_handled()


## States for store pictures and checks (tools/qa_shot.gd); never called by the game.
func qa_mode(mode: String) -> void:
	Qa.show(self, mode)
