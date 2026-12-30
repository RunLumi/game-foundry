extends Control
## Pyramid Table: flow, state and persistence. Rules live in rules.gd, the cards and
## slots in board.gd, sheets in sheets.gd. Identity: indigo felt, ivory cards, saffron.
## See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Daily = preload("res://scripts/daily.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
const Milestones = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")
const PairCard = preload("res://scripts/pair_card.gd")

const FELT := Color("#1D2455")
const FELT_DEEP := Color("#121738")
const SLOT := Color("#2A3472")
const SLOT_EDGE := Color("#9AA6E6")
const ON_FELT := Color("#EEF0FB")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const SAFFRON := Color("#F5A524")
const SAFFRON_EDGE := Color("#7A4E06")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#4B3F9E")
const CARD_BACK_INK := Color("#D9D2FA")

const SAVE := "user://pyramid_v1.json"
const UNDO_DEPTH := 150
const MAX_DEAL := 999999
## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 3
const REST_S := 1.5  # the pause after a finished deal before the review request may show
## Deals the QA captures use: both are won by the built-in solver in a few milliseconds.
const QA_DEAL := 9
## English source lines; every one is shown through I18n.t(). Keep each a whole sentence.
const COACH := [
	"Tap two free cards that add up to 13.",
	"A king is 13. Tap it alone.",
	"No pair? Tap the stock for a card.",
]
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const RANK_WORD := ["ace", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "jack", "queen", "king"]
## What the last hint said, kept as a code so that a language change can say it again.
enum Why { NONE, SURE, GUESS, NO_MOVES, LOST_BACK, LOST, UNSURE_BACK }

var deal_no := 1
var st: Dictionary = {}
var start_st: Dictionary = {}
var moves := 0
var sel := -1  # location of the selected card, or -1
var hint_move: Dictionary = {}
var hint_sure := true  # false when the hint is only the best-looking move
var hint_line: Array = []  # winning moves from the last sure hint; the first one is the hint
var hint_line_key := ""  # R.key of the position hint_line[0] is played from
var advisor := Advisor.new()
var advice_key := ""  # R.key of the position the advisor was asked about
var hint_asked := false  # the player asked (a hint); false when the game looks for the way back
var why := Why.NONE
var why_move: Dictionary = {}  # the last hinted move
var lang := ""  # the chosen language; "" follows the device
var note := ""
var coach_step := 0
var undo_stack: Array = []
var done := false
var reduced_motion := false
var four_colour := false
var winnable_only := true  # new and next deals come from Winnable.DEALS
var show_pairs := true  # mark the free cards that make 13 with the selected card
var instant := false
var games_played := 0
var games_won := 0
var best_moves := 0
var recorded := false
var pending: Variant = null
var round_counted := false  # this deal already counts as a finished round for the review pause
var review := ReviewBridge.new()
var daily_day := -1  # day index when the deal on the table is a daily deal, else -1
var daily_cleared: Array = []  # day indices of cleared daily deals (see daily.gd)
var home_deal := 1  # the numbered deal the player returns to after a daily deal
var home_game: Dictionary = {}  # that deal's saved position while a daily deal is open
var today_override := -1  # tests and captures set the day
var last_seal := 0  # mark won by the latest win this session (0 = none); never saved

var f_title: Font
var f_mark: Font  # the name and the "?": Latin only, so no other script can change their height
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
var faces: Dictionary = {}
var title: Label
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var key_btn: Button


func _ready() -> void:
	motion.owner = self
	_load()
	review.load_state()
	advisor.answered.connect(_on_answer)
	# Language is applied before any control is built. Every string is translated explicitly
	# (I18n.t), so the scene itself must not translate text a second time.
	I18n.apply(lang)
	_fonts()
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	motion.reduced_motion = reduced_motion
	_construct()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		pass
	else:
		new_deal(deal_no)
	pending = null
	_layout()
	if stuck():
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
	f_title = Look.font("res://fonts/Fraunces-Variable.ttf", 700, {}, {"lnum": 1})
	f_mark = Look.font("res://fonts/Fraunces-Variable.ttf", 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/Fraunces-Variable.ttf", 800, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	_font_fallbacks()
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": CARD_BACK_INK, "edge": Color(0, 0, 0, 0.3), "select": SAFFRON,
		"font": f_num, "radius": 6, "four_color": four_colour,
	}


