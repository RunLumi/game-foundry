extends Control
## Ten Pair Table: flow, state and persistence. Rules live in rules.gd, the grid in board.gd,
## tiles in tile.gd, sheets in sheets.gd, the search for a way to win in advisor.gd. Identity:
## warm graphite page, saffron accent, sage tiles. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Pips = preload("res://scripts/pips.gd")
const Sight = preload("res://scripts/sight.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const PAGE := Color("#2B2623")
const PAGE_DEEP := Color("#1E1A18")
const EDGE := Color("#5A4E46")
const ON_PAGE := Color("#F5EBDD")
const MUTED := Color("#D3C6B5")
const SAFFRON := Color("#F0B13A")
const SAFFRON_EDGE := Color("#8A5E10")
const SAGE := Color("#8DB39A")
const SAGE_EDGE := Color("#5E7F69")
const TILE_INK := Color("#1B261F")

const SAVE := "user://ten_pair_v1.json"
const MAX_SAVED_MOVES := 6000
## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 2
const KEY_PAUSE_MS := 500  # a tap meant for Add rows must not take moves back
const REST_S := 1.5  # the pause after a finished board before the review request may show
## English source lines; every one is shown through I18n.t().
const COACH := [
	"Tap a tile to pick it.",
	"Now tap an equal tile, or one adding to 10.",
	"Tiles must share a row, column or diagonal.",
]

## What the last hint said, kept as a code so that a language change can say it again.
enum Why { NONE, PAIR, GUESS, ADD, BACK, STUCK }

var board_no := 1
var st: Dictionary = {}
var sel := -1
var hint_a := -1
var hint_b := -1
var hint_add := false  # the hint is to add rows
var hint_line: Array = []  # the proven way to clear the board; its first move is the next one
var why := Why.NONE
var why_pair := [0, 0]  # the two digits of the last hinted pair
var blocked: Array = []  # tiles in the way of the last refused pair, nearest first
var blocked_from := -1
var advisor := Advisor.new()
var hint_asked := false  # the player asked; false when the game looks for the way back
var note := ""
var coach_step := 0
var reduced_motion := false
var instant := false
var boards_cleared := 0
var pending: Variant = null
var recorded := false  # this board already counts as cleared
var round_counted := false  # this board already counts as a finished round for the review pause
var review := ReviewBridge.new()
var lang := ""  # the chosen language; "" follows the device
var daily_day := -1  # day index when the board on the table is the board of the day, else -1
var daily_cleared: Array = []  # day indexes of cleared daily boards
var home_board := 1  # the numbered board the player returns to after a daily board
var home_game: Dictionary = {}  # its moves while a daily board is open
var daily_game: Dictionary = {}  # an unfinished daily board: its day and moves
var key_ready_ms := 0  # the key button ignores taps until then, after it turned into Go back
var today_override := -1  # tests and captures set the day
var last_seal := 0  # mark reached by the latest win (0 = none); never saved

var f_title: Font
var f_mark: Font  # the name and the "?": Latin only, so no other script changes their height
var f_digit: Font
var f_ui: Font
var f_ui_bold: Font
var look: Dictionary = {}
var motion := Motion.new()
var board: Board
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title: Label
var title_sub: Label
var status: Label
var pips: Pips
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var add_btn: Button


func _ready() -> void:
	motion.owner = self
	instant = instant or DisplayServer.get_name() == "headless"
	_load()
	review.load_state()
	advisor.answered.connect(_on_answer)
	# The language is applied before any control is built. Every string is translated
	# explicitly (I18n.t), so the scene must not translate text a second time.
	I18n.apply(lang)
	_fonts()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	motion.reduced_motion = reduced_motion
	_construct()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if not _restore(pending):
		if daily_day >= 0:
			_leave_daily()
		else:
			start_board(board_no)
	pending = null
	_layout()
	if R.won(st):
		sheets.show_win.call_deferred()
	elif dead_end():
		_look_back()


func _process(_delta: float) -> void:
	if advisor.busy:
		advisor.work()


## Android's Back: a sheet closes first (the language list returns to the menu); with no sheet
## open the game saves and leaves. Godot's own quit is off in project.godot.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Lora-Variable.ttf", 700)
	f_mark = Look.font("res://fonts/Lora-Variable.ttf", 700)
	f_digit = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	font_fallbacks()
	look = {"face": SAGE, "ink": TILE_INK, "edge": SAGE_EDGE, "select": SAFFRON, "ring": ON_PAGE, "font": f_digit}


## Fallbacks for the current language (and, for the language list, every language's own name).
## A language this device cannot draw is shown in English rather than as blanks.
func font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_ui, f_ui_bold], with_names):
		TranslationServer.set_locale("en")
		I18n.attach_fallbacks([f_ui, f_ui_bold], with_names)
	var bold := Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	var chain: Array[Font] = [bold]
	chain.append_array(f_ui_bold.fallbacks)
	f_title.fallbacks = chain


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _is_on(v: Variant) -> bool:
	return v is bool and v


