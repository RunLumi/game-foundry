extends Control
## Four in a Row Table: flow, state and persistence. Rules live in rules.gd, the computer
## in ai.gd, the board in board.gd, the pieces in disc.gd, sheets in sheets.gd.
## Identity: deep teal board, coral solid discs, cream ringed discs, gold for hints and the
## winning line. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Disc = preload("res://scripts/disc.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const I18n = preload("res://scripts/i18n.gd")
const Fallbacks = preload("res://scripts/font_fallbacks.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
const Desk = preload("res://scripts/puzzle_desk.gd")
const Deep = preload("res://scripts/deep.gd")
const PageKit = preload("res://scripts/page_kit.gd")
const QA = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const PAGE := Color("#072228")
const PAGE_DEEP := Color("#02100F")
const BOARD := Color("#0E3B43")
const BOARD_RIM := Color("#2E7C8A")
const SEAT := Color("#0C3138")
const ON_PAGE := Color("#F6EBD3")
const INK := Color("#10242A")
const CORAL := Color("#F26B5B")
const CORAL_EDGE := Color("#A83A2C")
const GOLD := Color("#F2C14E")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 3
const COACH := [
	"Tap a column to drop your disc.",
	"Line up four in any direction.",
	"Stuck? Try Hint, or Undo a move.",
]
const AI_DELAY := 0.7
const END_DELAY := 0.9
const REST_S := 1.6  # a pause after a finished game before anything else may appear
const STEP_AFTER := 2  # this many wins or losses in a row at a level offers the next one

var number := 1
var mode := "cpu"      # "cpu", "two" (two people) or "puzzle"
var level := 0         # an index into AI.LEVEL_NAMES; a new player starts at Easy
var scores: Array = [0, 0]
var st: Dictionary = {}
var marks: Array = []
var preview_col := 3
var hint_col := -1
var why_text := ""
var note := ""        # a refusal, shown until the next action
var said := ""        # what the computer just did, shown when nothing more urgent is
var coach_step := 0
var busy := false
var reduced_motion := false
var instant := false
var games_played := 0
var games_won := 0
var level_wins: Array = SaveFile.counts(null, AI.LEVELS, 0)   # wins per level, as AI.LEVEL_NAMES
var firsts_shown: Array = SaveFile.flags(null, AI.LEVELS)     # the first-win line has been shown there
var streak := 0                            # wins (+) or losses (-) in a row at this level
var counted := {}                          # {mode, level} the finished game was counted under
var names: Array = ["", ""]                # the two players' names; "" reads as Player 1 or 2
var desk := Desk.new(self)                 # the puzzles
var review := ReviewBridge.new()
var thinker: Thread = null                 # Expert's search
var think_id := 0                          # a finished search counts only if this has not moved on
var pending: Variant = null
var lang := ""                             # the chosen language; "" follows the phone
var last_ai_col := -1                      # the column the computer last played (for its line)

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var board: Board
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var key_btn: Button
var seat_panels: Array = []
var seat_names: Array = []
var seat_counts: Array = []
var seat_active: Array = [-1, -1]


func _ready() -> void:
	motion.owner = self
	review.load_state()
	instant = DisplayServer.get_name() == "headless"
	_fonts()
	_load()
	# Language is applied before any control is built. Every string is translated explicitly
	# (I18n.t), so the scene itself must not translate text a second time.
	I18n.apply(lang)
	_font_fallbacks()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	motion.reduced_motion = reduced_motion
	_construct()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var opened: Dictionary = pending if pending is Dictionary else {}
	pending = null
	var in_puzzle := mode == "puzzle"
	if in_puzzle:
		mode = "two" if str(opened.get("table_mode")) == "two" else "cpu"
	if not _restore_table(opened.get("game"), opened.get("undo")):
		start_game(number)
	if opened.get("puzzle_moves") is Array:
		desk.paused = (opened["puzzle_moves"] as Array).filter(SaveFile.is_num)
	if in_puzzle:
		desk.put_table_aside(mode)
		desk.show(desk.n, opened.get("puzzle_moves"))
	_layout()
	board.sync(st, false)
	board.show_line(false)
	if st["over"]:
		if mode != "puzzle":
			sheets.show_game_end.call_deferred()
	elif _computer_turn():
		_ai_turn()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Arvo-Bold.ttf", 700)
	f_num = Look.font("res://fonts/Arvo-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/Lato-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/Lato-Bold.ttf", 700)
	_font_fallbacks()


## Fallback fonts for the current language; without a font for it, English rather than blanks.
func _font_fallbacks(with_names: bool = false) -> void:
	if not Fallbacks.attach([f_ui, f_ui_bold, f_title, f_num], with_names) and DisplayServer.get_name() != "headless":
		push_warning("No font draws %s here; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := SaveFile.read()
	number = SaveFile.int_or(s.get("number"), 1, 999999, 1)
	mode = s["mode"] if s.get("mode") in ["two", "puzzle"] else "cpu"
	level = SaveFile.int_or(s.get("level"), 0, AI.LEVELS - 1, 0)
	var sc: Variant = s.get("scores")
	scores = SaveFile.counts(sc, 2, 9999) if sc is Array and sc.size() == 2 else [0, 0]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = SaveFile.int_or(c, 0, COACH.size(), COACH.size())
	reduced_motion = s.get("reduced_motion", false) == true
	lang = _saved_lang(s.get("lang"))
	games_played = SaveFile.int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = SaveFile.int_or(s.get("games_won"), 0, games_played, 0)
	level_wins = SaveFile.counts(s.get("level_wins"), AI.LEVELS, 1000000)
	firsts_shown = SaveFile.flags(s.get("firsts"), AI.LEVELS)
	for i in AI.LEVELS:
		if int(level_wins[i]) > 0:
			firsts_shown[i] = true
	streak = SaveFile.int_or(s.get("streak"), -999, 999, 0)
	var ct: Variant = s.get("counted")
	if ct is Dictionary and ct.get("mode") is String and SaveFile.is_num(ct.get("level")):
		counted = {"mode": ct["mode"], "level": int(ct["level"])}
	var nm: Variant = s.get("names")
	for i in 2:
		names[i] = SaveFile.clean_name(nm[i]) if nm is Array and nm.size() == 2 else ""
	var sk: Variant = s.get("skin")
	Disc.skin = [SaveFile.int_or(sk[0], 0, 3, 0), SaveFile.int_or(sk[1], 0, 3, 0)] if sk is Array and sk.size() == 2 else [0, 0]
	desk.n = SaveFile.int_or(s.get("puzzle"), 1, Puzzles.count(), 1)
	desk.solved = SaveFile.unpack(s.get("solved"), Puzzles.count())
	pending = s


## Optional key: the chosen language. "" (follow the phone) is the default; anything that is not
## a supported or loaded locale reads as "".
func _saved_lang(raw: Variant) -> String:
	if not (raw is String):
		return ""
	var code: String = raw
	if code == "" or code in I18n.LANGS or TranslationServer.get_loaded_locales().has(code):
		return code
	return ""


## True when the game that just ended is the first win at the current level and its line is due.
func first_win_due() -> bool:
	return mode == "cpu" and st["winner"] == 1 and int(level_wins[level]) == 1 and not firsts_shown[level]


## The first-win line has been shown: it never shows again at this level, even after an undo.
func mark_first_shown() -> void:
	firsts_shown[level] = true
	persist()


## Opens a saved table game with its undo steps. False when it is not a legal game.
func _restore_table(raw: Variant, undo_marks: Variant) -> bool:
	var g: Dictionary = R.restore(raw)
	if g.is_empty():
		return false
	st = g
	number = int(g["number"])
	marks.clear()
	var prev := -1
	for m in (undo_marks if undo_marks is Array else []):
		if SaveFile.is_num(m) and int(m) > prev and int(m) < (st["moves"] as Array).size():
			marks.append(int(m))
			prev = int(m)
	return true


func persist() -> void:
	var table: Dictionary = desk.shelf if mode == "puzzle" else {"number": st["number"], "moves": st["moves"], "undo": marks, "mode": mode}
	SaveFile.write({"number": table["number"], "mode": mode, "table_mode": table["mode"], "level": level, "scores": scores,
		"coach": coach_step, "reduced_motion": reduced_motion, "lang": lang, "games_played": games_played, "games_won": games_won,
		"level_wins": level_wins, "firsts": firsts_shown, "streak": streak, "counted": counted, "names": names, "skin": Disc.skin,
		"puzzle": desk.n, "solved": SaveFile.pack(desk.solved, Puzzles.count()), "puzzle_moves": st["moves"] if mode == "puzzle" else desk.paused,
		"game": {"number": table["number"], "moves": table["moves"]}, "undo": table["undo"]})


# ── build ───────────────────────────────────────────────────────────────────
func _construct() -> void:
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()


## Saves and applies a language ("" follows the phone). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_font_fallbacks()
	persist()


## Rebuilds the screen in the current language: every control is made again from the table.
## The game itself (board, scores, undo, hint) is untouched.
func relocalize() -> void:
	for c in get_children():
		remove_child(c)
		c.queue_free()
	seat_panels.clear()
	seat_names.clear()
	seat_counts.clear()
	seat_active = [-1, -1]
	if hint_col >= 0 and not st.is_empty() and not st["over"]:
		why_text = _advice()["why"]
	note = ""
	if said != "":
		said = _said_text(last_ai_col)
	_construct()
	board.set_hint(hint_col)
	_layout()
	board.sync(st, false)
	board.show_line(false)
	render()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = PAGE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(PAGE_DEEP, 0.12, 128, 17))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_seats()
	page.add_child(PageKit.spacer(1.0))
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 340)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	board.root.accessibility_name = I18n.t("Board")
	# The board's columns read left to right in every language; only text follows the language.
	board.root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(board.layout)
	status = Look.label(page, "", f_ui_bold, 18, ON_PAGE, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 50  # room for two lines, so the board never shifts under a finger
	status.accessibility_name = I18n.t("Status")
	_build_actions()
	page.add_child(PageKit.spacer(1.3))
	scroll.resized.connect(_fit_page)
	page.minimum_size_changed.connect(board.layout, CONNECT_DEFERRED)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.z_index = 100


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, I18n.t("Four in a Row"), f_title, 24, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = I18n.t("Four in a Row")
	title_sub = Look.label(titles, "", f_ui, 16, ON_PAGE.darkened(0.08), HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = PageKit.ghost(self, I18n.t("?"), I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = PageKit.ghost(self, "", I18n.t("Open menu"), 48)
	menu_btn.add_child(PageKit.MenuLines.new(ON_PAGE))
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)


func _build_seats() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	for who in [1, 2]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		panel.add_child(h)
		var d := Disc.new(who, true)
		d.custom_minimum_size = Vector2(30, 30)
		d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(d)
		var nm := Look.label(h, "", f_ui_bold, 18, ON_PAGE, HORIZONTAL_ALIGNMENT_LEFT, false)
		nm.clip_text = true
		nm.resized.connect(PageKit.fit_seat_name.bind(nm))
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var ct := Look.label(h, "0", f_num, 26, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, false)
		ct.size_flags_horizontal = Control.SIZE_SHRINK_END
		ct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		seat_panels.append(panel)
		seat_names.append(nm)
		seat_counts.append(ct)


func _build_actions() -> void:
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	undo_btn = PageKit.ghost(self, I18n.t("Undo"), I18n.t("Undo"), 76)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = PageKit.ghost(self, I18n.t("Hint"), I18n.t("Hint"), 76)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = PageKit.key_button(self, I18n.t("Play again"), I18n.t("Play again"), 140)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		if mode == "puzzle":
			desk.next()
		else:
			new_game())
	actions.add_child(key_btn)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	board.layout()
	render()


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


# ── flow ────────────────────────────────────────────────────────────────────
func seat_name(who: int) -> String:
	if mode == "two":
		return names[who - 1] if names[who - 1] != "" else I18n.t("Player %d") % who
	return I18n.t("You") if who == 1 else I18n.t("Computer")


func start_game(n: int) -> void:
	sheets.close_sheets()
	number = clampi(n, 1, 999999)
	st = R.new_game(number)
	marks.clear()
	_clear_marks()
	preview_col = 3
	note = ""
	said = ""
	_stop_thinking()
	persist()


func new_game() -> void:
	desk.leave()
	start_game(number + 1)
	board.sync(st, false)
	board.show_line(false)
	render()
	if _computer_turn():
		_ai_turn()


## Switch who you play. Changing only the level applies to the game in progress.
func set_opponent(new_mode: String, new_level: int) -> void:
	desk.leave()
	var changed_mode := new_mode != mode
	if changed_mode or new_level != level:
		streak = 0
	mode = "two" if new_mode == "two" else "cpu"
	level = clampi(new_level, 0, AI.LEVELS - 1)
	if changed_mode:
		_clear_marks()
		note = ""
	persist()
	render()
	if _computer_turn() and not busy:
		_ai_turn()


func _computer_turn() -> bool:
	return mode != "two" and st["turn"] == 2 and not st["over"]


func _clear_marks() -> void:
	hint_col = -1
	if board != null:
		board.set_hint(-1)
		board.set_ghosts([])


func my_turn() -> bool:
	return not busy and not st["over"] and (mode == "two" or st["turn"] == 1)


func _undo_index() -> int:
	if busy:
		return -1
	for i in range(marks.size() - 1, -1, -1):
		if mode == "two" or R.rewind(st, marks[i])["turn"] == 1:
			return i
	return -1


func can_undo() -> bool:
	return _undo_index() >= 0


func undo() -> void:
	var i := _undo_index()
	if i < 0:
		return
	var was_over: bool = st["over"]
	var winner: int = st["winner"]
	var n: int = marks[i]
	marks = marks.slice(0, i)
	st = R.rewind(st, n)
	if was_over and winner > 0 and mode != "puzzle":
		streak = 0
		scores[winner - 1] = maxi(0, int(scores[winner - 1]) - 1)
		if str(counted.get("mode", mode)) == "cpu":
			var lv := clampi(int(counted.get("level", level)), 0, AI.LEVELS - 1)
			games_played = maxi(0, games_played - 1)
			if winner == 1:
				games_won = maxi(0, games_won - 1)
				level_wins[lv] = maxi(0, int(level_wins[lv]) - 1)
	sheets.close_sheets()
	_clear_marks()
	why_text = ""
	note = ""
	said = ""
	if coach_step == 2:
		coach_step = COACH.size()
	preview_col = (st["moves"] as Array).back() if not (st["moves"] as Array).is_empty() else 3
	Feedback.play("tap", self)
	persist()
	board.sync(st, false)
	board.show_line(false)
	render()


func _refuse(message: String, col: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if col >= 0 and col < board.buttons.size():
		motion.shake(board.marker, 8.0)
	render()


func set_preview(col: int) -> void:
	preview_col = clampi(col, 0, R.COLS - 1)
	board.set_marker(preview_col)


func tap_column(col: int) -> void:
	set_preview(col)
	board.set_ghosts([])
	if st["over"]:
		_refuse("Solved. Tap Next puzzle." if mode == "puzzle" else "Game over. Tap Play again.")
		return
	if not my_turn():
		_refuse("Wait for the computer.")
		return
	if not R.can_drop(st, col):
		_refuse("That column is full.", col)
		return
	if mode == "puzzle" and not desk.allows(col):
		return
	marks.append((st["moves"] as Array).size())
	st = R.drop(st, col)
	_clear_marks()
	why_text = ""
	note = ""
	said = ""
	coach_step = maxi(coach_step, 1 if (st["moves"] as Array).size() <= 2 else 2)
	_after_move(col, "place")


func _after_move(col: int, sound: String) -> void:
	preview_col = col
	board.marker_col = col
	Feedback.play(sound, self)
	persist()
	board.sync(st, true)
	if st["over"]:
		_end_game()
		return
	render()
	if _computer_turn():
		_ai_turn()


func _end_game() -> void:
	if mode == "puzzle":
		desk.finish()
		return
	var w: int = st["winner"]
	if w > 0:
		scores[w - 1] = int(scores[w - 1]) + 1
		counted = {"mode": mode, "level": level}
		if mode == "cpu":
			games_played += 1
			streak = maxi(streak, 0) + 1 if w == 1 else mini(streak, 0) - 1
			if w == 1:
				games_won += 1
				level_wins[level] = int(level_wins[level]) + 1
	coach_step = COACH.size()
	busy = false
	persist()
	board.show_line(true)
	render()
	_round_over()
	if instant or reduced_motion or not is_inside_tree():
		sheets.show_game_end.call_deferred()
	else:
		get_tree().create_timer(END_DELAY).timeout.connect(func() -> void:
			if st["over"] and sheet_layer.get_child_count() == 0:
				sheets.show_game_end())


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	_stop_thinking()
	busy = true
	render()
	if instant or not is_inside_tree():
		_ai_play(_ai_choice())
		return
	var id := think_id
	var began := Time.get_ticks_msec()
	var deep := mode == "cpu" and level == AI.EXPERT
	if deep:
		thinker = Thread.new()
		var board_now := R.copy(st)
		if thinker.start(func() -> int: return Deep.new().pick(board_now)) != OK:
			thinker = null
	while thinker != null and thinker.is_alive():
		await get_tree().process_frame
		if id != think_id:
			return
	var col := int(thinker.wait_to_finish()) if thinker != null else _ai_choice()
	thinker = null
	var rest := 0.0 if reduced_motion else AI_DELAY - (Time.get_ticks_msec() - began) / 1000.0
	if rest > 0.0:
		await get_tree().create_timer(rest).timeout
	if id == think_id:
		_ai_play(col)


## Drops a search or a waiting answer: a new game, an undo or a closed screen comes first.
func _stop_thinking() -> void:
	think_id += 1
	busy = false
	if thinker != null:
		thinker.wait_to_finish()
		thinker = null


func _exit_tree() -> void:
	_stop_thinking()


func _ai_choice() -> int:
	return Puzzles.defend(st, maxi(1, desk.left())) if mode == "puzzle" else AI.pick(st, level)


func _ai_play(col: int) -> void:
	busy = false
	if not is_inside_tree() or not _computer_turn() or not R.can_drop(st, col):
		render()
		return
	st = R.drop(st, col)
	last_ai_col = col
	said = "" if mode == "puzzle" else _said_text(col)
	_after_move(col, "place")


# ── between games ───────────────────────────────────────────────────────────
## After a few wins or losses in a row: the next level up or down, or -1.
func offered_level() -> int:
	if mode != "cpu" or absi(streak) < STEP_AFTER:
		return -1
	var at := AI.LEVEL_ORDER.find(level) + signi(streak)
	return AI.LEVEL_ORDER[at] if at >= 0 and at < AI.LEVELS else -1


## A finished game or a solved puzzle, whatever the result. The pause after it is the one place
## for the system review request; the bridge decides, and does nothing without its plugin.
func _round_over() -> void:
	review.record_completion(review.completions() + 1)
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


func at_rest() -> void:
	review.maybe_request_review(RELEASE, not st.is_empty() and st["over"] and not busy)


## Android's Back button: closes the open sheet, or steps back to the menu; with no sheet open
## the game saves and leaves. Godot's own quit is off in project.godot.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


# ── hint ────────────────────────────────────────────────────────────────────
func _advice() -> Dictionary:
	return desk.advice() if mode == "puzzle" else AI.hint(st)


func hint() -> void:
	if not my_turn():
		return
	var h := _advice()
	hint_col = h["col"]
	why_text = h["why"]
	note = ""
	said = ""
	board.set_hint(hint_col)
	board.set_ghosts([])
	set_preview(hint_col)
	if coach_step == 2:
		coach_step = COACH.size()
	Feedback.play("tap", self)
	persist()
	board.sync(st, false)
	render()


# ── render ──────────────────────────────────────────────────────────────────
## The computer's line, e.g. "Computer played the middle column." (translated as a whole).
func _said_text(col: int) -> String:
	return I18n.t("Computer played %s.") % R.phrase(col)


func status_text() -> String:
	if st["over"]:
		if st["winner"] == 0:
			return I18n.t("The board is full. It is a draw.")
		if mode == "two":
			return I18n.t("%s wins with four in a row.") % names[st["winner"] - 1] if names[st["winner"] - 1] != "" \
				else I18n.t("Player %d wins with four in a row.") % st["winner"]
		return I18n.t("You win with four in a row.") if st["winner"] == 1 else I18n.t("Computer wins with four in a row.")
	if busy:
		return I18n.t("Computer is thinking.")
	if note != "":
		return I18n.t(note)
	if coach_step < COACH.size() and mode != "puzzle":
		return I18n.t(COACH[coach_step])
	if said != "":
		return said
	if hint_col >= 0:
		return I18n.t("Try the lit column.")
	if mode == "puzzle":
		var k := desk.left()
		return I18n.t("Win on this move.") if k == 1 else I18n.t("Win in %d moves. Tap a column.") % k
	if mode == "two":
		return I18n.t("%s: tap a column.") % names[st["turn"] - 1] if names[st["turn"] - 1] != "" \
			else I18n.t("Player %d: tap a column.") % st["turn"]
	return I18n.t("Your turn: tap a column.")


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = I18n.t("Puzzle %d · Win in %d") % [desk.n, Puzzles.goal(desk.n)] if mode == "puzzle" \
		else I18n.t("Game %d · %s") % [number, I18n.t("Two players") if mode == "two" else I18n.t(AI.LEVEL_NAMES[level])]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not my_turn()
	hint_btn.visible = not st["over"]  # room for the main button beside Undo
	key_btn.visible = st["over"]
	key_btn.text = I18n.t("Next puzzle" if mode == "puzzle" else "Play again")
	key_btn.accessibility_name = key_btn.text
	for i in 2:
		var who := i + 1
		var active: bool = not st["over"] and st["turn"] == who
		if seat_active[i] != int(active):
			seat_active[i] = int(active)
			var edge := GOLD if active else Color(ON_PAGE, 0.22)
			seat_panels[i].add_theme_stylebox_override("panel", Look.box(SEAT, 14, edge, 3 if active else 1,
				Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(8, 6, 10, 6)))
		seat_names[i].text = seat_name(who)
		PageKit.fit_seat_name(seat_names[i])
		seat_counts[i].text = str(scores[i])
		seat_counts[i].visible = mode != "puzzle"
		seat_panels[i].accessibility_name = I18n.t("%s, %s disc, %d won%s") % [seat_name(who),
			I18n.t("solid") if who == 1 else I18n.t("ringed"), scores[i], I18n.t(", to move") if active else ""]
	board.marker_col = preview_col
	board.sync(st, false)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_hooks.gd ──────
func qa_reset(seed_no: int) -> void:
	QA.reset(self, seed_no)


func qa_play_moves(n: int) -> void:
	QA.play_moves(self, n)


func qa_mode(m: String) -> void:
	QA.mode(self, m)
