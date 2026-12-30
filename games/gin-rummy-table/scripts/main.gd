extends Control
## Gin Rummy Table: flow, state and persistence. Rules live in rules.gd, the computer in ai.gd,
## the cards in board.gd, sheets in sheets.gd, the status line in talk.gd. Identity: burgundy felt, brass
## accent, cream cards. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/card.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Talk = preload("res://scripts/talk.gd")
const Fit = preload("res://scripts/fit.gd")
const Marks = preload("res://scripts/marks.gd")
const Language = preload("res://scripts/language.gd")
const I18n = preload("res://scripts/i18n.gd")
const QA = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 3

const FELT := Color("#4A1426")
const FELT_DEEP := Color("#2B0A16")
const SLOT := Color("#611F37")
const SLOT_EDGE := Color("#D69AA7")
const ON_FELT := Color("#F8EAE2")
const CREAM := Color("#FAF3E4")
const INK := Color("#241018")
const BRASS := Color("#D9A441")
const BRASS_EDGE := Color("#7C5A14")
const SAGE := Color("#9CCFB2")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#1F3A4D")

const SAVE := "user://gin_rummy_v1.json"
const COACH_STEPS := Talk.COACH_STEPS
const AI_DELAY := 0.8
const REST_S := 2.0
const ROUND := 52.0  # the round icon buttons: 44 px even on a 320 px wide phone
const KEY_H := 56.0
const SORTS := ["groups", "suits", "ranks"]

var hand_no := 1
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel := -1
var hint_card := -1
var hint_pile := ""
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var busy := false
var reduced_motion := false
var four_colour := false
var instant := false
var games_played := 0
var games_won := 0
var hands_played := 0
var hands_won := 0
var gins := 0
var level := AI.GENTLE
var sort_by := "groups"
var lang := ""
## The deal played again from the other chair: {winner, points} of the first time, or empty.
## Such a hand does not count for the game or the record.
var swap: Dictionary = {}
var level_played := AI.GENTLE  # the level that ended the last hand
## Deadwood in the starting hands of every deal so far: [yours, the computer's, deals].
var dealt: Array = [0, 0, 0]
var review := ReviewBridge.new()
var layout_due := false
var turn_no := 0  # a computer timer from an earlier turn or hand no longer counts
var opp_anchor := Vector2.ZERO
var pending: Variant = null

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
var faces: Dictionary = {}
var title: Label
var title_sub: Label
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var knock_btn: Button
var key_btn: Button
var icons: Dictionary = {}


func _ready() -> void:
	motion.owner = self
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	instant = instant or DisplayServer.get_name() == "headless"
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
	if pending is Dictionary and _restore(pending):
		pass
	else:
		start_hand(hand_no)  # starts the computer's turn itself
		turn_no += 1
	pending = null
	_layout()
	Language.relayout_soon(self)  # the page has its real width from the next frame on
	if st["phase"] == "over":
		sheets.show_hand_end.call_deferred()
	elif st["turn"] == 1:
		_ai_turn()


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
	f_title = Look.font("res://fonts/IBMPlexSerif-Bold.ttf", 700)
	f_num = Look.font("res://fonts/IBMPlexSerif-Bold.ttf", 700)
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		TranslationServer.set_locale("en")
	look = {
		"paper": CREAM, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#E8D2A0"), "edge": Color(0, 0, 0, 0.3), "select": BRASS,
		"font": f_num, "radius": 7, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


func _int_or(v: Variant, lo: int, hi: int, fallback: int) -> int:
	return clampi(int(v), lo, hi) if _is_num(v) else fallback


func _load() -> void:
	var s := read_data()
	hand_no = _int_or(s.get("hand_no"), 1, 999999, 1)
	var sc: Variant = s.get("scores")
	scores = [0, 0]
	if sc is Array and sc.size() == 2:
		scores = [_int_or(sc[0], 0, 999, 0), _int_or(sc[1], 0, 999, 0)]
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH_STEPS)
	coach_step = clampi(int(c), 0, COACH_STEPS) if _is_num(c) else COACH_STEPS
	reduced_motion = s.get("reduced_motion", false) == true
	four_colour = s.get("four_colour", false) == true
	look["four_color"] = four_colour
	level = _int_or(s.get("level"), 0, AI.LEVELS - 1, AI.GENTLE if s.is_empty() else AI.STEADY)
	sort_by = str(s.get("sort_by", "")) if str(s.get("sort_by", "")) in SORTS else SORTS[0]
	lang = str(s.get("lang", ""))
	var d: Variant = s.get("dealt")
	dealt = [0, 0, 0]
	if d is Array and d.size() == 3 and d.all(_is_num):
		dealt = [_int_or(d[0], 0, 100000000, 0), _int_or(d[1], 0, 100000000, 0), _int_or(d[2], 0, 1000000, 0)]
	level_played = _int_or(s.get("level_played"), 0, AI.LEVELS - 1, level)
	swap = _valid_swap(s.get("swap"))
	games_played = _int_or(s.get("games_played"), 0, 1000000, 0)
	games_won = _int_or(s.get("games_won"), 0, games_played, 0)
	hands_played = _int_or(s.get("hands_played"), 0, 1000000, 0)
	hands_won = _int_or(s.get("hands_won"), 0, hands_played, 0)
	gins = _int_or(s.get("gins"), 0, hands_won, 0)
	pending = s.get("game")