func _load() -> void:
	var s := read_data()
	board_no = _int_or(s.get("board_no"), 1, R.MAX_BOARD, 1)
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = _is_on(s.get("reduced_motion"))
	boards_cleared = _int_or(s.get("boards_cleared"), 0, 1000000, 0)
	pending = s.get("moves")
	recorded = _is_on(s.get("recorded"))
	lang = I18n.saved(s.get("lang"))
	daily_day = _int_or(s.get("daily"), -1, 1000000, -1)
	if daily_day >= 0 and Daily.board_for(daily_day) != board_no:
		daily_day = -1
	home_board = _int_or(s.get("home_board"), 1, R.MAX_BOARD, 1 if daily_day >= 0 else board_no)
	var aside: Variant = s.get("home_game")
	home_game = aside if aside is Dictionary else {}
	var open_daily: Variant = s.get("daily_game")
	daily_game = open_daily if open_daily is Dictionary else {}
	var days: Variant = s.get("daily_cleared")
	if days is Array:
		for d in days:
			if _is_num(d):
				daily_cleared = Daily.mark(daily_cleared, int(d))


## Replays saved moves onto board_no. False when they are not a legal game.
func _restore(moves: Variant) -> bool:
	if not (moves is Array) or (moves as Array).size() > MAX_SAVED_MOVES:
		return false
	var g := R.replay(board_no, moves)
	if g.is_empty():
		return false
	st = g
	recorded = recorded or R.won(st)  # a save of 1.0.0 counted its win but did not say so
	round_counted = R.won(st)
	_clear_marks()
	_forget_hint()
	note = ""
	return true


func persist() -> void:
	save_data({"board_no": board_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"boards_cleared": boards_cleared, "moves": st.get("moves", []), "recorded": recorded, "lang": lang,
		"daily": daily_day, "daily_cleared": daily_cleared, "home_board": home_board, "home_game": home_game,
		"daily_game": daily_game})


func save_data(v: Dictionary) -> bool:
	var f := FileAccess.open(SAVE + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify({"version": 1, "state": v}))
	f.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) == OK


func read_data() -> Dictionary:
	if not FileAccess.file_exists(SAVE):
		return {}
	var f := FileAccess.open(SAVE, FileAccess.READ)
	if f == null or f.get_length() > 400000:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── build ───────────────────────────────────────────────────────────────────
func _construct() -> void:
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()


## Saves and applies a language ("" follows the device). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_fonts()
	persist()


## Rebuilds the screen in the current language. The game itself is untouched.
func relocalize() -> void:
	# The kit binds viewport signals to controls; drop those bound to what is freed here.
	var resized: Signal = get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		if cb.get_bound_arguments().any(func(a: Variant) -> bool: return a is Node and is_instance_valid(a) and is_ancestor_of(a)):
			resized.disconnect(cb)
	for c in get_children():
		if c.name != "FeedbackAudio":
			remove_child(c)
			c.queue_free()
	note = ""
	_construct()
	Display.apply(self)
	_layout()


