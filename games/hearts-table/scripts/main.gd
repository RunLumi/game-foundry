extends Control
## Hearts Table: flow, state and persistence. Rules live in rules.gd, the computer
## players in ai.gd, card positions in table.gd and sheets in sheets.gd.
## Identity: a wine-dark parlour table, ivory cards, apricot and gold. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const CardFace = preload("res://scripts/kit/card_face.gd")
const TableLayout = preload("res://scripts/table.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Hud = preload("res://scripts/hud.gd")
const SaveCheck = preload("res://scripts/save_check.gd")
const HandLog = preload("res://scripts/hand_log.gd")
const I18n = preload("res://scripts/i18n.gd")
const Language = preload("res://scripts/language.gd")
const QaHooks = preload("res://scripts/qa_hooks.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

## Raise with every store release (the build number): the system review request is made at
## most once per release.
const RELEASE := 3
const REST_S := 2.5

# ── tokens (DESIGN.md §Visual system) ───────────────────────────────────────
const FELT := Color("#3A1D29")
const FELT_DEEP := Color("#2A1420")
const ON_FELT := Color("#F7ECEF")
const IVORY := Color("#FBF7EE")
const INK := Color("#2A1F24")
const ROSE := Color("#B3263F")
const GOLD := Color("#F0C05A")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#6B2D3E")

const SAVE := "user://hearts_v1.json"
const TARGETS := [100, 50]
const AI_PLAY_S := 0.55
const TRICK_PAUSE_S := 0.9
const UNDO_DEPTH := 30
const COACH := [
	"Tap three cards to pass, then Pass.",
	"Follow suit. Avoid hearts and the queen of spades.",
	"Each heart costs 1 point, the queen of spades 13.",
]

# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0, 0, 0]
var hand_no := 1
var hands: Array = [[], [], [], []]
var won: Array = [[], [], [], []]  # point cards each seat has taken this hand
var trick: Array = []
var leader := 0
var turn := 0
var broken := false
var seen: Array = []
var voids: Array = [[], [], [], []]
var phase := "pass"  # pass, play, trick, hand_end, finished
var pass_dir := 0
var pass_pick: Array = []
var received: Array = []
var queen_taker := -1
var result: Dictionary = {}
var target := 100
var next_target := 0  # a length chosen while this game is past it: it starts with the next game
var practice := false  # the same deal played again; it changes no score and no record
var hand_log: Dictionary = {}  # the deal, passes and tricks of this hand (hand_log.gd)
var review := ReviewBridge.new()
var selected := -1
var hint_card := -1
var why_text := ""
var note := ""
var moon_noted := -1  # seat named once this hand as having every point so far (moon watch)
var coach_step := 0
var reduced_motion := false
var four_colour := false
var undo_stack: Array = []
var instant := false  # tests: computer steps run at once
var next_seed := -1
var rng := RandomNumberGenerator.new()
# Records (saved).
var games_played := 0
var games_won := 0
var moons := 0
var clean_hands := 0
var game_recorded := false
var pending_hand: Variant = null
# The player's language ("" follows the device). Saved as an optional key: older saves lack it.
var lang := ""

# ── nodes ───────────────────────────────────────────────────────────────────
var motion := Motion.new()
var page: VBoxContainer
var scroll: ScrollContainer
var margin: MarginContainer
var table: Control
var fx_layer: Control
var sheet_layer: Control
var step_timer: Timer
var faces: Dictionary = {}
var look: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var layout
var sheets
var hud


func _ready() -> void:
	motion.owner = self
	# Every string is translated explicitly (I18n.t), so the scene must not translate it again.
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_load()
	review.load_state()
	I18n.apply(lang)
	_fonts()
	motion.reduced_motion = reduced_motion
	layout = TableLayout.new(self)
	sheets = Sheets.new(self)
	hud = Hud.new(self)
	_build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	var restored := _restore_hand(pending_hand)
	pending_hand = null
	if not restored:
		deal()
	else:
		_pump()
	_layout()
	Language.relayout_soon(self)  # the page has its real width from the next frame on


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


func set_language(code: String) -> void:
	Language.switch(self, code)


func _fonts() -> void:
	f_title = Look.font("res://fonts/Fraunces-Variable.ttf", 650, {"opsz": 48, "SOFT": 50}, {"lnum": 1})
	f_num = Look.font("res://fonts/Fraunces-Variable.ttf", 700, {"opsz": 36}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Figtree-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Figtree-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#E8C9D2"), "edge": Color(0, 0, 0, 0.3), "select": GOLD,
		"font": f_num, "radius": 8, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	scores = SaveCheck.scores(s.get("scores"))
	hand_no = SaveCheck.int_or(s.get("hand_no"), 1, 999, 1)
	var tg: Variant = s.get("target", 100)
	target = int(tg) if SaveCheck.is_num(tg) and int(tg) in TARGETS else 100
	var nt: Variant = s.get("next_target", 0)
	next_target = int(nt) if SaveCheck.is_num(nt) and int(nt) in TARGETS else 0
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if SaveCheck.is_num(c) else COACH.size()
	reduced_motion = SaveCheck.flag(s.get("reduced_motion"))
	four_colour = SaveCheck.flag(s.get("four_colour"))
	games_played = SaveCheck.int_or(s.get("games_played", 0), 0, 100000, 0)
	games_won = SaveCheck.int_or(s.get("games_won", 0), 0, games_played, 0)
	moons = SaveCheck.int_or(s.get("moons", 0), 0, 100000, 0)
	clean_hands = SaveCheck.int_or(s.get("clean_hands", 0), 0, 100000, 0)
	game_recorded = SaveCheck.flag(s.get("game_recorded"))
	pending_hand = s.get("hand")
	var l: Variant = s.get("lang", "")
	lang = l if l is String and I18n.is_known(l) else ""


func hand_snapshot() -> Dictionary:
	if not phase in SaveCheck.PHASES:
		return {}
	return {"hands": hands.duplicate(true), "won": won.duplicate(true), "trick": trick.duplicate(),
		"leader": leader, "turn": turn, "broken": broken, "seen": seen.duplicate(),
		"voids": voids.duplicate(true), "phase": phase, "pass_dir": pass_dir, "received": received.duplicate(),
		"moon_noted": moon_noted, "practice": practice, "log": hand_log.duplicate(true)}


## Puts back a hand saved by hand_snapshot(). Any doubt returns false and a fresh hand is dealt.
func _restore_hand(saved: Variant) -> bool:
	var h := SaveCheck.hand(saved)
	if h.is_empty() or (R.winner(scores, target) >= 0 and not h["practice"]):
		return false
	hands = h["hands"]
	won = h["won"]
	voids = h["voids"]
	trick = h["trick"]
	seen = h["seen"]
	received = h["received"]
	leader = h["leader"]
	turn = h["turn"]
	pass_dir = h["pass_dir"]
	moon_noted = h["moon_noted"]
	broken = h["broken"]
	phase = h["phase"]
	practice = h["practice"]
	hand_log = h["log"]
	queen_taker = -1
	for s in 4:
		if R.QUEEN_SPADES in won[s]:
			queen_taker = s
	selected = -1
	pass_pick = []
	hint_card = -1
	note = I18n.t("Welcome back. Your hand is as you left it.")
	return true


func persist() -> void:
	save_data({"scores": scores, "hand_no": hand_no, "target": target, "next_target": next_target,
		"coach": coach_step, "reduced_motion": reduced_motion, "four_colour": four_colour,
		"games_played": games_played, "games_won": games_won, "moons": moons,
		"clean_hands": clean_hands, "game_recorded": game_recorded, "hand": hand_snapshot(), "lang": lang})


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
	if f == null or f.get_length() > 65536:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if v is Dictionary and v.get("version") == 1 and v.get("state") is Dictionary:
		return v["state"]
	return {}


# ── build ───────────────────────────────────────────────────────────────────
func _build() -> void:
	var bg := ColorRect.new()
	bg.color = FELT
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 11))
	scroll = ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	margin = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(page)
	SafeArea.attach(scroll)
	hud.build_header(page)
	hud.build_scores(page)
	table = Control.new()
	table.custom_minimum_size = Vector2(0, layout.table_min())
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.size_flags_vertical = Control.SIZE_EXPAND_FILL
	table.layout_direction = Control.LAYOUT_DIRECTION_LTR  # seats and cards never mirror
	page.add_child(table)
	hud.build_table(table)
	table.resized.connect(layout.snap_place)
	hud.build_status(page)
	var hand_area := Control.new()
	hand_area.custom_minimum_size = Vector2(0, layout.hand_area_h())
	hand_area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hand_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(hand_area)
	layout.hand_area = hand_area
	hand_area.item_rect_changed.connect(layout.snap_place)  # it can move without changing size
	hud.build_actions(page)
	scroll.resized.connect(func() -> void: _layout.call_deferred())
	page.minimum_size_changed.connect(_on_page_grew)
	fx_layer = _layer()
	fx_layer.z_index = 90
	sheet_layer = _layer()
	sheet_layer.layout_direction = I18n.direction()
	sheet_layer.z_index = 100
	step_timer = Timer.new()
	step_timer.one_shot = true
	step_timer.timeout.connect(_on_step)
	add_child(step_timer)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func _layout() -> void:
	_fit_page()
	render()


## Larger text was switched: pick the card sizes again.
func _on_page_grew() -> void:
	if layout.fitted_large != Display.large_text:
		layout.fitted_large = Display.large_text
		_layout.call_deferred()


## The page fills the visible height, so the table grows into spare room and the
## hand and buttons sit at the bottom of the screen.
func _fit_page() -> void:
	if scroll == null or margin == null:
		return
	margin.custom_minimum_size.y = maxf(0.0, scroll.size.y)


# ── flow ────────────────────────────────────────────────────────────────────
func seat_name(s: int) -> String:
	return R.seat_word(s)


func hearts_taken(s: int) -> int:
	return R.count_suit(won[s], R.HEART)


func points_now(s: int) -> int:
	return R.trick_points(won[s])


func first_trick() -> bool:
	return seen.size() < 4


func deal() -> void:
	if step_timer != null:
		step_timer.stop()
	practice = false
	if R.winner(scores, target) >= 0:
		_finish()
		return
	var d := R.deck()
	if next_seed >= 0:
		rng.seed = next_seed
		next_seed = -1
	else:
		rng.randomize()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	hands = [[], [], [], []]
	for i in 52:
		hands[i % 4].append(d[i])
	pass_dir = R.pass_dir(hand_no - 1)
	_open_hand()


## The deal is made: three cards to pass, or straight to play when everyone keeps theirs.
func _open_hand() -> void:
	layout.settle()
	hand_log = HandLog.fresh(hands, pass_dir)
	hands[0] = R.sorted_hand(hands[0])
	won = [[], [], [], []]
	trick = []
	seen = []
	voids = [[], [], [], []]
	broken = false
	queen_taker = -1
	pass_pick = []
	received = []
	result = {}
	selected = -1
	hint_card = -1
	why_text = ""
	undo_stack = []
	note = ""
	moon_noted = -1
	if pass_dir == R.HOLD:
		_start_play()
		note = I18n.t("Keep your cards this hand.")
	else:
		phase = "pass"
		turn = 0
	persist()
	render()
	motion.stagger_in(_hand_faces())
	_pump()


## The hand just played, dealt again with the same cards and the same passing direction.
## Practice: it changes no score and no record.
func replay_deal() -> void:
	if phase != "hand_end" or hand_log.is_empty():
		return
	sheets.close_sheets()
	practice = true
	hands = hand_log["hands"].duplicate(true)
	pass_dir = hand_log["dir"]
	_open_hand()


func _start_play() -> void:
	phase = "play"
	leader = R.first_leader(hands)
	turn = leader


func _hand_faces() -> Array:
	var out: Array = []
	for c in hands[0]:
		out.append(face(c))
	return out


func new_game() -> void:
	scores = [0, 0, 0, 0]
	hand_no = 1
	game_recorded = false
	if next_target > 0:
		target = next_target
		next_target = 0
	deal()


## The length of a game, 100 or 50 points. A game that is already past the new length, or over,
## is never cut short: the change then waits for the next game.
func set_length(points: int) -> void:
	if not points in TARGETS:
		return
	next_target = 0
	if points != target:
		if R.winner(scores, target) >= 0 or scores.max() >= points:
			next_target = points
		else:
			target = points
	persist()
	render()


func chosen_length() -> int:
	return next_target if next_target > 0 else target


func toggle_pass(c: int) -> void:
	if phase != "pass" or not c in hands[0]:
		return
	if c in pass_pick:
		pass_pick.erase(c)
	elif pass_pick.size() < R.PASS_COUNT:
		pass_pick.append(c)
	else:
		motion.shake(face(c), 6.0)
		Feedback.play("error", self)
		note = I18n.t("Three cards are picked. Tap one to put it back.")
		render()
		return
	hint_card = -1
	note = ""
	Feedback.play("tap", self)
	render()


func confirm_pass() -> void:
	if phase != "pass" or pass_pick.size() != R.PASS_COUNT:
		return
	var passes: Array = [pass_pick.duplicate(), [], [], []]
	for s in [1, 2, 3]:
		passes[s] = AI.choose_pass(hands[s])
	HandLog.set_passes(hand_log, passes)
	for s in 4:
		for c in passes[s]:
			hands[s].erase(c)
	for s in 4:
		hands[R.pass_target(s, pass_dir)].append_array(passes[s])
	var from := 0  # who passed to you
	for s in 4:
		if R.pass_target(s, pass_dir) == 0:
			from = s
	received = passes[from].duplicate()
	hands[0] = R.sorted_hand(hands[0])
	pass_pick = []
	hint_card = -1
	if coach_step == 0:
		coach_step = 1
	_start_play()
	note = I18n.t("Three cards came from %s.") % seat_name(from)
	undo_stack = []  # passing can't be undone: you have seen the cards you got
	Feedback.play("place", self)
	persist()
	render()
	if not reduced_motion:
		for c in received:
			motion.pulse(face(c), 1.06)
	_pump()


func tap_card(c: int) -> void:
	if phase == "pass":
		toggle_pass(c)
		return
	if phase != "play" or turn != 0 or not c in hands[0]:
		return
	var why := R.illegal_reason(hands[0], trick, broken, first_trick(), c)
	if why != "":
		motion.shake(face(c), 6.0)
		Feedback.play("error", self)
		note = why
		render()
		return
	if selected == c:
		play_human(c)
		return
	selected = c
	Feedback.play("tap", self)
	render()


func play_selected() -> void:
	if selected >= 0:
		play_human(selected)


func play_human(c: int) -> void:
	if phase != "play" or turn != 0 or not c in R.legal(hands[0], trick, broken, first_trick()):
		return
	_push_undo()
	hint_card = -1
	received = []
	_play(0, c)
	if coach_step == 1:
		coach_step = 2
	persist()
	render()
	_pump()


func _play(seat: int, c: int, code: String = "") -> void:
	HandLog.add_card(hand_log, code)
	# The moon line is a one-off: it clears when the next card lands.
	if moon_noted >= 0 and note == _moon_line(moon_noted):
		note = ""
	if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[seat]:
		voids[seat].append(R.suit(trick[0]))
	if R.suit(c) == R.HEART and not broken:
		broken = true
		note = I18n.t("Hearts are broken.")
	hands[seat].erase(c)
	trick.append(c)
	seen.append(c)
	selected = -1
	Feedback.play("place", self)
	if trick.size() == 4:
		phase = "trick"
		var w := R.seat_of(leader, R.winning_index(trick))
		var pts := R.trick_points(trick)
		if pts == 0:
			note = won_by(w)
		elif pts == 1:
			note = I18n.t("%s took %d point.") % [seat_name(w), pts]
		else:
			note = I18n.t("%s took %d points.") % [seat_name(w), pts]
	else:
		turn = R.next_seat(seat)
		if turn == 0 and note == "":
			note = I18n.t("Your turn.")


func won_by(seat: int) -> String:
	return I18n.t("You won the trick.") if seat == 0 else I18n.t("%s won the trick.") % seat_name(seat)


## The last trick collected this hand, {} before the first.
func last_trick() -> Dictionary:
	return hand_log["tricks"].back() if not hand_log.is_empty() and not hand_log["tricks"].is_empty() else {}


## Clears a finished trick to its winner and moves on.
func collect() -> void:
	if phase != "trick":
		return
	var w := R.seat_of(leader, R.winning_index(trick))
	for c in trick:
		if R.points_of(c) > 0:
			won[w].append(c)
	if R.QUEEN_SPADES in trick:
		queen_taker = w
	HandLog.add_trick(hand_log, trick, leader, w)
	layout.collect(trick.duplicate(), w)
	trick = []
	leader = w
	turn = w
	if coach_step == 2:
		coach_step = 3
	if hands[0].is_empty():
		_end_hand()
		return
	phase = "play"
	note = I18n.t("Your lead.") if w == 0 else I18n.t("%s leads.") % seat_name(w)
	_check_moon()
	persist()
	render()


## Names the seat that has every point so far, once per hand (moon watch).
func _check_moon() -> void:
	var m: int = R.moon_watch(won)
	if m < 0 or moon_noted >= 0:
		return
	moon_noted = m
	note = _moon_line(m)


func _moon_line(s: int) -> String:
	return I18n.t("You have every point so far.") if s == 0 else I18n.t("%s has every point so far.") % seat_name(s)


func _end_hand() -> void:
	var taken := [points_now(0), points_now(1), points_now(2), points_now(3)]
	result = R.score_hand(taken)
	result["before"] = scores.duplicate()
	result["taken"] = taken
	phase = "hand_end"
	undo_stack = []
	if not practice:
		_count_hand(taken)
	persist()
	render()
	if not motion.reduced_motion and int(result["delta"][0]) == 0:
		motion.sweep([hud.plaques[0]["box"]], GOLD)
	sheets.show_hand(result)


## The finished hand joins the score and the records; at the target so does the game.
func _count_hand(taken: Array) -> void:
	for s in 4:
		scores[s] = clampi(int(scores[s]) + int(result["delta"][s]), 0, 5000)
	if result["moon"] == 0:
		moons += 1
	if taken[0] == 0:
		clean_hands += 1
	hand_no += 1
	if R.winner(scores, target) >= 0:
		_record_game()


func _record_game() -> void:
	if game_recorded:
		return
	game_recorded = true
	games_played = mini(games_played + 1, 100000)
	if R.winner(scores, target) == 0:
		games_won = mini(games_won + 1, games_played)
	review.record_completion(maxi(games_played, review.completions() + 1))


## The game is over. Recorded here as well: a game saved by 1.0.1 can reach its end without a
## last hand, when the length was changed to one that a player had already passed.
func _finish() -> void:
	practice = false
	_record_game()
	phase = "finished"
	persist()
	render()
	if not instant and is_inside_tree():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


## The one place for the system review request: a finished game, saved, nothing moving.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, phase == "finished")


func next_hand() -> void:
	sheets.close_sheets()
	if R.winner(scores, target) >= 0:
		_finish()
		sheets.show_win()
		return
	deal()


# ── computer steps ──────────────────────────────────────────────────────────
## Runs computer turns: at once in tests, one per timer tick in play.
func _pump() -> void:
	if instant:
		var guard := 0
		while _auto_delay() >= 0.0 and guard < 400:
			guard += 1
			_auto_step()
		render()
		return
	if step_timer == null or not step_timer.is_stopped():
		return
	var d := _auto_delay()
	if d >= 0.0:
		step_timer.start(maxf(d, 0.05))


func _on_step() -> void:
	if sheets.is_open():  # the table waits while you read
		step_timer.start(0.3)
		return
	_auto_step()
	render()
	_pump()


## Seconds before the next computer step, or -1 when the player must act.
func _auto_delay() -> float:
	match phase:
		"play":
			return AI_PLAY_S if turn != 0 else -1.0
		"trick":
			return TRICK_PAUSE_S
	return -1.0


func _auto_step() -> void:
	match phase:
		"play":
			if turn != 0:
				var pick: Dictionary = AI.choose(context(turn))
				_play(turn, pick["card"], pick["code"])
				persist()
		"trick":
			collect()


func context(seat: int) -> Dictionary:
	return {"hand": hands[seat], "seat": seat, "trick": trick, "leader": leader, "first": first_trick(),
		"broken": broken, "seen": seen, "voids": voids, "won": won}


# ── hint and undo ───────────────────────────────────────────────────────────
func hint() -> void:
	if phase == "pass":
		pass_pick = AI.choose_pass(hands[0])
		var names: Array = pass_pick.map(func(c: int) -> String: return R.name_card(c))
		why_text = I18n.t("Pass: %s, %s, %s.") % names + " " + (I18n.t("The queen of spades costs 13 points.") if R.QUEEN_SPADES in pass_pick
			else I18n.t("These cards are the most likely to cost you points."))
		note = I18n.t("Hint: pass the three raised cards.")
	elif phase == "play" and turn == 0:
		var p: Dictionary = AI.choose(context(0))
		hint_card = p["card"]
		selected = hint_card
		why_text = I18n.t("Play: %s.") % R.name_card(hint_card) + " " + HandLog.why_text(p["code"])
		note = I18n.t("Hint: %s.") % R.name_card(hint_card)
	else:
		return
	Feedback.play("chime", self)
	render()


func _push_undo() -> void:
	undo_stack.append(hand_snapshot())
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and (phase == "play" or phase == "trick")


func undo() -> void:
	if not can_undo():
		return
	step_timer.stop()
	var snap: Dictionary = undo_stack.pop_back()
	layout.settle()
	_restore_hand(snap)
	note = I18n.t("Undone.")
	persist()
	Feedback.play("page", self)
	render()
	_pump()


# ── render ──────────────────────────────────────────────────────────────────
func status_text() -> String:
	if phase == "finished":
		var w := R.winner(scores, target)
		return I18n.t("%s won with %d.") % [seat_name(w), scores[w]]
	if coach_step < COACH.size():
		var step_phase: String = ["pass", "play", "play"][coach_step]
		if phase == step_phase and (coach_step != 1 or turn == 0):
			return I18n.t(COACH[coach_step])
	if phase == "pass":
		if note != "":
			return note
		if pass_dir == R.ACROSS:
			return I18n.t("Pass three cards across to North.")
		return I18n.t("Pass three cards to %s.") % seat_name(R.pass_target(0, pass_dir))
	if phase == "hand_end":
		return I18n.t("Hand over.")
	if note == "" and phase == "trick":
		return won_by(R.seat_of(leader, R.winning_index(trick)))
	return note if note != "" else (I18n.t("Your turn.") if turn == 0 else I18n.t("%s to play.") % seat_name(turn))


func render() -> void:
	if not is_inside_tree() or hud == null or not hud.built:
		return
	hud.render()
	layout.fit()
	layout.place_all()


func face(c: int) -> CardFace:
	if faces.has(c):
		return faces[c]
	var f := CardFace.new()
	f.setup(R.RANKS[R.rank(c)], R.SUITS[R.suit(c)], look)
	f.accessibility_name = R.card_name(c)  # the kit's own name is English only
	f.tooltip_text = f.accessibility_name
	f.pressed.connect(tap_card.bind(c))
	table.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	QaHooks.reset(self, seed_value)


func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)