func _valid_swap(v: Variant) -> Dictionary:
	if not v is Dictionary or not _is_num(v.get("winner")) or not _is_num(v.get("points")):
		return {}
	return {"winner": clampi(int(v["winner"]), -1, 1), "points": clampi(int(v["points"]), 0, 200), "level": _int_or(v.get("level"), 0, AI.LEVELS - 1, level)}


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	hand_no = int(st["number"]) if int(st["number"]) >= 1 else hand_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	if st["turn"] != 0 or st["phase"] == "over":
		undo_stack.clear()
	_clear_marks()
	note = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"hand_no": hand_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"four_colour": four_colour, "games_played": games_played, "games_won": games_won,
		"hands_played": hands_played, "hands_won": hands_won, "gins": gins, "level": level, "sort_by": sort_by, "lang": lang,
		"swap": swap, "level_played": level_played, "dealt": dealt, "game": snapshot()})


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
func _round_button(kind: String, a11y: String, cb: Callable) -> Button:
	var b := Button.new()
	b.accessibility_name = a11y
	b.tooltip_text = a11y
	b.custom_minimum_size = Vector2(ROUND, ROUND)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Look.dress(b, {"normal": Look.box(Color(0, 0, 0, 0), 26, ON_FELT.darkened(0.25), 2), "hover": Look.box(SLOT, 26, ON_FELT, 2),
		"pressed": Look.box(BRASS, 26, BRASS_EDGE, 2), "disabled": Look.box(Color(0, 0, 0, 0), 26, ON_FELT.darkened(0.6), 2),
		"focus": Look.focus_ring(BRASS, 26), "ink": ON_FELT, "ink_disabled": ON_FELT.darkened(0.45)}, f_num, 24)
	if kind == "":
		b.text = "?"
	else:
		icons[kind] = Marks.Icon.new(kind, ON_FELT)
		b.add_child(icons[kind])
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	return b