## Fallbacks for the current language (and, for the language list, every language's own name). A
## language this device cannot draw is shown in English rather than as blanks. Titles and
## numbers (Fraunces, Latin only) ask the bold text font first.
func _font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_ui, f_ui_bold], with_names):
		TranslationServer.set_locale("en")
		I18n.attach_fallbacks([f_ui, f_ui_bold], with_names)
	var bold := Look.font("res://fonts/Nunito-Variable.ttf", 800)
	var chain: Array[Font] = [bold]
	chain.append_array(f_ui_bold.fallbacks)
	f_title.fallbacks = chain
	f_num.fallbacks = chain


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	# A fresh install starts on the first winnable deal; a saved game keeps its own deal.
	deal_no = _int_or(s.get("deal_no"), 1, MAX_DEAL, Winnable.DEALS[0] if s.is_empty() else 1)
	winnable_only = s.get("winnable_only", true) != false
	show_pairs = s.get("show_pairs", true) != false
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if _is_num(c) else COACH.size()
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	best_moves = _int_or(s.get("best_moves"), 0, 100000, 0)
	recorded = s.get("recorded", false) == true
	lang = I18n.saved(s.get("lang"))
	home_deal = _int_or(s.get("home_deal"), 1, MAX_DEAL, deal_no)
	var parked: Variant = s.get("home_game")
	home_game = parked if parked is Dictionary else {}
	var days: Variant = s.get("daily_cleared")
	if days is Array:
		for d in days:
			if _is_num(d):
				daily_cleared = Daily.mark(daily_cleared, int(d))
	pending = s.get("game")


func snapshot() -> Dictionary:
	var hist: Array = []
	for h in undo_stack.slice(maxi(0, undo_stack.size() - 40)):
		hist.append(h)
	return {"deal": deal_no, "state": st, "moves": moves, "done": done, "undo": hist, "daily": daily_day}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")) or not _is_num(g.get("deal")) or not _is_num(g.get("moves")):
		return false
	deal_no = _int_or(g["deal"], 1, MAX_DEAL, 1)
	daily_day = _int_or(g.get("daily"), -1, 1000000, -1)
	if daily_day >= 0 and Daily.deal_for(daily_day) != deal_no:
		daily_day = -1
	start_st = R.deal(deal_no)
	st = R.normalised(g["state"])
	moves = _int_or(g["moves"], 0, 1000000, 0)
	done = g.get("done", false) == true and R.won(st)
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if h is Dictionary and R.valid(h.get("state")) and _is_num(h.get("moves")):
				undo_stack.append({"state": R.normalised(h["state"]), "moves": int(h["moves"])})
	sel = -1
	_forget_hint()
	note = ""
	round_counted = done or stuck()  # it ended before it was put away: it is not counted twice
	return true


func persist() -> void:
	save_data({"deal_no": deal_no, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "winnable_only": winnable_only, "show_pairs": show_pairs, "games_played": games_played,
		"games_won": games_won, "best_moves": best_moves, "recorded": recorded, "game": snapshot(), "lang": lang,
		"home_deal": home_deal, "home_game": home_game, "daily_cleared": daily_cleared})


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


## Saves and applies a language ("" follows the phone). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_fonts()
	persist()


