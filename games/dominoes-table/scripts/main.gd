extends Control
## Dominoes Table: flow, state and persistence. Rules live in rules.gd, the computer in
## ai.gd, the tiles in board.gd and domino_tile.gd, the sheets in sheets.gd. Identity: slate
## green table, ivory tiles, ochre accent. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Tile = preload("res://scripts/domino_tile.gd")
const I18n = preload("res://scripts/i18n.gd")
const PageKit = preload("res://scripts/page_kit.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const TrainGame = preload("res://scripts/train_game.gd")
const Stage = preload("res://scripts/qa_stage.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Rises with every store build; the review request is allowed once per release.
const RELEASE := 4
## The four games on the table. The first three share the double-six set and `st`; Mexican
## Train keeps its own state in `train`.
const GAMES := ["draw", "block", "fives", "train"]

const TABLE := Color("#1F3A33")
const TABLE_DEEP := Color("#14261F")
const SLOT := Color("#2B4B42")
const SLOT_EDGE := Color("#8FB3A5")
const ON_TABLE := Color("#F4EBD3")
const IVORY := Color("#F6EDD6")
const THICK := Color("#BDB08C")
const INK := Color("#1B1F1D")
const GOLD := Color("#C9892B")
const GOLD_EDGE := Color("#6B4410")
const GOLD_TEXT := Color("#E3AA4C")
const TILE_BACK := Color("#10201B")

const SAVE := "user://dominoes_v1.json"
const COACH := [
	"Tap any tile to lead.",
	"Match a number at either end.",
	"No match? Draw from the boneyard.",
]
const AI_DELAY := 0.8
const OPP_LEVELS := ["relaxed", "sharp"]

var round_no := 1
var mode := "draw"
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel := -1
var hint_tile := -1
var hint_kind := ""
var last_t := -1
var why_text := ""
var note := ""
var warn := ""
var coach_step := 0
var undo_stack: Array = []
const UNDO_LIMIT := 60
var busy := false
var reduced_motion := false
var instant := false
var games_played := 0
var games_won := 0
var rounds_played := 0
var rounds_won := 0
var opp_level := "relaxed"
## "" follows the device language; otherwise a locale from I18n.LANGS.
var lang := ""
var pending: Variant = null
## All Fives: write the points on the tiles and ends that score.
var show_points := true
## Rounds left behind when you changed the game: mode -> {"state", "scores", "round_no"}.
var parked: Dictionary = {}
var train: TrainGame
var review := ReviewBridge.new()
var _ai_run := 0

var f_title: Font
var f_num: Font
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
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	train = TrainGame.new(self)
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var on_train := is_train()
	if not (pending is Dictionary and _restore(pending)):
		mode = "draw" if on_train else mode
		start_round(round_no)
	pending = null
	if on_train:
		mode = "train"
		train.open()
		_layout()
		return
	_layout()
	if st["phase"] == "over":
		sheets.show_round_end.call_deferred()
	elif st["turn"] == 1:
		_ai_turn()


## Back on Android: a sheet closes first (the language list returns to the menu); with no
## sheet open the game saves and leaves. Godot's own quit is off in project.godot.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func is_train() -> bool:
	return mode == "train"


func _fonts() -> void:
	f_title = Look.font("res://fonts/SourceSerif4-Variable.ttf", 700, {"opsz": 36})
	f_num = Look.font("res://fonts/SourceSerif4-Variable.ttf", 700, {"opsz": 24}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Lato-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/Lato-Bold.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	look = {
		"ivory": IVORY, "thick": THICK, "ink": INK, "back": TILE_BACK, "back_ink": GOLD, "gold": GOLD,
		"edge": Color(0, 0, 0, 0.35), "stud": Color("#8A5A12"), "on_table": ON_TABLE,
		"veil": Color(0.08, 0.13, 0.11, 0.32), "font": f_num,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	round_no = SaveFile.int_or(s.get("round_no"), 1, 999999, 1)
	scores = _scores_of(s.get("scores"))
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if SaveFile.is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	mode = str(s.get("mode", "draw")) if str(s.get("mode", "draw")) in GAMES else "draw"
	show_points = s.get("show_points", true) != false
	train.restore(s.get("train"))
	parked = {}
	var rest: Variant = s.get("parked")
	if rest is Dictionary:
		for m in rest:
			if m in R.MODES and rest[m] is Dictionary and R.valid(rest[m].get("state")) and str(rest[m]["state"]["mode"]) == m:
				parked[m] = {"state": R.normalised(rest[m]["state"]), "scores": _scores_of(rest[m].get("scores"))}
	games_played = SaveFile.int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = SaveFile.int_or(s.get("games_won"), 0, games_played, 0)
	rounds_played = SaveFile.int_or(s.get("rounds_played"), 0, 1000000, 0)
	rounds_won = SaveFile.int_or(s.get("rounds_won"), 0, rounds_played, 0)
	opp_level = str(s.get("opp_level", "relaxed")) if str(s.get("opp_level", "relaxed")) in OPP_LEVELS else "relaxed"
	var l := str(s.get("lang", ""))
	lang = l if I18n.is_known(l) else ""
	pending = s.get("game")


func _scores_of(v: Variant) -> Array:
	return [SaveFile.int_or(v[0], 0, 999, 0), SaveFile.int_or(v[1], 0, 999, 0)] if v is Array and v.size() == 2 else [0, 0]


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	mode = st["mode"]
	round_no = int(st["number"]) if int(st["number"]) >= 1 else round_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	while undo_stack.size() > UNDO_LIMIT:
		undo_stack.pop_front()
	if st["turn"] != 0 or st["phase"] == "over":
		undo_stack.clear()
	_clear_marks()
	note = ""
	warn = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"round_no": round_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"mode": mode, "games_played": games_played, "games_won": games_won,
		"rounds_played": rounds_played, "rounds_won": rounds_won, "opp_level": opp_level, "lang": lang,
		"show_points": show_points, "game": snapshot(), "parked": parked, "train": train.to_dict()})


func save_data(v: Dictionary) -> bool:
	return SaveFile.write(SAVE, v)


func read_data() -> Dictionary:
	return SaveFile.read(SAVE)


# ── language ────────────────────────────────────────────────────────────────
## Switches the game's language ("" follows the device), saves it and rebuilds the screen
## in place; the round in progress is kept. Reopens the menu so the player sees the change.
func set_language(code: String) -> void:
	lang = code if I18n.is_known(code) else ""
	persist()
	I18n.apply(lang)
	note = ""
	warn = ""
	why_text = ""
	PageKit.clear(self)
	_fonts()
	train.note = ""
	train.warn = ""
	train.why = ""
	board = Board.new(self)
	sheets = Sheets.new(self)
	_build()
	Display.apply(self)
	_layout()
	render()
	sheets.open_menu("language")


# ── build ───────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = TABLE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(TABLE_DEEP, 0.12, 128, 41))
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
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	var title := Look.label(titles, "Dominoes Table", f_title, 24, ON_TABLE, HORIZONTAL_ALIGNMENT_LEFT, true)
	title.accessibility_name = "Dominoes Table"  # the name stays in English, as on the store
	title_sub = Look.label(titles, "", f_ui, 16, ON_TABLE.darkened(0.06), HORIZONTAL_ALIGNMENT_LEFT, true)
	help_btn = PageKit.ghost(self, "?", tr("Help"), 48)
	help_btn.add_theme_font_override("font", f_title)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = PageKit.ghost(self, tr("Menu"), tr("Open menu"), 76)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 400)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(board.snap_place)
	train.board = TrainGame.TrainBoard.new(self, train)
	train.board.root = Control.new()
	train.board.root.custom_minimum_size = Vector2(0, 400)
	train.board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	train.board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(train.board.root)
	train.board.build()
	train.board.root.resized.connect(train.board.place_all)
	status = Look.label(page, "", f_ui_bold, 18, ON_TABLE, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.custom_minimum_size.y = 30
	status.accessibility_name = tr("Status")
	var actions := HFlowContainer.new()
	actions.add_theme_constant_override("h_separation", 8)
	actions.add_theme_constant_override("v_separation", 8)
	actions.alignment = FlowContainer.ALIGNMENT_CENTER
	page.add_child(actions)
	undo_btn = PageKit.ghost(self, tr("Undo"), tr("Undo"), 68)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = PageKit.ghost(self, tr("Hint"), tr("Hint"), 68)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = PageKit.key(self, tr("Draw"), tr("Draw"), 116)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
	scroll.resized.connect(_fit_page)
	fx_layer = PageKit.layer(self)
	fx_layer.z_index = 90
	sheet_layer = PageKit.layer(self)
	sheet_layer.z_index = 100


func _layout() -> void:
	_fit_page()
	render()


func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


func _clear_marks() -> void:
	sel = -1
	hint_tile = -1
	hint_kind = ""


# ── flow ────────────────────────────────────────────────────────────────────
func start_round(n: int) -> void:
	sheets.close_sheets()
	round_no = clampi(n, 1, 999999)
	mode = mode if mode in R.MODES else str(st.get("mode", "draw"))
	st = R.deal(round_no, mode)
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	warn = ""
	last_t = -1
	busy = false
	_ai_run += 1
	persist()
	render()
	if st["turn"] == 1 and is_inside_tree():
		_ai_turn()


func new_game() -> void:
	sheets.close_sheets()
	if is_train():
		train.new_game()
		return
	scores = [0, 0]
	start_round(round_no + 1)


## Changes the game. The round you leave stays as it is and waits for you.
func set_mode(m: String) -> void:
	if not m in GAMES or m == mode:
		return
	sheets.close_sheets()
	_ai_run += 1
	busy = false
	train.leave()
	undo_stack.clear()
	train.undo_stack.clear()
	if m == "train":
		mode = m
		train.open()
		return
	mode = m
	if str(st["mode"]) != m:
		parked[st["mode"]] = {"state": st, "scores": scores}
		if parked.has(m):
			st = parked[m]["state"]
			scores = parked[m]["scores"]
			round_no = int(st["number"])
			parked.erase(m)
		else:
			scores = [0, 0]
			start_round(1)
			return
	_clear_marks()
	last_t = -1
	note = ""
	warn = ""
	why_text = ""
	persist()
	render()
	if st["turn"] == 1 and st["phase"] == "play":
		_ai_turn()


func next_round() -> void:
	if R.match_winner(scores, mode) >= 0:
		new_game()
	else:
		start_round(round_no + 1)


func my_turn() -> bool:
	return not busy and st["turn"] == 0 and st["phase"] == "play"


func can_draw_now() -> bool:
	return my_turn() and R.can_draw(st, 0)


func can_pass_now() -> bool:
	return my_turn() and R.can_pass(st, 0)


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func selected_places() -> Array:
	if sel >= 0 and my_turn() and sel in st["hands"][0]:
		return R.places(st, sel)
	return []


func _refuse(message: String, t: int = -1) -> void:
	warn = message
	Feedback.play("error", self)
	if t >= 0 and board.tiles.has(t):
		motion.shake(board.tile(t))
	render()


## Snapshot the turn before a play, pass or draw; the oldest snapshot goes once the cap is reached.
func _push_undo() -> void:
	undo_stack.append(R.copy(st))
	while undo_stack.size() > UNDO_LIMIT:
		undo_stack.pop_front()


func undo() -> void:
	if is_train():
		train.undo()
		return
	if not can_undo():
		return
	st = undo_stack.pop_back()
	_clear_marks()
	last_t = -1
	note = ""
	warn = ""
	Feedback.play("tap", self)
	persist()
	render()


func tap_boneyard() -> void:
	if busy or st["phase"] == "over" or st["mode"] == "block":
		return
	if not R.can_draw(st, 0):
		if st["turn"] != 0:
			_refuse(tr("Wait for your turn."))
		elif st["chain"].is_empty():
			_refuse(tr("Lead with one of your tiles."))
		else:
			_refuse(tr("You have a tile to play."))
		motion.shake(board.yard)
		return
	_push_undo()
	var before: Array = (st["hands"][0] as Array).duplicate()
	st = R.draw(st, 0)
	for t in st["hands"][0]:
		if not t in before:
			board.spawn[t] = board.yard_anchor
	_clear_marks()
	note = ""
	warn = ""
	coach_step = COACH.size()
	Feedback.play("place", self)
	persist()
	render()


func tap_tile(t: int) -> void:
	if busy or st["phase"] == "over" or not t in st["hands"][0]:
		return
	hint_tile = -1
	hint_kind = ""
	if st["turn"] != 0:
		_refuse(tr("Wait for your turn."), t)
		return
	var places := R.places(st, t)
	if places.is_empty():
		var e := R.ends(st)
		var several := R.arms_open(st)
		if R.can_draw(st, 0):
			_refuse(tr("Nothing fits. Draw a tile."), t)
		elif R.can_pass(st, 0):
			_refuse(tr("Nothing fits. Pass."), t)
		elif several:
			_refuse(tr("That tile fits no open end."), t)
		elif e["l"] == e["r"]:
			_refuse(tr("Needs a %d.") % e["l"], t)
		else:
			_refuse(tr("Needs a %d or a %d.") % [e["l"], e["r"]], t)
		sel = -1
		return
	if places.size() == 1:
		_play(t, places[0])
		return
	sel = -1 if sel == t else t
	warn = ""
	Feedback.play("tap", self)
	render()
	if sel >= 0:
		motion.pop(board.tile(t), 0.6)


func tap_end(side: String) -> void:
	if sel >= 0 and my_turn() and side in R.places(st, sel):
		_play(sel, side)


func _play(t: int, end: String) -> void:
	_push_undo()
	var before: int = R.pts(st)[0]
	st = R.play(st, 0, t, end)
	last_t = t
	_clear_marks()
	note = ""
	warn = ""
	coach_step = mini(coach_step + 1, COACH.size())
	_say_points(0, before)
	Feedback.play("place", self)
	if st["phase"] == "over":
		render()
		_end_round()
	else:
		persist()
		render()
		if board.tiles.has(t):
			motion.pop(board.tile(t), 0.5)
		_ai_turn()


## All Fives: the status line says what a play has just scored.
func _say_points(who: int, before: int) -> void:
	var got: int = R.pts(st)[who] - before
	if got > 0:
		note = (tr("You score %d.") if who == 0 else tr("Computer scores %d.")) % got


## Your score and the computer's as shown: the game so far and, in All Fives, this round's points.
func shown_scores() -> Array:
	if st["phase"] == "over":
		return scores
	var p := R.pts(st)
	return [int(scores[0]) + p[0], int(scores[1]) + p[1]]


func pass_turn() -> void:
	if not can_pass_now():
		return
	_push_undo()
	st = R.pass_turn(st, 0)
	_clear_marks()
	note = tr("You passed.")
	warn = ""
	Feedback.play("tap", self)
	if st["phase"] == "over":
		_end_round()
	else:
		persist()
		render()
		_ai_turn()


func _on_key() -> void:
	if is_train():
		if train.st["phase"] == "over":
			_pause_for_review()
		train.on_key()
		return
	if st["phase"] == "over":
		_pause_for_review()
	if st["phase"] == "over":
		next_round()
	elif can_draw_now():
		tap_boneyard()
	elif can_pass_now():
		pass_turn()


## Going on after a finished, saved round is the natural pause: the bridge decides whether the
## system's review request may show now (three days of play first, once a release, 120 days apart).
func _pause_for_review() -> void:
	review.maybe_request_review(RELEASE, not busy)


## Counts a finished round, and the game when it was the last round.
func count_round(won: bool, game_over: bool, game_won: bool) -> void:
	rounds_played += 1
	if won:
		rounds_won += 1
	if game_over:
		games_played += 1
		if game_won:
			games_won += 1
	review.record_completion(maxi(rounds_played, review.completions() + 1))


func _end_round() -> void:
	# A finished round is final: undo never crosses it, because its score is already added.
	undo_stack.clear()
	var res: Dictionary = st["result"]
	scores = R.add_score(R.add_score(R.add_score(scores, {"winner": 0, "points": R.pts(st)[0]}), {"winner": 1, "points": R.pts(st)[1]}), res)
	var mw := R.match_winner(scores, mode)
	count_round(int(res.get("winner", -1)) == 0, mw >= 0, mw == 0)
	busy = false
	persist()
	render()
	sheets.show_round_end.call_deferred()


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	_ai_run += 1
	render()
	if instant or reduced_motion or not is_inside_tree():
		_ai_play(_ai_run)
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play.bind(_ai_run))


func _ai_play(run: int) -> void:
	if run != _ai_run:
		return  # the round it belonged to is no longer on the table
	if not is_inside_tree() or st["turn"] != 1 or st["phase"] != "play":
		busy = false
		render()
		return
	var drew := 0
	while R.can_draw(st, 1):
		st = R.draw(st, 1)
		drew += 1
	var p: Dictionary = AI.choose_sharp(st, 1) if opp_level == "sharp" else AI.choose(st, 1)
	if p.is_empty():
		st = R.pass_turn(st, 1)
		note = tr("Computer drew %d, then passed.") % drew if drew > 0 else tr("Computer passed.")
	else:
		var t: int = p["tile"]
		var before: int = R.pts(st)[1]
		st = R.play(st, 1, t, p["end"])
		last_t = t
		board.spawn[t] = board.opp_anchor
		note = tr("Computer drew %d, played %s.") % [drew, R.name_of(t)] if drew > 0 else tr("Computer played %s.") % R.name_of(t)
		_say_points(1, before)
	busy = false
	Feedback.play("place", self)
	if st["phase"] == "over":
		_end_round()
		return
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if is_train():
		train.hint()
		return
	if not my_turn():
		return
	sel = -1
	var h := AI.hint(st, 0)
	hint_kind = h["kind"]
	hint_tile = h["tile"] if h["kind"] == "play" else -1
	why_text = h["why"]
	warn = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if st["phase"] == "over":
		return sheets.result_line(st["result"])
	if busy:
		return tr("Computer is thinking.")
	if warn != "":
		return warn
	if sel >= 0:
		return tr("Tap a lit end.")
	if can_draw_now():
		return tr("No match. Draw a tile.")
	if can_pass_now():
		return tr("No tile fits. Pass.")
	if coach_step < COACH.size():
		return tr(COACH[coach_step])
	if note != "":
		return note
	if hint_tile >= 0:
		return tr("Try the lit tile.")
	if st["chain"].is_empty():
		return tr("Your lead: tap any tile.")
	return tr("Your turn: play a raised tile.")


func mode_name(m: String = "") -> String:
	return tr({"draw": "mode|Draw", "block": "mode|Block", "fives": "All Fives", "train": "Mexican Train"}[m if m != "" else str(st["mode"])])


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	var on := is_train()
	board.root.visible = not on
	train.board.root.visible = on
	if on and train.st.is_empty():
		return
	title_sub.text = train.subtitle() if on else tr("Round %d · %s · to %d") % [round_no, mode_name(), R.target(st["mode"])]
	status.text = train.status_text() if on else status_text()
	undo_btn.disabled = not (train.can_undo() if on else can_undo())
	hint_btn.disabled = not (train.my_turn() if on else my_turn())
	var over: bool = (train.st if on else st)["phase"] == "over"
	var draws: bool = train.can_draw_now() if on else can_draw_now()
	key_btn.visible = over or draws or (train.can_pass_now() if on else can_pass_now())
	if over:
		var done: bool = train.last_round() if on else R.match_winner(scores, st["mode"]) >= 0
		key_btn.text = tr("New game") if done else tr("Next round")
	else:
		key_btn.text = tr("Draw") if draws else tr("Pass")
	key_btn.accessibility_name = key_btn.text
	if on:
		train.board.place_all()
	else:
		board.place_all()


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ───────
func qa_reset(seed_no: int) -> void:
	Stage.reset(self, seed_no)


func qa_play_moves(n: int) -> void:
	Stage.play_moves(self, n)


func _qa_table(links: Array, mine: Array, theirs: Array, game_mode: String) -> void:
	Stage.table(self, links, mine, theirs, game_mode)


func qa_mode(m: String) -> void:
	Stage.show_mode(self, m)