func _ghost(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 48)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var pad := Vector4(8, 6, 8, 6)
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(none, 24, ON_PAGE.darkened(0.25), 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(EDGE, 24, ON_PAGE, 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(SAFFRON, 24, SAFFRON_EDGE, 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(none, 24, ON_PAGE.darkened(0.6), 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(SAFFRON, 24), "ink": ON_PAGE, "ink_disabled": ON_PAGE.darkened(0.45)}, f_ui_bold, 18)
	return b


func _key_button(text: String, a11y: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = a11y
	b.custom_minimum_size = Vector2(w, 52)
	var pad := Vector4(8, 6, 8, 6)
	var none := Color(0, 0, 0, 0)
	var normal := Look.key(SAFFRON, 14, SAFFRON_EDGE, 4)
	var hover := Look.key(SAFFRON.lightened(0.08), 14, SAFFRON_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(SAFFRON_EDGE, 14, SAFFRON_EDGE, 1, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(EDGE, 14, EDGE, 1, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_PAGE, 14), "ink": PAGE, "ink_disabled": MUTED}, f_ui_bold, 18)
	return b


func _padded(parent: Node) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 12)
	m.add_theme_constant_override("margin_right", 12)
	parent.add_child(m)
	return m


func _build() -> void:
	layout_direction = I18n.direction()
	var bg := ColorRect.new()
	bg.color = PAGE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(PAGE_DEEP, 0.14, 128, 41))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_padded(page).add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	title = Look.label(titles, I18n.t("Ten Pair"), f_mark, 28, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = title.text
	title_sub = Look.label(titles, "", f_ui, 16, MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = _ghost("?", I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", f_mark)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost(I18n.t("Menu"), I18n.t("Open menu"), 76)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.name = "GridWell"
	board.root.custom_minimum_size = Vector2(0, 120)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(func() -> void:
		board.snap = true
		render())
	var srow := HBoxContainer.new()
	srow.add_theme_constant_override("separation", 8)
	_padded(page).add_child(srow)
	status = Look.label(srow, "", f_ui_bold, 18, ON_PAGE)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size.y = 52  # room for two lines, so the grid never jumps
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_name = I18n.t("Status")
	pips = Pips.new()
	pips.setup(R.ADDS_MAX, SAFFRON, MUTED, PAGE)
	pips.size_flags_horizontal = Control.SIZE_SHRINK_END
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	srow.add_child(pips)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.custom_minimum_size.y = 60  # room for a key button of two lines
	_padded(page).add_child(actions)
	undo_btn = _ghost(I18n.t("Undo"), I18n.t("Undo"), 76)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost(I18n.t("Hint"), I18n.t("Hint"), 76)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	add_btn = _key_button(I18n.t("Add rows"), I18n.t("Add rows"), 120)
	add_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_btn.pressed.connect(func() -> void:
		motion.press(add_btn)
		_on_key())
	actions.add_child(add_btn)
	scroll.resized.connect(_fit_page)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.z_index = 100


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	render()


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


func _clear_marks() -> void:
	sel = -1
	hint_a = -1
	hint_b = -1
	hint_add = false
	blocked = []
	blocked_from = -1


## A hint, its reason and a running search belong to one position: once it changes, they go.
func _forget_hint() -> void:
	hint_line = []
	advisor.clear()
	hint_asked = false
	why = Why.NONE


# ── flow ────────────────────────────────────────────────────────────────────
## Starts board n fresh. daily is the day index for the board of the day, or -1.
func start_board(n: int, daily: int = -1) -> void:
	sheets.close_sheets()
	board_no = n if n >= 1 and n <= R.MAX_BOARD else 1
	daily_day = daily
	if daily < 0:
		home_board = board_no
		home_game = {}
	st = R.deal(board_no)
	recorded = false
	round_counted = false
	last_seal = 0
	_clear_marks()
	_forget_hint()
	note = ""
	board.snap = true
	persist()
	render()


## The same board from its first move. A daily board keeps the numbered board put aside. A board
## that counts as cleared is not counted again.
func restart_board() -> void:
	var aside := home_game
	var counted := recorded
	start_board(board_no, daily_day)
	recorded = counted
	if daily_day >= 0:
		home_game = aside
		persist()


## Today's day index from the device's own calendar date.
func today() -> int:
	if today_override >= 0:
		return today_override
	var d := Time.get_date_dict_from_system()
	return maxi(0, Daily.day_index(int(d["year"]), int(d["month"]), int(d["day"])))


func daily_cleared_today() -> bool:
	return daily_cleared.has(today())


## Opens today's board, where it was left. The numbered board in progress is kept and comes back
## after it.
func play_daily() -> void:
	var t := today()
	if daily_day == t:
		sheets.close_sheets()
		return
	if daily_day < 0:
		home_game = {"moves": (st["moves"] as Array).duplicate(true), "recorded": recorded}
		home_board = board_no
	var aside := home_game
	var left := daily_game
	start_board(Daily.board_for(t), t)
	home_game = aside
	daily_game = {}
	if _is_num(left.get("day")) and int(left["day"]) == t and _restore(left.get("moves")):
		render()
		if dead_end():
			_look_back()
	recorded = daily_cleared.has(t)
	persist()


## After a numbered board the next one. After the board of the day the numbered board that was
## put aside, exactly as it was left, or the one after it when that was finished.
func next_board() -> void:
	if daily_day < 0:
		start_board(board_no + 1)
		return
	daily_game = {} if R.won(st) else {"day": daily_day, "moves": (st["moves"] as Array).duplicate(true)}
	_leave_daily()


## From the board of the day to the numbered board that was put aside.
func _leave_daily() -> void:
	var aside := home_game
	daily_day = -1
	board_no = home_board
	home_game = {}
	recorded = _is_on(aside.get("recorded"))
	var back := _restore(aside.get("moves"))
	if not back or R.won(st):
		start_board(home_board + 1 if back else home_board)
		return
	last_seal = 0
	sheets.close_sheets()
	board.snap = true
	persist()
	render()
	if dead_end():
		_look_back()


func can_undo() -> bool:
	return not (st["moves"] as Array).is_empty()


## No pair is left and no rows can be added: only going back helps.
func dead_end() -> bool:
	return R.stuck(st) and not R.can_add(st)


func tap_tile(i: int) -> void:
	var cells: Array = st["cells"]
	if i < 0 or i >= cells.size() or cells[i] == 0 or R.won(st):
		return
	var from := sel
	_clear_marks()
	note = ""
	if can_go_back() and not dead_end():
		_forget_hint()  # playing on: Add rows is back
	if from == i:
		Feedback.play("tap", self)
		render()
		return
	if from < 0:
		sel = i
		coach_step = maxi(coach_step, 1)
		Feedback.play("tap", self)
		render()
		motion.pop(board.tile_at(i), 0.6)
		return
	if R.can_pair(cells, from, i):
		_clear_pair(from, i)
		return
	_refuse(from, i)


## Says why two tiles do not clear, and points at the tile in the way when there is one.
func _refuse(from: int, to: int) -> void:
	var cells: Array = st["cells"]
	sel = to
	if not R.matches(cells[from], cells[to]):
		note = I18n.t("Not equal, and not 10.")
	else:
		blocked = Sight.blockers(cells, from, to)
		if blocked.is_empty():
			note = I18n.t("Not in a line.")
		else:
			if from > to:
				blocked.reverse()  # nearest to the first tile first
			blocked_from = from
			note = I18n.t("The %d is in the way.") % cells[blocked[0]]
	Feedback.play("error", self)
	render()
	motion.shake(board.tile_at(to if blocked.is_empty() else blocked[0]))


func _clear_pair(a: int, b: int) -> void:
	board.vanish(a, b)
	_play([mini(a, b), maxi(a, b)])
	if coach_step == 1:
		coach_step = 2
	elif coach_step == 2:
		coach_step = COACH.size()
	Feedback.play("place", self)
	persist()
	render()
	if R.won(st):
		_win()
	elif dead_end():
		_look_back()


## Makes one move. A move the hint gave keeps the rest of its line, so the next hint is ready.
func _play(m: Array) -> void:
	var rest: Array = []
	if not hint_line.is_empty() and hint_line[0] == m:
		rest = hint_line.slice(1)
	st = R.add_rows(st) if m[0] < 0 else R.take(st, m[0], m[1])
	_clear_marks()
	_forget_hint()
	hint_line = rest
	note = ""


func _win() -> void:
	if not recorded:
		recorded = true
		var before := boards_cleared
		boards_cleared += 1
		last_seal = Milestones.reached(before, boards_cleared)
		if daily_day >= 0:
			daily_cleared = Daily.mark(daily_cleared, daily_day)
	persist()
	render()
	sheets.show_win.call_deferred()
	_round_over()


## A cleared board is the finished round. The pause after it, with the cleared sheet still open, is
## the one place for the system review request; the bridge decides, and is silent without its plugin.
func _round_over() -> void:
	if round_counted:
		return
	round_counted = true
	review.record_completion(maxi(boards_cleared, review.completions() + 1))
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


func at_rest() -> void:
	review.maybe_request_review(RELEASE, R.won(st) and sheets.page == "win")


func _on_key() -> void:
	if not can_go_back():
		add_rows()
	elif Time.get_ticks_msec() >= key_ready_ms:
		go_back()


func add_rows() -> void:
	if not R.can_add(st):
		return
	_play([R.ADD, R.ADD] if R.adds_left(st) > 0 else [R.SPARE, R.SPARE])
	coach_step = COACH.size()
	Feedback.play("page", self)
	persist()
	render()
	board.scroll_to_end()
	if dead_end():
		_look_back()


func undo() -> void:
	if not can_undo():
		return
	var prev := R.undo(st)
	if prev.is_empty():
		return
	st = prev
	last_seal = 0
	_clear_marks()
	_forget_hint()
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
## Marks the next move of a proven way to clear the board. When none is found the key button
## leads back to the latest place that has one; asking again puts Add rows back.
func hint() -> void:
	if R.won(st) or advisor.busy:
		return
	var offered := can_go_back()
	_clear_marks()
	note = ""
	if dead_end():
		if not offered:
			_look_back()
		else:
			render()
		return
	if offered:
		_forget_hint()
	elif hint_line.is_empty():
		_ask(true)
		return
	else:
		_light()
	render()


func _look_back() -> void:
	_ask(false)
	why = Why.STUCK if not can_go_back() else Why.BACK


func _ask(by_player: bool) -> void:
	hint_asked = by_player
	advisor.ask(st, instant)
	render()


func _on_answer() -> void:
	if advisor.found:
		hint_line = advisor.line
		_light()
	elif advisor.back_to >= 0:
		why = Why.BACK
		key_ready_ms = 0 if instant else Time.get_ticks_msec() + KEY_PAUSE_MS
	elif hint_asked:
		var h := R.hint(st)
		if h.is_empty():
			hint_add = true
			why = Why.ADD
		else:
			_mark(h["a"], h["b"])
			why = Why.GUESS
	render()


func _light() -> void:
	var m: Array = hint_line[0]
	if m[0] < 0:
		hint_add = true
		why = Why.ADD
	else:
		_mark(m[0], m[1])
		why = Why.PAIR
	Feedback.play("tap", self)


func _mark(a: int, b: int) -> void:
	hint_a = a
	hint_b = b
	why_pair = [st["cells"][a], st["cells"][b]]
	board.show_tile(b)
	board.show_tile(a)


func can_go_back() -> bool:
	return not advisor.busy and advisor.back_to >= 0 and not R.won(st)


## How many moves Go back takes back.
func back_moves() -> int:
	return (st["moves"] as Array).size() - advisor.back_to if can_go_back() else 0


func go_back() -> void:
	if not can_go_back():
		return
	var line := advisor.back_line
	st = R.replay(board_no, (st["moves"] as Array).slice(0, advisor.back_to))
	_clear_marks()
	_forget_hint()
	board.snap = true
	render()
	hint_line = line
	_light()
	note = I18n.t("From here it can be cleared.")
	persist()
	render()


## The last hint explained, for the "?" sheet; "" when there is none.
func why_text() -> String:
	match why:
		Why.PAIR:
			return "%s. %s" % [_why_pair(), I18n.t("This pair is part of a way to clear the board.")]
		Why.GUESS:
			return "%s." % _why_pair()
		Why.ADD:
			return I18n.t("Adding rows is the next step: it copies every tile left onto the end.")
		Why.BACK:
			return I18n.t("No way to clear the board was found from here. Go back takes you to a place that has one.")
		Why.STUCK:
			return I18n.t("No pairs left. Undo a step.")
	return ""


func _why_pair() -> String:
	var lo := mini(why_pair[0], why_pair[1])
	var hi := maxi(why_pair[0], why_pair[1])
	return (I18n.t("%d and %d are equal") if lo == hi else I18n.t("%d + %d make 10")) % [lo, hi]


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if R.won(st):
		return I18n.t("Board cleared.")
	if note != "":
		return note
	if advisor.busy:
		return I18n.t("Looking for a way to win.")
	if can_go_back():
		return I18n.t("Stuck, but this board can be cleared.") if dead_end() else I18n.t("No way to win found from here.")
	if hint_a >= 0:
		return I18n.t("Try the dashed tiles.")
	if hint_add:
		return I18n.t("Add rows is the next step.")
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if R.stuck(st):
		if R.adds_left(st) > 0:
			return I18n.t("No pairs. Add rows.")
		return I18n.t("No pairs. One free add.") if R.can_add(st) else I18n.t("No pairs left. Undo a step.")
	if sel >= 0:
		return I18n.t("Pick a match.")
	return I18n.t("Tiles left: %d") % R.remaining(st)


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = I18n.t("Board of the day") if daily_day >= 0 else I18n.t("Board %d") % board_no
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = R.won(st)
	_render_key()
	pips.set_state(R.adds_left(st), not st["spare"])
	_fit_title()
	_fit_actions()
	_fit_status()
	board.place_all(not instant and not reduced_motion)


## The key button: Add rows, the free add, or the way back when one is on offer.
func _render_key() -> void:
	if can_go_back():
		add_btn.disabled = false
		add_btn.text = I18n.t("Go back (%d)") % back_moves()
		add_btn.accessibility_name = I18n.t("Go back. Moves: %d") % back_moves()
		return
	add_btn.disabled = not R.can_add(st)
	add_btn.text = I18n.t("Free add") if R.adds_left(st) <= 0 and R.can_add(st) else I18n.t("Add rows")
	add_btn.accessibility_name = add_btn.text


## A design size in pixels with the Larger text setting counted in.
func _px(base: int) -> int:
	return roundi(base * Display.LARGE_SCALE) if Display.large_text else base


## Sets a control's size to `base` less `step`, never below 16 px. The kit keeps the design size
## in a meta value; it is written here so a stepped size is never taken for the design's own.
func _size_text(c: Control, base: int, step: int) -> void:
	c.set_meta(&"_display_px", base)
	c.add_theme_font_size_override("font_size", maxi(16, _px(base) - step))


## The action row steps its text down together, never below 16 px, until it fits the phone; a
## long key button then takes two lines. The row never widens the page.
func _fit_actions() -> void:
	var row: Container = undo_btn.get_parent()
	var budget := get_viewport_rect().size.x - 24.0
	add_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	for step in 10:
		for b in [undo_btn, hint_btn, add_btn]:
			_size_text(b, 18, step)
		if _row_min_width(row) <= budget:
			return
	add_btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _row_min_width(row: Container) -> float:
	var w := 8.0 * maxf(row.get_child_count() - 1, 0)
	for b in row.get_children():
		w += (b as Control).get_combined_minimum_size().x
	return w


## The name keeps one line: beside a wide Menu button it steps down, to 16 px at least.
func _fit_title() -> void:
	var room := get_viewport_rect().size.x - 24.0 - 48.0 - 16.0 - menu_btn.get_combined_minimum_size().x
	var px := 28
	while px > 16 and f_mark.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(px)).x > room:
		px -= 1
	title.set_meta(&"_display_px", px)
	title.add_theme_font_size_override("font_size", _px(px))


## The status keeps to two lines beside the pips: a long line steps down, to 16 px at least.
func _fit_status() -> void:
	var room := get_viewport_rect().size.x - 24.0 - 8.0 - pips.get_combined_minimum_size().x
	for step in 10:
		_size_text(status, 18, step)
		var px := status.get_theme_font_size("font_size")
		var h := f_ui_bold.get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_LEFT, room, px).y
		if h <= f_ui_bold.get_height(px) * 2.2 or px <= 16:
			return


# ── QA hooks (tools/qa_shot.gd, tests, store capture; the modes live in qa_hooks.gd) ──
func qa_reset(n: int) -> void:
	QaHooks.reset(self, n)


func qa_play_solution(n: int, stop_at_add: bool = false) -> int:
	return QaHooks.play(self, n, stop_at_add)


func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)
