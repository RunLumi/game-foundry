extends Control
## Sixgate: flow, state and the play screen. Rules are in rules.gd, the computer in ai.gd,
## drawing in board.gd, sheets in sheets.gd, saved data in save.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Board = preload("res://scripts/board.gd")
const Chip = preload("res://scripts/chip.gd")
const Die = preload("res://scripts/die.gd")
const Card = preload("res://scripts/card.gd")
const Rolls = preload("res://scripts/rolls.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Fit = preload("res://scripts/fit.gd")

const RELEASE := 1  # raise with every store release (review request limit)
const SUBTITLE_MIN_HEIGHT := 760.0
const TAKE_BACK_BEAT := 0.9  # seconds a chosen move can still be taken back before a computer rolls
const AUTO_BEAT := 0.55  # seconds a single choice is shown before it plays itself
const MAX_TRAILS := 6
const HANDOVER := 0.6  # seconds after the turn passes from one person to another in which a die tap is ignored

var data: Dictionary = {}  # saved settings and records, see save.gd
var st: Dictionary = {}  # the current game, see rules.gd
var busy := ""  # "": a person acts. "wait": an automatic step waits for its beat. "show": a move is being shown.
var epoch := 0  # raised when the game is replaced or a move is taken back, so a waiting step is dropped
var pending: Callable = Callable()  # the automatic step that waits
var auto_steps := true  # tests switch this off to run the waiting steps one at a time with step()
var note := ""  # what just happened
var warn := ""
var hint_token := -1
var hint_why := ""
var trails: Array = []  # the moves since a person last rolled: {"side", "a", "b", "captured"}
var result_waiting := false  # the game ended while a sheet was open
var using_keys := false  # a keyboard or controller was used last, so focus should show
var why_text: String:
	get:
		return hint_why
var instant := false
var qa_seed := -1  # QA hooks fix the next game's dice
var clock: Callable = Time.get_ticks_msec  # milliseconds; tests replace it to drive HANDOVER
var handover_at := -1  # when the turn last passed from one person to another; -1 for none
var turn_seen := -1  # the person who had the turn last, also while a computer plays; -1 for none

var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var sheets: Sheets
var board: Board
var chips: Array = []
var scroll: ScrollContainer
var court: VBoxContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label
var title_label: Label
var quit_app: Callable  # replaced by tests, so no test really quits
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var die_btn: Die
var tray: HBoxContainer
var cards: Array = []
var rolls: Rolls  # the latest rolls, in the tray while there is nothing to choose


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	review.load_state()
	_adopt(Save.read())
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_resume()


## Takes over saved data (at launch, or from a restored backup) and shows its game.
func _adopt(d: Dictionary) -> void:
	data = d
	_new_epoch()
	result_waiting = false
	motion.reduced_motion = data["reduced_motion"]
	st = Save.game_of(data)
	var fresh := st.is_empty()
	if fresh:
		_fresh_game()
	_clear_marks()
	note = ""
	trails = []
	rebuild()
	if fresh:
		persist()  # its dice are fixed from now on: a restart does not deal new ones


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventJoypadButton:
		using_keys = true
	elif event is InputEventMouseButton or event is InputEventScreenTouch:
		using_keys = false


func _resume() -> void:
	if R.is_over(st):
		if data["counted"]:
			sheets.show_result.call_deferred()
		else:
			_finish()
	else:
		_continue()


func persist() -> void:
	data["game"] = {"cfg": R.config(st), "log": st["log"].duplicate()}
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	if not R.is_over(st):
		# The dice this game had to come may have been seen before the copy was brought back.
		st = R.rejump(st, int(randi()))
	persist()
	_resume()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The game carries on.
func rebuild() -> void:
	I18n.apply(data["lang"])
	hint_token = -1
	hint_why = ""
	warn = ""
	if note != "":
		note = Words.note(self, st["last"])  # said again in the new language
	pal = Palette.tokens(data["look"])
	# Dropping the board stops a move being shown, and with it the callback that ends it.
	var was_showing := busy == "show"
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_fit_page()
	render()
	if was_showing:
		_moved(epoch)


func _drop_children() -> void:
	if board != null:
		board.stop()
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls and those connections outlive them.
	var resized_signal := get_viewport().size_changed
	for conn in resized_signal.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if typeof(arg) != TYPE_OBJECT:
				continue
			if not is_instance_valid(arg) or (arg is Node and gone.any(func(g: Node) -> bool: return g == arg or g.is_ancestor_of(arg))):
				resized_signal.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()
	cards = []


func _fonts() -> void:
	f_title = Look.font("res://fonts/Piazzolla-Variable.ttf", 700, {"opsz": 30})
	f_num = Look.font("res://fonts/Piazzolla-Variable.ttf", 700, {"opsz": 14}, {"lnum": 1, "tnum": 1})
	# Sofia Sans lacks letters Vietnamese needs; a word must not come from two fonts.
	var ui := "res://fonts/%s.ttf" % ("Commissioner-Vietnamese" if TranslationServer.get_locale().begins_with("vi") else "SofiaSans-Variable")
	f_ui = Look.font(ui, 500)
	f_ui_bold = Look.font(ui, 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func ghost(text: String, spoken: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, 52)
	_dress(b, 14)
	return b


func _dress(b: Button, radius: int) -> void:
	var pad := Vector4(12, 6, 12, 6)
	var none := Color(0, 0, 0, 0)
	Look.dress(b, {"normal": Look.box(pal["panel"], radius, pal["soft"], 2, none, 0, Vector2.ZERO, pad),
		"hover": Look.box(pal["ground"], radius, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"pressed": Look.box(pal["leaf"], radius, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
		"disabled": Look.box(pal["ground"], radius, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(pal["ink"], radius), "ink": pal["ink"], "ink_disabled": Color(pal["soft"], 0.75)}, f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", pal["on_leaf"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_leaf"])


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = pal["ground"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, {"left": 6, "right": 6, "top": 8, "bottom": 10}[side])
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	_build_header()
	_build_chips()
	court = VBoxContainer.new()  # the board with its sentence right under it
	court.alignment = BoxContainer.ALIGNMENT_CENTER
	court.size_flags_vertical = Control.SIZE_EXPAND_FILL
	court.add_theme_constant_override("separation", 4)
	page.add_child(court)
	board = Board.new()
	board.setup(self)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.chosen.connect(choose)
	court.add_child(board)
	status = Look.label(court, "", f_ui_bold, 18, pal["ink"], HORIZONTAL_ALIGNMENT_CENTER)
	status.custom_minimum_size.y = 50
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.accessibility_live = AccessibilityServer.LIVE_POLITE
	status.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	# A line that starts with a Latin name still reads from the right in Arabic and Hebrew.
	status.text_direction = Control.TEXT_DIRECTION_RTL if is_layout_rtl() else Control.TEXT_DIRECTION_LTR
	_build_tray()
	_build_actions()
	scroll.resized.connect(_fit_page)
	# Larger text or a longer language changes the page's own height, not the window's.
	page.resized.connect(func() -> void: _fit_page.call_deferred())
	fx_layer = _layer(90)
	sheet_layer = _layer(100)


func _build_header() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -4)
	row.add_child(titles)
	title_label = Look.label(titles, "Sixgate", f_title, 28, pal["ink"])
	title_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_sub = Look.label(titles, "", f_ui, 16, pal["soft"], HORIZONTAL_ALIGNMENT_LEFT, false)
	title_sub.clip_text = true  # one line, whatever the language: its height never depends on its width
	title_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	help_btn = ghost("?", tr("Help"), 52)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for state in ["normal", "hover", "pressed"]:
		(help_btn.get_theme_stylebox(state) as StyleBoxFlat).set_corner_radius_all(26)
	_on(help_btn, func() -> void: sheets.open_help())
	row.add_child(help_btn)
	menu_btn = ghost(tr("Menu"), tr("Menu"), 76)
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_on(menu_btn, func() -> void: sheets.open_menu())
	row.add_child(menu_btn)


func _build_chips() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	page.add_child(row)
	chips.clear()
	for side in R.SIDES:
		if st["active"][side]:
			var c := Chip.new()
			c.setup(self, side)
			row.add_child(c)
			chips.append(c)


## The die, which never changes place, and beside it one large card for each choice or, with
## nothing to choose, the latest rolls.
func _build_tray() -> void:
	tray = HBoxContainer.new()
	tray.add_theme_constant_override("separation", 8)
	page.add_child(tray)
	die_btn = Die.new()
	die_btn.name = "Die"
	die_btn.pal = pal
	die_btn.pressed.connect(func() -> void:
		motion.press(die_btn)
		roll_die())
	tray.add_child(die_btn)
	rolls = Rolls.new()
	tray.add_child(rolls)


func _build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_btn = ghost(tr("Undo"), tr("Undo"), 60)
	undo_btn.accessibility_description = tr("Takes back your last move. The die stays the same.")
	_on(undo_btn, undo)
	hint_btn = ghost(tr("Hint"), tr("Hint"), 60)
	_on(hint_btn, hint)
	for b in [undo_btn, hint_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		row.add_child(b)


func _on(b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		motion.press(b)
		action.call())


func _layer(z: int) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	add_child(c)
	return c


func _resized() -> void:
	_fit_page()
	render()


func _fit_page() -> void:
	if scroll != null and margin != null:
		Fit.apply(self)
		margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)
		# After a shrink the scroll bar was judged against the old height and would keep its room.
		scroll.queue_sort.call_deferred()


# ── who is who ──────────────────────────────────────────────────────────────
func is_person(side: int) -> bool:
	return data["seats"][side] == "person"


func persons() -> int:
	return data["seats"].count("person")


## You, when one person plays; the mark of the side when several share the phone; the
## gardener's name for a computer.
func side_name(side: int) -> String:
	if not is_person(side):
		return Palette.NAMES[side]
	return tr("You") if persons() == 1 else tr(Palette.MARK_WORDS[side])


func my_turn() -> bool:
	return busy == "" and not R.is_over(st) and is_person(st["turn"])


func can_roll() -> bool:
	return my_turn() and st["die"] == 0


func can_choose() -> bool:
	return my_turn() and st["die"] > 0


## A game that someone (a person or a computer) has rolled in and that is not over: replacing it asks first.
func in_play() -> bool:
	if R.is_over(st):
		return false
	for s in R.SIDES:
		if st["counts"][s] != [0, 0, 0, 0, 0, 0]:
			return true
	return false


func pace() -> Dictionary:
	return Palette.PACE[data["speed"]]


func _clear_marks() -> void:
	warn = ""
	hint_token = -1
	hint_why = ""


func _new_epoch() -> void:
	epoch += 1
	pending = Callable()
	if board != null:
		board.stop()
	busy = ""
	handover_at = -1  # a new game, a restart or a move taken back starts without a handover
	turn_seen = -1


# ── starting a game ─────────────────────────────────────────────────────────
## A game from the current settings. Who starts moves on by one seat each game; the first
## game is started by the first person at the table.
func _fresh_game() -> void:
	data["game_no"] = int(data["game_no"]) + 1
	var seats: Array = data["seats"]
	var active: Array = seats.map(func(s: String) -> bool: return s != "off")
	var order: Array = []
	var from: int = seats.find("person")
	for i in R.SIDES:
		if active[(from + i) % R.SIDES]:
			order.append((from + i) % R.SIDES)
	var first: int = order[(int(data["game_no"]) - 1) % order.size()]
	var game_seed := qa_seed if qa_seed >= 0 else int(randi())
	st = R.new_game(game_seed, active, 2 if data["quick"] else 4, data["blocks"], data["head"], first)
	data["counted"] = false


func new_game(keep_menu: bool = false) -> void:
	var closing := not keep_menu and sheet_layer.get_child_count() > 0
	if closing:
		sheets.close_sheets()
	_new_epoch()
	result_waiting = false
	var seats_before := chips.map(func(c: Node) -> int: return c.side)
	_fresh_game()
	_clear_marks()
	note = ""
	trails = []
	Feedback.play("page", self)
	persist()
	var seats_now: Array = []
	for s in R.SIDES:
		if st["active"][s]:
			seats_now.append(s)
	if seats_now != seats_before:
		rebuild()  # other sides sit at the table: the chips change
	if closing:
		menu_btn.grab_focus(not using_keys)
	render()
	_continue()


## Changes who plays or a rule, and starts again. A game in play is not thrown away without
## asking. `refocus` is the menu control to show again if that question is kept; `keep_menu`
## leaves the menu open when no game is lost.
func set_up(changes: Dictionary, sure: bool = false, refocus: String = "", keep_menu: bool = false) -> void:
	if not changes.is_empty() and changes.keys().all(func(k: String) -> bool: return data[k] == changes[k]):
		sheets.close_and_return()  # already chosen: keep the game
		return
	if in_play() and not sure:
		sheets.confirm_restart(changes, refocus)
		return
	var lost := in_play()
	for k in changes:
		data[k] = changes[k]
	new_game(keep_menu and not lost)


# ── the turn ────────────────────────────────────────────────────────────────
## Decides what comes next: a person acts, or an automatic step waits for its beat.
func _continue() -> void:
	if R.is_over(st):
		_finish()
		return
	var side: int = st["turn"]
	# The turn passed from one person to another: a tap on the die that comes at once is not theirs (HANDOVER).
	if is_person(side) and turn_seen >= 0 and turn_seen != side:
		handover_at = clock.call()
	if is_person(side):
		turn_seen = side
	if is_person(side):
		if st["die"] > 0 and data["auto"] and R.choices(st).size() == 1:
			_wait(AUTO_BEAT, func() -> void: _play(R.choices(st)[0]))
		else:
			busy = ""
			render()
		return
	var beat: float = pace()["beat"]
	# A move a person chose can still be taken back for a moment before the computer rolls.
	if st["die"] == 0 and R.can_take_back(st) and is_person(st["last"]["side"]):
		beat = maxf(beat, TAKE_BACK_BEAT)
	_wait(beat, _bot_roll if st["die"] == 0 else _bot_move)


func _wait(seconds: float, next: Callable) -> void:
	busy = "wait"
	pending = next
	render()
	if instant or not is_inside_tree():
		if auto_steps:
			_run_pending(epoch)
		return
	get_tree().create_timer(maxf(seconds, 0.02)).timeout.connect(_run_pending.bind(epoch))


func _run_pending(mine: int) -> void:
	if mine != epoch or not pending.is_valid() or busy != "wait":
		return
	var next := pending
	pending = Callable()
	busy = ""
	next.call()


## Tests: runs the automatic step that waits. False when none does.
func step() -> bool:
	if not pending.is_valid():
		return false
	_run_pending(epoch)
	return true


## The die button. Every tap either rolls or says why not.
func roll_die() -> void:
	if R.is_over(st):
		sheets.show_result()
		return
	if not is_person(st["turn"]):
		_refuse(tr("Wait: %s is playing.") % side_name(st["turn"]))
		return
	if busy == "wait" and pending.is_valid():
		_run_pending(epoch)  # your single choice was about to play itself: it plays now
		return
	if busy != "":
		return  # your own move is being shown
	if st["die"] > 0:
		_refuse(tr("Already rolled. Move a token with a halo."))
		return
	if not instant and handover_at >= 0 and float(clock.call() - handover_at) < HANDOVER * 1000.0:
		return  # the other person's double tap: ignored, with no sound and no change
	trails = []
	_roll()


func _roll() -> void:
	var side: int = st["turn"]
	var next := R.roll(st)
	if next == st:
		return
	st = next
	_clear_marks()
	var last: Dictionary = st["last"]
	note = Words.note(self, last)
	if is_person(side):
		Words.mark_coach(self, "roll")
	die_btn.show_value(last["die"], not instant and not motion.reduced_motion)
	Feedback.play("error" if last["kind"] == "forfeit" else ("chime" if last["die"] == 6 else "tap"), self)
	persist()
	render()
	_continue()


func _bot_roll() -> void:
	_roll()


## Seeded by the game and its steps, never by the dice: the same position gets the same answer.
func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([data["game_no"], st["log"].size(), st["pos"]])
	return rng


func _bot_move() -> void:
	var t := AI.choose(st, data["seats"][st["turn"]], _rng())
	if t < 0:
		_continue()
		return
	_play(t)


## A tap on a token or on its card.
func choose(token: int) -> void:
	if can_choose() and token in R.legal(st):
		Words.mark_coach(self, "move")
		_play(token)


func _play(token: int) -> void:
	var side: int = st["turn"]
	var next := R.move(st, token)
	if next == st:
		busy = ""
		render()
		return
	st = next
	var last: Dictionary = st["last"]
	_clear_marks()
	note = Words.note(self, last)
	if is_person(side) and last["from"] == R.YARD:
		Words.mark_coach(self, "gate")
	if not is_person(side) or persons() > 1:
		trails.append({"side": side, "a": Board.place(side, last["from"], token), "b": Board.place(side, last["to"], token), "captured": not last["captured"].is_empty()})
		if trails.size() > MAX_TRAILS:
			trails.pop_front()
	Feedback.play("solve" if last["what"] == "home" else ("chime" if not last["captured"].is_empty() else "place"), self)
	persist()
	busy = "show"
	render()
	board.play_move(last, pace()["hop"], _moved.bind(epoch))


func _moved(mine: int) -> void:
	if mine != epoch:
		return
	busy = ""
	_continue()


func _refuse(why: String) -> void:
	warn = why
	Feedback.play("error", self)
	render()


## Your last move, while no die has been rolled since and there was a real choice.
func can_undo() -> bool:
	return R.can_take_back(st) and is_person(st["last"]["side"])


## Takes the move back. The die it was made with stays as it was.
func undo() -> void:
	if not can_undo():
		return
	_new_epoch()
	st = R.take_back(st)
	turn_seen = st["turn"]  # the next move may hand the phone on again
	_clear_marks()
	note = ""
	if not trails.is_empty() and persons() > 1:
		trails.pop_back()
	persist()
	render()


func hint() -> void:
	if not can_choose():
		return
	var h := AI.hint(st)
	if h["token"] < 0:
		return
	warn = ""
	hint_token = h["token"]
	hint_why = Words.hint_why(self, h["kind"])
	render()


# ── the end ─────────────────────────────────────────────────────────────────
func _finish() -> void:
	busy = ""
	pending = Callable()
	warn = ""
	hint_token = -1
	if not data["counted"]:
		data["counted"] = true
		data["finished"] = int(data["finished"]) + 1
		data["coach"] = Palette.COACH_DONE
		var r: Dictionary = data["records"].duplicate()
		if persons() == 1:
			r["solo_played"] += 1
			r["solo_won"] += 1 if is_person(R.winner(st)) else 0
		else:
			r["shared_played"] += 1
		data["records"] = r
		review.record_completion(data["finished"])
	persist()
	render()
	if instant or motion.reduced_motion:
		_show_result.call_deferred(epoch)
	else:  # let the last step be seen before the sheet covers it
		get_tree().create_timer(1.1).timeout.connect(_show_result.bind(epoch))


## A sheet someone is reading is not replaced; the result waits until it closes.
func _show_result(mine: int) -> void:
	if mine != epoch or not is_inside_tree():
		return
	result_waiting = sheet_layer.get_child_count() > 0
	if not result_waiting:
		sheets.show_result()


## The result sheet was closed and nothing is happening: the one pause where the system
## review request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, R.is_over(st) and busy == "")


# ── render ──────────────────────────────────────────────────────────────────
func result_text() -> String:
	return Words.result(self)


func reason_text() -> String:
	return Words.reason(self)


func status_text() -> String:
	return Words.status(self)


func render() -> void:
	if board == null or status == null or not is_inside_tree():
		return
	title_sub.text = tr("Ludo")
	status.text = status_text()
	# The line under the name is the first thing to go on a short screen or with Larger text.
	title_sub.visible = get_viewport_rect().size.y >= SUBTITLE_MIN_HEIGHT and not Display.large_text
	for c in chips:
		c.refresh()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not can_choose()
	_render_tray()
	board.refresh()
	status.accessibility_description = board.description()


func _render_tray() -> void:
	var over := R.is_over(st)
	var last: Dictionary = st["last"]
	if st["rolls"] == 0:
		die_btn.show_value(0, false)
	elif die_btn.value != int(last["die"]):
		die_btn.show_value(last["die"], false)
	die_btn.ready_to_roll = can_roll()
	die_btn.edge = Board.side_colour(pal, st["turn"]) if not over else pal["guide"]
	if over:
		die_btn.accessibility_name = tr("The game is over. Show the result.")
	elif can_roll():
		die_btn.accessibility_name = tr("Roll the die")
	elif st["die"] > 0:
		die_btn.accessibility_name = tr("The die shows %d.") % st["die"]
	else:
		die_btn.accessibility_name = tr("The die. %s is playing.") % side_name(st["turn"])
	die_btn.queue_redraw()
	rolls.show_game(st, pal, side_name)
	var want: Array = R.choices(st) if can_choose() else []
	var have: Array = cards.map(func(c: Card) -> int: return c.token)
	if want != have or cards.any(func(c: Card) -> bool: return c.side != st["turn"]):
		var focus_at := -1
		for i in cards.size():
			if cards[i].has_focus():
				focus_at = i
		for c in cards:
			tray.remove_child(c)
			c.queue_free()
		cards = []
		for t in want:
			var c := Card.new()
			c.name = "Move_%d" % t
			c.token = t
			c.side = st["turn"]
			c.pal = pal
			_dress(c, 14)
			c.pressed.connect(func() -> void:
				motion.press(c)
				choose(t))
			c.pointed.connect(func(on: bool) -> void: board.point_at(t if on else -1))
			tray.add_child(c)
			cards.append(c)
		rolls.visible = cards.is_empty()
		if focus_at >= 0 and not cards.is_empty():
			cards[mini(focus_at, cards.size() - 1)].grab_focus(not using_keys)
	for c in cards:
		var pv := R.preview(st, c.token)
		c.kind = pv["kind"]
		c.steps = int(pv["to"]) - maxi(int(pv["from"]), 0)
		c.hinted = hint_token >= 0 and st["pos"][st["turn"]][hint_token] == pv["from"]
		c.tag = cards.find(c) + 1 if cards.size() > 1 else 0
		c.font = f_num
		c.accessibility_name = ("%d. " % c.tag if c.tag > 0 else "") + "%s: %s" % [board.place_words(st["turn"], pv["from"]), board.kind_words(pv["kind"])]
		c.custom_minimum_size.y = die_btn.custom_minimum_size.y
		c.queue_redraw()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top first, then saves and leaves.
			if is_node_ready() and not sheets.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and Nudges.available():
				nudges.offer(st, data["seats"], Palette.NAMES, ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