## Rebuilds the screen in the current language: every control is made again from the table.
## The game itself (board, cards, undo, hint) is untouched.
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
	faces.clear()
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
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.25), 2),
		"hover": Look.box(SLOT, 24, ON_FELT, 2), "pressed": Look.box(SAFFRON, 24, SAFFRON_EDGE, 2),
		"disabled": Look.box(Color(0, 0, 0, 0), 24, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(SAFFRON, 24), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_ui_bold, 18)
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 41))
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
	title = Look.label(titles, I18n.t("Pyramid Table"), f_mark, 28, ON_FELT)
	title.accessibility_name = I18n.t("Pyramid Table")
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.1))
	title_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long language wraps rather than widening the header
	help_btn = _ghost("?", I18n.t("Help"), 48)
	help_btn.add_theme_font_override("font", f_mark)
	help_btn.add_theme_font_size_override("font_size", 24)
	help_btn.pressed.connect(func() -> void:
		motion.press(help_btn)
		sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _ghost(I18n.t("Menu"), I18n.t("Open menu"), 84)
	menu_btn.pressed.connect(func() -> void:
		motion.press(menu_btn)
		sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 420)
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build_slots()
	board.root.resized.connect(board.snap_place)
	status = Look.label(page, "", f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status.custom_minimum_size.y = 50  # room for two lines, so the table never jumps
	status.accessibility_name = I18n.t("Status")
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	actions.custom_minimum_size.y = 72  # room for a key button of two lines, so the table never moves
	page.add_child(actions)
	undo_btn = _ghost(I18n.t("Undo"), I18n.t("Undo"), 84)
	undo_btn.pressed.connect(func() -> void:
		motion.press(undo_btn)
		undo())
	actions.add_child(undo_btn)
	hint_btn = _ghost(I18n.t("Hint"), I18n.t("Hint"), 84)
	hint_btn.pressed.connect(func() -> void:
		motion.press(hint_btn)
		hint())
	actions.add_child(hint_btn)
	key_btn = Button.new()
	key_btn.custom_minimum_size = Vector2(0, 52)
	key_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	key_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.dress(key_btn, {"normal": Look.key(SAFFRON, 14, SAFFRON_EDGE, 4), "hover": Look.key(SAFFRON.lightened(0.08), 14, SAFFRON_EDGE, 4),
		"pressed": Look.box(SAFFRON_EDGE, 14, SAFFRON_EDGE, 1), "disabled": Look.box(SLOT, 14, SLOT, 1),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": ON_FELT}, f_ui_bold, 20)
	key_btn.pressed.connect(func() -> void:
		motion.press(key_btn)
		_on_key())
	actions.add_child(key_btn)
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


func _on_key() -> void:
	if can_go_back():
		go_back()
	elif done or stuck() or deal_lost():
		next_deal()


## The deal after this one: the next winnable deal when that switch is on, else the next number.
func next_deal_no() -> int:
	if winnable_only:
		return Winnable.next_after(_numbered())
	return mini(_numbered() + 1, MAX_DEAL)


## The deal before this one, on the same rule as next_deal_no().
func previous_deal_no() -> int:
	if winnable_only:
		return Winnable.previous_before(_numbered())
	return maxi(1, _numbered() - 1)


# ── flow ────────────────────────────────────────────────────────────────────
## Starts deal n fresh. daily is the day index for a daily deal, or -1 for a numbered deal.
func new_deal(n: int, daily: int = -1) -> void:
	sheets.close_sheets()
	if not done and moves > 0 and not recorded:
		games_played += 1
	deal_no = clampi(n, 1, MAX_DEAL)
	daily_day = daily
	if daily < 0:
		home_deal = deal_no
		home_game = {}
	recorded = false
	round_counted = false
	_deal_out()


func restart_deal() -> void:
	sheets.close_sheets()
	_deal_out()


func _deal_out() -> void:
	start_st = R.deal(deal_no)
	st = R.copy(start_st)
	moves = 0
	undo_stack.clear()
	sel = -1
	_forget_hint()
	note = ""
	done = false
	last_seal = 0
	persist()
	render()


## Today's day index from the device's own calendar date.
func today() -> int:
	if today_override >= 0:
		return today_override
	var d := Time.get_date_dict_from_system()
	return maxi(0, Daily.day_index(int(d["year"]), int(d["month"]), int(d["day"])))  # a wrong clock is no day


func daily_cleared_today() -> bool:
	return daily_cleared.has(today())


## Opens today's deal. The numbered deal in progress is kept and comes back after it.
func play_daily() -> void:
	var t := today()
	if daily_day == t:
		sheets.close_sheets()
		return
	if daily_day < 0:
		home_game = snapshot()
		home_game["recorded"] = recorded  # a deal that already counts is not counted twice
		home_deal = deal_no
		recorded = true  # the numbered deal is put aside, not given up
	new_deal(Daily.deal_for(t), t)


## After a numbered deal the next one; after a daily deal the numbered deal that was put aside,
## or the one after it when that was finished.
func next_deal() -> void:
	if daily_day < 0:
		new_deal(next_deal_no())
		return
	if not done and moves > 0 and not recorded:
		games_played += 1
	recorded = true
	var put_aside := home_game
	home_game = {}
	if not put_aside.is_empty() and _restore(put_aside) and not done:
		daily_day = -1
		recorded = put_aside.get("recorded", false) == true
		last_seal = 0
		sheets.close_sheets()
		persist()
		render()
		if stuck():
			_look_back()
		return
	daily_day = 0
	new_deal(next_deal_no())


## The number of the player's own deal, also while a daily deal is on the table.
func _numbered() -> int:
	return home_deal if daily_day >= 0 else deal_no


func stuck() -> bool:
	return R.stuck(st)


## Where a card is right now: {zone: "pyr"|"waste"|"stock", loc: int} or {} if it is gone.
func locate(c: int) -> Dictionary:
	var idx: int = (st["pyr"] as Array).find(c)
	if idx >= 0:
		return {"zone": "pyr", "loc": idx}
	var w: Array = st["waste"]
	if not w.is_empty() and w[w.size() - 1] == c:
		return {"zone": "waste", "loc": R.WASTE}
	var s: Array = st["stock"]
	if not s.is_empty() and s[s.size() - 1] == c:
		return {"zone": "stock", "loc": -1}
	return {}


func selected_card() -> int:
	return R.card_at(st, sel) if sel >= 0 else -1


## Free cards that make 13 with the selected card (never the selected card itself).
## Empty when nothing is selected, when pair marks are off, or when the pyramid is cleared.
func pair_locs() -> Array:
	var out: Array = []
	if sel < 0 or not show_pairs or done:
		return out
	for loc in R.exposed_locs(st):
		if loc != sel and R.can_pair(st, sel, loc):
			out.append(loc)
	return out


func tap_card(c: int) -> void:
	if done:
		return
	var where := locate(c)
	if where.is_empty():
		return
	hint_move = {}
	if where["zone"] == "stock":
		tap_stock()
		return
	var loc: int = where["loc"]
	if not R.exposed(st, loc):
		note = I18n.t("That card is covered.")
		motion.shake(face(c))
		Feedback.play("error", self)
		render()
		return
	if R.can_king(st, loc):
		_try({"kind": "king", "a": loc}, c)
		return
	if sel < 0:
		sel = loc
		note = ""
		Feedback.play("tap", self)
		render()
		return
	if sel == loc:
		sel = -1
		note = ""
		render()
		return
	var other := R.card_at(st, sel)
	var m := {"kind": "pair", "a": sel, "b": loc}
	if R.can_move(st, m):
		_try(m, c)
		return
	note = I18n.t("%d + %d = %d, not 13.") % [R.value(other), R.value(c), R.value(other) + R.value(c)]
	sel = loc
	motion.shake(face(c))
	Feedback.play("error", self)
	render()


## Taps on the stock: turn a card, or turn the waste over for another pass.
func tap_stock() -> void:
	if done:
		return
	hint_move = {}
	sel = -1
	if R.can_draw(st):
		_try({"kind": "draw"}, -1)
	elif R.can_recycle(st):
		_try({"kind": "recycle"}, -1)
	else:
		note = I18n.t("No cards left to turn.") if (st["waste"] as Array).is_empty() or int(st["passes"]) <= 1 else ""
		Feedback.play("error", self)
		render()


func _try(m: Dictionary, shake_card: int) -> void:
	if not R.can_move(st, m):
		note = I18n.t("That move is not allowed.")
		Feedback.play("error", self)
		if shake_card >= 0:
			motion.shake(face(shake_card))
		render()
		return
	var line_after := hint_line.slice(1) if _is_hinted(m) else []
	_push_undo()
	if m["kind"] in ["pair", "king"]:
		board.send_off(m)
	st = R.apply(st, m)
	moves += 1
	sel = -1
	note = ""
	_forget_hint()
	if not line_after.is_empty():
		hint_line = line_after
		hint_line_key = R.key(st)
	match m["kind"]:
		"pair", "king":
			if coach_step < COACH.size():
				coach_step = maxi(coach_step, 2 if m["kind"] == "king" else 1)
			Feedback.play("place", self)
		_:
			if coach_step < COACH.size():
				coach_step = COACH.size()
			Feedback.play("tap", self)
	if R.won(st):
		_finish()
	persist()
	render()
	if not done and stuck():
		_look_back()


func _finish() -> void:
	done = true
	if not recorded:
		recorded = true
		games_played += 1
		var won_before := games_won
		games_won += 1
		last_seal = Milestones.reached(won_before, games_won)
		if best_moves == 0 or moves < best_moves:
			best_moves = moves
		if daily_day >= 0:
			daily_cleared = Daily.mark(daily_cleared, daily_day)
	coach_step = COACH.size()
	persist()
	render.call_deferred()
	sheets.show_win.call_deferred()
	_round_over()


## A deal cleared or stuck is a finished round, whatever the result. The pause after it is the
## one place for the system review request; the bridge decides, and is silent without its plugin.
func _round_over() -> void:
	if round_counted:
		return
	round_counted = true
	review.record_completion(maxi(games_played, review.completions() + 1))
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


func at_rest() -> void:
	review.maybe_request_review(RELEASE, (done or stuck()) and not advisor.busy)


func _push_undo() -> void:
	undo_stack.append({"state": R.copy(st), "moves": moves})
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and not done


func undo() -> void:
	if not can_undo():
		return
	var h: Dictionary = undo_stack.pop_back()
	st = h["state"]
	moves = int(h["moves"])
	sel = -1
	_forget_hint()
	note = ""
	last_seal = 0
	Feedback.play("tap", self)
	persist()
	render()
	if stuck():
		_look_back()


# ── hint ────────────────────────────────────────────────────────────────────
## Lights the next move of a way to win. When there is none, no move is lit: the text says so and
## the key button leads back to the last place that can still be won.
func hint() -> void:
	if done:
		return
	sel = -1
	note = ""
	if stuck():
		why = Why.NO_MOVES
		if not can_go_back() and not advisor.busy:
			_look_back()
		render()
		return
	if not hint_line.is_empty() and hint_line_key == R.key(st):
		_light(hint_line[0], true)
		render()
		return
	if advice_key == R.key(st):
		if not advisor.busy:
			_on_answer()  # asked again: the same answer without a second search
		render()
		return
	_ask(true)


## Looks for the way back from a table with no move left.
func _look_back() -> void:
	_round_over()
	why = Why.NO_MOVES
	_ask(false)


func _ask(by_player: bool) -> void:
	hint_asked = by_player
	advice_key = R.key(st)
	advisor.ask(st, undo_stack, daily_day >= 0 or Winnable.has(deal_no), instant)
	render()


func _on_answer() -> void:
	if hint_asked:
		if advisor.found:
			hint_line = advisor.line
			hint_line_key = R.key(st)
			_light(hint_line[0], true)
		elif advisor.lost:
			why = Why.LOST_BACK if can_go_back() else Why.LOST
		elif can_go_back():
			why = Why.UNSURE_BACK
		else:
			_light(R.best_move(st), false)
	render()


func _light(m: Dictionary, sure: bool) -> void:
	hint_sure = sure
	hint_move = m
	why = Why.SURE if sure else Why.GUESS
	why_move = m
	Feedback.play("tap", self)


## Where Go back leads: an index in the undo history, Advisor.START, or Advisor.NONE.
func back_to() -> int:
	if done or advisor.busy or advice_key != R.key(st) or (advisor.back_to == Advisor.START and moves == 0):
		return Advisor.NONE
	return advisor.back_to


func can_go_back() -> bool:
	return back_to() != Advisor.NONE


## True when the whole deal is proved impossible, from its first position on. A lost table alone does
## not say that: an earlier position may only be "not known".
func deal_impossible() -> bool:
	var from_start: bool = moves == 0 if undo_stack.is_empty() else int(undo_stack[0]["moves"]) == 0
	return deal_lost() and advisor.first_lost and from_start


## True once it is proved that this table cannot be cleared and no earlier place is known to help.
func deal_lost() -> bool:
	return not done and not advisor.busy and advisor.lost and advice_key == R.key(st) and not can_go_back()


## How many moves Go back takes back (all of them for the start of the deal).
func back_moves() -> int:
	var to := back_to()
	if to == Advisor.NONE:
		return 0
	return moves if to == Advisor.START else moves - int(undo_stack[to]["moves"])


func go_back() -> void:
	var to := back_to()
	if to == Advisor.NONE:
		return
	if to == Advisor.START:
		restart_deal()
	else:
		var place: Dictionary = undo_stack[to]
		var line := advisor.line
		undo_stack = undo_stack.slice(0, to)
		st = place["state"]
		moves = int(place["moves"])
		sel = -1
		_forget_hint()
		hint_line = line
		hint_line_key = R.key(st)
		_light(line[0], true)
		last_seal = 0
	note = I18n.t("From here it can be won.")
	Feedback.play("place", self)
	persist()
	render()


## True if `m` is the next move of the winning line in hand.
func _is_hinted(m: Dictionary) -> bool:
	if hint_line.is_empty() or hint_line_key != R.key(st) or m["kind"] != hint_line[0]["kind"]:
		return false
	var h: Dictionary = hint_line[0]
	match m["kind"]:
		"pair":
			return (m["a"] == h["a"] and m["b"] == h["b"]) or (m["a"] == h["b"] and m["b"] == h["a"])
		"king":
			return m["a"] == h["a"]
	return true


## A hint, its reason and a running search belong to the cards on the table: once they move, all
## of it is gone.
func _forget_hint() -> void:
	hint_move = {}
	hint_line = []
	hint_line_key = ""
	advisor.clear()
	hint_asked = false
	advice_key = ""
	why = Why.NONE
	why_move = {}


## A card's name in the current language, in that language's own order: "seven of spades".
func card_name(c: int) -> String:
	var text := I18n.t("{rank} of {suit}").format({"rank": I18n.t(RANK_WORD[R.rank(c)]), "suit": I18n.t(SUIT_WORD[R.suit(c)])})
	return text.left(1).to_upper() + text.substr(1)


## The last hint explained, for the "?" sheet; "" when there is none.
func why_text() -> String:
	match why:
		Why.SURE:
			return "%s %s" % [_why(why_move), I18n.t("This move is part of a way to win.")]
		Why.GUESS:
			return "%s %s" % [_why(why_move), I18n.t("No sure way to win was found. This is the best-looking move.")]
		Why.NO_MOVES when not can_go_back():
			return I18n.t("No moves left. Undo, or start a new deal.")
		Why.NO_MOVES, Why.LOST_BACK:
			return I18n.t("Every way on from here was checked, and none clears the pyramid. Go back takes you to a place where it can still be cleared.")
		Why.LOST:
			return I18n.t("Every way on from here was checked, and none clears the pyramid.")
		Why.UNSURE_BACK:
			return I18n.t("No way to win found from here. Go back takes you to a place where this deal can still be won.")
	return ""


func _why(m: Dictionary) -> String:
	match m["kind"]:
		"pair":
			var a: int = R.card_at(st, m["a"])
			var b: int = R.card_at(st, m["b"])
			return "%s: %d + %d = 13." % [I18n.t("%s and %s") % [card_name(a), card_name(b)], R.value(a), R.value(b)]
		"king":
			return I18n.t("The king is worth 13, so it leaves on its own.")
		"draw":
			return I18n.t("No pair is free, so turn a card from the stock.") if R.removal_moves(st).is_empty() else I18n.t("Tap the stock to turn a card. You may go through the stock three times.")
	return I18n.t("The stock is empty. Turn the waste over for another pass.")


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if done:
		return I18n.t("Pyramid cleared.")
	if note != "":
		return note
	if advisor.busy:
		return I18n.t("Looking for a way to win.") if hint_asked else I18n.t("No moves left.")
	if stuck():
		return I18n.t("Stuck, but this deal can be won.") if can_go_back() else I18n.t("No moves left. Undo, or start a new deal.")
	if deal_lost():
		return I18n.t("This deal can't be cleared.") if deal_impossible() else I18n.t("This pyramid can't be cleared from here.")
	if can_go_back():
		return I18n.t("This pyramid can't be cleared from here.") if advisor.lost else I18n.t("No way to win found from here.")
	if coach_step < COACH.size():
		return I18n.t(COACH[coach_step])
	if not hint_move.is_empty():
		return I18n.t("Try the lit cards.")
	return ""


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null:
		return
	var gone := R.PYR - R.pyramid_left(st)
	title_sub.text = I18n.t("Daily deal · %d of %d") % [gone, R.PYR] if daily_day >= 0 else I18n.t("Deal %d · %d of %d") % [deal_no, gone, R.PYR]
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = done
	key_btn.visible = done or can_go_back() or (stuck() and not advisor.busy) or deal_lost()
	key_btn.text = _back_text() if can_go_back() else (I18n.t("Back to your deals") if daily_day >= 0 else I18n.t("Next deal"))
	key_btn.accessibility_name = key_btn.text
	_fit_title()
	_fit_actions()
	board.place_all()


func _back_text() -> String:
	if back_to() == Advisor.START:
		return I18n.t("Start this deal again")
	var n := back_moves()
	return I18n.t("Go back 1 move") if n == 1 else I18n.t("Go back %d moves") % n


## A design size in pixels with the Larger text setting counted in.
func _px(base: int) -> int:
	return roundi(base * Display.LARGE_SCALE) if Display.large_text else base


## Sets a control's size to `base` less `step`, never below 16 px. The kit keeps the design size in
## a meta value; it is written here so that a stepped size is never taken for the design's own.
func _size_text(c: Control, base: int, step: int) -> void:
	c.set_meta(&"_display_px", base)
	c.add_theme_font_size_override("font_size", maxi(16, _px(base) - step))


## The action row (Undo, Hint, the key button) steps its text down together, never below 16 px,
## until the row fits the phone. Longer languages take smaller labels; the row never widens the page.
func _fit_actions() -> void:
	var row: Container = undo_btn.get_parent()
	var budget := get_viewport_rect().size.x - 32.0
	key_btn.autowrap_mode = TextServer.AUTOWRAP_OFF
	for step in 10:
		_size_text(undo_btn, 18, step)
		_size_text(hint_btn, 18, step)
		_size_text(key_btn, 20, step)
		if _row_min_width(row) <= budget or (key_btn.visible and step >= 4):
			break
	# The wide key button ("Next deal") wraps onto two lines rather than push the row past
	# the screen edge; Undo and Hint are single short words and keep their whole text.
	if _row_min_width(row) > budget:
		key_btn.autowrap_mode = TextServer.AUTOWRAP_WORD


## The game's name stays on one line: beside a wide Menu button it steps down, to 16 px at least.
func _fit_title() -> void:
	var room := get_viewport_rect().size.x - 16.0 - 48.0 - 16.0 - menu_btn.get_combined_minimum_size().x
	var size := 28
	while size > 16 and f_mark.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _px(size)).x > room:
		size -= 1
	title.set_meta(&"_display_px", size)
	title.add_theme_font_size_override("font_size", _px(size))


## Width the visible buttons of a row need.
func _row_min_width(row: Container) -> float:
	var shown: Array = row.get_children().filter(func(b): return (b as Control).visible)
	var w := 8.0 * maxf(shown.size() - 1, 0)
	for b in shown:
		w += (b as Control).get_combined_minimum_size().x
	return w


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := PairCard.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.card_text = card_name(c)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture; the modes live in qa_hooks.gd) ──
func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)


## Plays n moves of a solver line from move from_k (tests and store captures use it).
func _qa_play(n: int, from_k: int = 0) -> void:
	QaHooks.play(self, n, from_k)