func _key_button(cb: Callable) -> Button:
	var b := Button.new()
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a second line, never a wider row
	b.custom_minimum_size = Vector2(0, KEY_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pad := Vector4(8, 6, 8, 6)
	var normal := Look.key(BRASS, 14, BRASS_EDGE, 4)
	var hover := Look.key(BRASS.lightened(0.08), 14, BRASS_EDGE, 4)
	for sb in [normal, hover]:
		(sb as StyleBoxFlat).content_margin_left = pad.x
		(sb as StyleBoxFlat).content_margin_right = pad.z
		(sb as StyleBoxFlat).content_margin_top = 2
		(sb as StyleBoxFlat).content_margin_bottom = 4
	Look.dress(b, {"normal": normal, "hover": hover, "pressed": Look.box(BRASS_EDGE, 14, BRASS_EDGE, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"disabled": Look.box(SLOT, 14, SLOT, 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(ON_FELT, 14), "ink": INK, "ink_disabled": SLOT_EDGE}, f_ui_bold, 20)
	b.pressed.connect(func() -> void:
		motion.press(b)
		cb.call())
	return b


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.1, 128, 31))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# A bar that comes and goes would change the width, then the cards, then the need for a bar.
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	var row := HBoxContainer.new()
	row.layout_direction = I18n.direction()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	titles.add_theme_constant_override("separation", -2)
	row.add_child(titles)
	title = Look.label(titles, "Gin Rummy Table", f_num, 24, ON_FELT, HORIZONTAL_ALIGNMENT_LEFT, false)
	title_sub = Look.label(titles, "", f_ui, 16, ON_FELT.darkened(0.08), HORIZONTAL_ALIGNMENT_LEFT, false)
	for l in [title, title_sub]:
		(l as Label).clip_text = true
		(l as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.accessibility_name = title.text
	help_btn = _round_button("", I18n.t("Help"), func() -> void: sheets.open_help())
	row.add_child(help_btn)
	menu_btn = _round_button("menu", I18n.t("Open menu"), func() -> void: sheets.open_menu())
	row.add_child(menu_btn)
	board.root = Control.new()
	board.root.custom_minimum_size = Vector2(0, 400)
	board.root.layout_direction = Control.LAYOUT_DIRECTION_LTR  # the table keeps its sides
	board.root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(board.root)
	board.build()
	board.root.resized.connect(board.snap_place)
	status = Look.label(page, "", f_ui_bold, 18, ON_FELT, HORIZONTAL_ALIGNMENT_CENTER, true)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	actions.layout_direction = I18n.direction()
	actions.add_theme_constant_override("separation", 8)
	actions.custom_minimum_size.y = KEY_H
	page.add_child(actions)
	undo_btn = _round_button("undo", I18n.t("Undo"), undo)
	hint_btn = _round_button("hint", I18n.t("Hint"), hint)
	key_btn = _key_button(_on_key)
	knock_btn = _key_button(_on_second_key)
	for b in [undo_btn, hint_btn, key_btn, knock_btn]:
		actions.add_child(b)
	scroll.resized.connect(func() -> void: Language.relayout_soon(self))
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.layout_direction = I18n.direction()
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
	# Always room for two lines at full size, so that the table keeps still when the line changes.
	status.custom_minimum_size.y = ceilf(Fit.line_height(status.get_theme_font("font"), I18n.t("Your turn: draw a card."), Fit.px(18)) * 2.0) + status.get_theme_constant("line_spacing") + 2.0


## The height the table may take without making the page scroll.
func table_room() -> float:
	var rest := 0.0
	for c in page.get_children():
		if c != board.root:
			rest += (c as Control).get_combined_minimum_size().y + page.get_theme_constant("separation")
	return scroll.size.y - rest - margin.get_theme_constant("margin_top") - margin.get_theme_constant("margin_bottom")


## Called by the language list.
func set_language(code: String) -> void:
	Language.switch(self, code)


func _clear_marks() -> void:
	sel = -1
	hint_card = -1
	hint_pile = ""


# ── flow ────────────────────────────────────────────────────────────────────
func start_hand(n: int) -> void:
	sheets.close_sheets()
	hand_no = clampi(n, 1, 999999)
	st = R.deal(hand_no)
	swap = {}
	dealt = [dealt[0] + R.deadwood(st["hands"][0]), dealt[1] + R.deadwood(st["hands"][1]), dealt[2] + 1]
	_begin()


## The finished deal again, with the hands changed over: the player's own check that the cards
## were fair. It does not count for the game.
func play_swapped() -> void:
	if not can_swap():
		return
	sheets.close_sheets()
	swap = {"winner": int(st["result"].get("winner", -1)), "points": int(st["result"].get("points", 0)), "level": level_played}
	st = R.swapped(hand_no)
	_begin()


## A swapped hand is played against the level of the first time, or it would be no comparison.
func playing_level() -> int:
	return level if swap.is_empty() else int(swap["level"])


func can_swap() -> bool:
	return swap.is_empty() and st["phase"] == "over"


func _begin() -> void:
	turn_no += 1
	undo_stack.clear()
	_clear_marks()
	why_text = ""
	note = ""
	busy = false
	persist()
	render()
	if st["turn"] == 1 and is_inside_tree():
		_ai_turn()


func new_game() -> void:
	sheets.close_sheets()
	scores = [0, 0]
	start_hand(hand_no + 1)


func next_hand() -> void:
	if R.match_winner(scores) >= 0:
		new_game()
	else:
		start_hand(hand_no + 1)


func my_turn() -> bool:
	return not busy and st["turn"] == 0 and st["phase"] != "over"


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func _push_undo() -> void:
	undo_stack.append(R.copy(st))


func undo() -> void:
	if not can_undo():
		return
	st = undo_stack.pop_back()
	_clear_marks()
	note = ""
	Feedback.play("tap", self)
	persist()
	render()


func _refuse(message: String, card: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if card >= 0:
		motion.shake(face(card))
	render()


func tap_stock() -> void:
	if busy or st["phase"] == "over":
		return
	if not R.can_draw(st, 0, "stock"):
		_refuse(I18n.t("Discard a card first.") if st["phase"] == "discard" else I18n.t("Wait for your turn."))
		return
	_take("stock")


func tap_discard() -> void:
	if busy or st["phase"] == "over":
		return
	if st["phase"] == "draw":
		if R.can_draw(st, 0, "discard"):
			_take("discard")
		else:
			_refuse(I18n.t("Wait for your turn."))
		return
	if sel < 0:
		_refuse(I18n.t("Pick a card to discard first."))
		return
	_discard(sel)


func _take(from: String) -> void:
	_push_undo()
	var before: Array = (st["hands"][0] as Array).duplicate()
	st = R.draw(st, 0, from)
	for c in st["hands"][0]:
		if not c in before and from == "stock":
			board.spawn[c] = board.stock_card.position
	_clear_marks()
	note = ""
	coach_step = maxi(coach_step, 1)
	Feedback.play("place", self)
	persist()
	render()


func tap_card(c: int) -> void:
	if busy or st["phase"] == "over":
		return
	var pile: Array = st["discard"]
	if not pile.is_empty() and pile.back() == c and not c in st["hands"][0]:
		tap_discard()
		return
	if not c in st["hands"][0]:
		return
	hint_card = -1
	hint_pile = ""
	if st["phase"] != "discard" or st["turn"] != 0:
		_refuse(I18n.t("Draw a card first."), c)
		return
	if c == st["taken"]:
		_refuse(I18n.t("You just took that card."), c)
		return
	sel = -1 if sel == c else c
	note = ""
	if sel >= 0:
		coach_step = maxi(coach_step, 2)
	Feedback.play("tap", self)
	render()
	if sel >= 0:
		motion.pop(face(c), 0.6)


func _on_key() -> void:
	if st["phase"] == "over":
		next_hand()
	elif sel >= 0:
		_discard(sel)


## Knock while you play; once the hand is over, the way back to its result.
func _on_second_key() -> void:
	if st["phase"] == "over":
		sheets.show_hand_end()
	else:
		knock()


func _discard(c: int) -> void:
	if not R.can_discard(st, 0, c):
		_refuse(I18n.t("You just took that card."), c)
		return
	st = R.discard(st, 0, c)
	undo_stack.clear()
	_clear_marks()
	note = ""
	coach_step = COACH_STEPS
	Feedback.play("place", self)
	persist()
	if st["phase"] == "over":
		_end_hand()
	else:
		render()
		_ai_turn()


func knock() -> void:
	if not my_turn() or sel < 0 or not R.can_knock(st, 0, sel):
		return
	st = R.knock(st, 0, sel)
	undo_stack.clear()
	_clear_marks()
	note = ""
	coach_step = COACH_STEPS
	_end_hand()


func _end_hand() -> void:
	var res: Dictionary = st["result"]
	if swap.is_empty():
		level_played = level
		_count_hand(res)
	busy = false
	persist()
	render()
	sheets.show_hand_end.call_deferred()
	if is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(_at_rest)


## The one place for the system review request: a finished hand, saved, nothing moving.
func _at_rest() -> void:
	review.maybe_request_review(RELEASE, st["phase"] == "over")


func _count_hand(res: Dictionary) -> void:
	scores = R.add_score(scores, res)
	var mw := R.match_winner(scores)
	if mw >= 0:
		games_played += 1
		if mw == 0:
			games_won += 1
	hands_played += 1
	if int(res.get("winner", -1)) == 0:
		hands_won += 1
		if res.get("kind", "") == "gin":
			gins += 1
	review.record_completion(maxi(hands_played, review.completions() + 1))


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	render()
	if instant or reduced_motion or not is_inside_tree():
		_ai_play(turn_no)
	else:
		get_tree().create_timer(AI_DELAY).timeout.connect(_ai_play.bind(turn_no))


func _ai_play(turn: int) -> void:
	if turn != turn_no:
		return
	turn_no += 1
	if not is_inside_tree() or st["turn"] != 1 or st["phase"] != "draw":
		busy = false
		render()
		return
	var from := AI.draw_choice(st, playing_level())
	var took: int = (st["discard"] as Array).back() if from == "discard" else -1
	st = R.draw(st, 1, from)
	var pick := AI.discard_choice(st, playing_level())
	var card: int = pick["card"]
	var said := I18n.t("Computer took this card: %s.") % R.name_of(took) if took >= 0 else I18n.t("Computer drew a card.")
	if pick["knock"]:
		st = R.knock(st, 1, card)
		board.spawn[card] = opp_anchor
		_end_hand()
		return
	st = R.discard(st, 1, card)
	board.spawn[card] = opp_anchor
	note = said
	busy = false
	Feedback.play("place", self)
	if st["phase"] == "over":
		_end_hand()
		return
	persist()
	render()


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn():
		return
	sel = -1
	if st["phase"] == "draw":
		var h := AI.draw_hint(st, 0)
		hint_pile = h["from"]
		hint_card = -1
		why_text = h["why"]
	else:
		var h := AI.discard_hint(st, 0)
		hint_card = h["card"]
		hint_pile = ""
		why_text = h["why"]
	note = ""
	Feedback.play("tap", self)
	render()


func shown_deadwood() -> int:
	var hand: Array = st["hands"][0]
	if st["phase"] == "discard" and st["turn"] == 0:
		if sel >= 0:
			return R.deadwood_without(hand, sel)
		return int(R.best_discard(hand, st["taken"])["dw"])
	return R.deadwood(hand)


## Lowest deadwood left by the best discard when you may knock now, else -1.
func knock_ready() -> int:
	if not (my_turn() and st["phase"] == "discard"):
		return -1
	var dw := int(R.best_discard(st["hands"][0], st["taken"])["dw"])
	return dw if dw <= R.KNOCK_MAX else -1


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	title_sub.text = I18n.t("Hand %d · hands swapped") % hand_no if not swap.is_empty() else I18n.t("Hand %d · %s · to %d") % [hand_no, Talk.level_name(level), R.TARGET]
	title_sub.accessibility_name = title_sub.text
	Fit.text(title, title.text, 24, title.size.x)
	Fit.text(title_sub, title_sub.text, 18, title_sub.size.x)
	status.text = Talk.status(self)
	status.accessibility_name = status.text
	Fit.text(status, status.text, 18, status.size.x - 2.0, 2)
	_enable(undo_btn, "undo", can_undo())
	_enable(hint_btn, "hint", my_turn())
	var over: bool = st["phase"] == "over"
	var discarding: bool = my_turn() and st["phase"] == "discard"
	key_btn.visible = over or discarding
	key_btn.disabled = discarding and sel < 0
	_name_key(key_btn, (I18n.t("New game") if R.match_winner(scores) >= 0 else I18n.t("Next hand")) if over else I18n.t("Discard"))
	var can_k: bool = discarding and sel >= 0 and R.can_knock(st, 0, sel)
	knock_btn.visible = can_k or over
	if over:
		_name_key(knock_btn, I18n.t("Show the result"))
	elif can_k:
		var dw := R.deadwood_without(st["hands"][0], sel)
		_name_key(knock_btn, I18n.t("Gin") if dw == 0 else I18n.t("Knock"))
		knock_btn.accessibility_name += ", " + I18n.t("Deadwood %d") % dw
	var keys := 2 if knock_btn.visible else 1
	# There is nothing to undo or hint at once the hand is over: the two keys take the whole row.
	undo_btn.visible = not over
	hint_btn.visible = not over
	var room: float = (page.size.x - (0.0 if over else 2.0 * ROUND + 16.0) - 8.0 * (keys - 1)) / keys - 18.0
	for b in [key_btn, knock_btn]:
		Fit.text(b, b.text, 20, room, 2, KEY_H - 6.0)
	board.place_all()


func _enable(b: Button, kind: String, on: bool) -> void:
	b.disabled = not on
	(icons[kind] as Marks.Icon).set_lit(on)


func _name_key(b: Button, text: String) -> void:
	b.text = text
	b.accessibility_name = text


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.show_card(c, look)
	f.pressed.connect(tap_card.bind(c))
	board.root.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tests, tools/qa_shot.gd, store capture) ───────────────────────
func qa_reset(seed_no: int) -> void:
	QA.reset(self, seed_no)


func qa_play_moves(n: int) -> void:
	QA.play_moves(self, n)


func qa_mode(mode: String) -> void:
	QA.mode(self, mode)
