extends Control
## Euchre Table: flow, state and persistence. Rules live in rules.gd, the computer
## players in ai.gd, card positions in table.gd and sheets in sheets.gd.
## Identity: lakehouse night, navy felt, ivory cards, amber and pine. See ../DESIGN.md.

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
const FELT := Color("#1E2B45")
const FELT_DEEP := Color("#141D31")
const IVORY := Color("#FBF7EE")
const INK := Color("#1C2230")
const AMBER := Color("#E8A93C")
const CARD_RED := Color("#B3261E")
const CARD_BLUE := Color("#1F5AA6")
const CARD_GREEN := Color("#2E6B3A")
const CARD_BACK := Color("#2D4370")

const SAVE := "user://euchre_v1.json"
const TARGETS := [10, 5]
const AI_CALL_S := 0.6
const AI_PLAY_S := 0.55
const TRICK_PAUSE_S := 0.9
const UNDO_DEPTH := 30
const COACH := [
	"Order up makes this card's suit trump. Or pass.",
	"Follow suit. Trump beats every other suit.",
	"Your side needs 3 of the 5 tricks.",
]

# ── state ───────────────────────────────────────────────────────────────────
var scores: Array = [0, 0]
var dealer := 3
var hand_no := 1
var hands: Array = [[], [], [], []]
var kitty: Array = []  # cards in no hand and not played
var up := -1  # the turned card
var trump := -1
var maker := -1
var alone_seat := -1
var go_alone := false  # your Alone switch while calling
var tricks: Array = [0, 0, 0, 0]
var trick: Array = []
var trick_seats: Array = []
var leader := 0
var turn := 0
var seen: Array = []
var voids: Array = [[], [], [], []]
var phase := "call1"  # call1, call2, discard, play, trick, hand_end, finished
var result: Dictionary = {}
var target := 10
var next_target := 0  # a length chosen while this game is past it: it starts with the next game
var practice := false  # the same deal played again; it changes no score and no record
var hand_log: Dictionary = {}  # the deal, calls and tricks of this hand (hand_log.gd)
var lang := ""  # the chosen language; "" follows the device
var review := ReviewBridge.new()
var selected := -1
var hint_card := -1
var hint_call: Variant = null  # "order", "pass" or a suit index after a calling hint
var why_text := ""
var note := ""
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
var euchres := 0
var marches := 0
var game_recorded := false
var pending_hand: Variant = null
var last_trick: Dictionary = {}  # {cards, seats, winner} of the last trick collected this hand
var ledger: Array = []  # one entry per finished hand of this game, oldest first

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
	f_title = Look.font("res://fonts/Literata-Variable.ttf", 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/Literata-Variable.ttf", 800, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/Nunito-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Nunito-Variable.ttf", 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for locale %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	look = {
		"paper": IVORY, "ink": INK, "red": CARD_RED, "blue": CARD_BLUE, "green": CARD_GREEN,
		"back": CARD_BACK, "back_ink": Color("#D3DCEE"), "edge": Color(0, 0, 0, 0.3), "select": AMBER,
		"font": f_num, "radius": 8, "four_color": four_colour,
	}


# ── persistence ─────────────────────────────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var sc: Variant = s.get("scores")
	if sc is Array and sc.size() == 2 and SaveCheck.int_in(sc[0], 0, 99) != null and SaveCheck.int_in(sc[1], 0, 99) != null:
		scores = [int(sc[0]), int(sc[1])]
	dealer = SaveCheck.int_or(s.get("dealer"), 0, 3, 3)
	hand_no = SaveCheck.int_or(s.get("hand_no"), 1, 999, 1)
	var tg: Variant = s.get("target", 10)
	target = int(tg) if SaveCheck.is_num(tg) and int(tg) in TARGETS else 10
	var nt: Variant = s.get("next_target", 0)
	next_target = int(nt) if SaveCheck.is_num(nt) and int(nt) in TARGETS else 0
	var c: Variant = s.get("coach", 0 if s.is_empty() else COACH.size())
	coach_step = clampi(int(c), 0, COACH.size()) if SaveCheck.is_num(c) else COACH.size()
	reduced_motion = SaveCheck.flag(s.get("reduced_motion"))
	four_colour = SaveCheck.flag(s.get("four_colour"))
	games_played = SaveCheck.int_or(s.get("games_played", 0), 0, 100000, 0)
	games_won = SaveCheck.int_or(s.get("games_won", 0), 0, games_played, 0)
	euchres = SaveCheck.int_or(s.get("euchres", 0), 0, 100000, 0)
	marches = SaveCheck.int_or(s.get("marches", 0), 0, 100000, 0)
	game_recorded = SaveCheck.flag(s.get("game_recorded"))
	pending_hand = s.get("hand")
	ledger = SaveCheck.ledger(s.get("ledger"))
	var l: Variant = s.get("lang", "")
	lang = l if l is String and I18n.is_known(l) else ""


func hand_snapshot() -> Dictionary:
	if not phase in SaveCheck.PHASES:
		return {}
	return {"hands": hands.duplicate(true), "kitty": kitty.duplicate(), "up": up, "trump": trump,
		"maker": maker, "alone": alone_seat, "go_alone": go_alone, "tricks": tricks.duplicate(),
		"trick": trick.duplicate(), "trick_seats": trick_seats.duplicate(), "leader": leader,
		"turn": turn, "seen": seen.duplicate(), "voids": voids.duplicate(true), "phase": phase,
		"last_trick": last_trick.duplicate(true), "practice": practice, "log": hand_log.duplicate(true)}


## Puts back a hand saved by hand_snapshot(). Any doubt returns false and a fresh hand is dealt.
func _restore_hand(saved: Variant) -> bool:
	var h := SaveCheck.hand(saved)
	if h.is_empty() or (R.winner(scores, target) >= 0 and not h["practice"]):
		return false
	hands = h["hands"]
	kitty = h["kitty"]
	up = h["up"]
	trump = h["trump"]
	maker = h["maker"]
	alone_seat = h["alone"]
	go_alone = h["go_alone"]
	tricks = h["tricks"]
	trick = h["trick"]
	trick_seats = h["trick_seats"]
	seen = h["seen"]
	voids = h["voids"]
	last_trick = h["last_trick"]
	leader = h["leader"]
	turn = h["turn"]
	phase = h["phase"]
	practice = h["practice"]
	hand_log = h["log"]
	selected = -1
	hint_card = -1
	hint_call = null
	note = I18n.t("Welcome back. Your hand is as you left it.")
	return true


func persist() -> void:
	save_data({"scores": scores, "dealer": dealer, "hand_no": hand_no, "target": target,
		"coach": coach_step, "reduced_motion": reduced_motion, "four_colour": four_colour,
		"games_played": games_played, "games_won": games_won, "euchres": euchres, "marches": marches,
		"game_recorded": game_recorded, "hand": hand_snapshot(), "ledger": ledger.duplicate(true),
		"next_target": next_target, "lang": lang})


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
	Look.texture_layer(self, Look.grain(FELT_DEEP, 0.08, 128, 17))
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
	hand_area.resized.connect(layout.snap_place)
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
	return I18n.t(["You", "West", "Partner", "East"][s])


func calling() -> bool:
	return phase == "call1" or phase == "call2"


## True when the dealer must name trump (everyone passed twice before).
func stuck() -> bool:
	return phase == "call2" and turn == dealer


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
	dealer = R.next_seat(dealer)
	hands = [[], [], [], []]
	for i in R.HAND_SIZE * 4:
		hands[(dealer + 1 + i) % 4].append(d[i])
	kitty = d.slice(R.HAND_SIZE * 4)
	_open_hand()


## The deal is made: the calling starts left of the dealer.
func _open_hand() -> void:
	hand_log = HandLog.fresh(hands, kitty, dealer)
	up = kitty[0]
	trump = -1
	maker = -1
	alone_seat = -1
	go_alone = false
	hands[0] = R.sorted_hand(hands[0])
	tricks = [0, 0, 0, 0]
	trick = []
	trick_seats = []
	last_trick = {}
	seen = []
	voids = [[], [], [], []]
	turn = R.next_seat(dealer)
	leader = turn
	phase = "call1"
	result = {}
	selected = -1
	hint_card = -1
	hint_call = null
	why_text = ""
	undo_stack = []
	note = ""
	hud.clear_stamps()
	persist()
	render()
	motion.stagger_in(_hand_faces())
	_pump()


## The hand just played, dealt again with the same cards and dealer. Practice: it changes no
## score, no record and not the list of hands.
func replay_deal() -> void:
	if phase != "hand_end" or hand_log.is_empty():
		return
	sheets.close_sheets()
	practice = true
	hands = hand_log["hands"].duplicate(true)
	kitty = hand_log["kitty"].duplicate()
	dealer = hand_log["dealer"]
	_open_hand()


func _hand_faces() -> Array:
	var out: Array = []
	for c in hands[0]:
		out.append(face(c))
	return out


func new_game() -> void:
	scores = [0, 0]
	hand_no = 1
	dealer = 3
	game_recorded = false
	ledger = []
	if next_target > 0:
		target = next_target
		next_target = 0
	deal()


## The length of a game, 10 or 5 points. A game that is already past the new length, or over,
## is never cut short: the change then waits for the next game.
func set_length(points: int) -> void:
	if not points in TARGETS:
		return
	next_target = 0
	if points != target:
		if R.winner(scores, target) >= 0 or maxi(int(scores[0]), int(scores[1])) >= points:
			next_target = points
		else:
			target = points
	persist()
	render()


func chosen_length() -> int:
	return next_target if next_target > 0 else target


func toggle_alone() -> void:
	if not calling() or turn != 0:
		return
	go_alone = not go_alone
	Feedback.play("tap", self)
	render()


## You pass in either calling round (not when you are the stuck dealer).
func pass_call() -> void:
	if not calling() or turn != 0 or stuck():
		return
	_push_undo()
	note = I18n.t("You passed.")
	_clear_hint()
	_coach_after_call()
	_pass(0)


## Round one: you order the dealer to pick up the turned card.
func order_up() -> void:
	if phase != "call1" or turn != 0:
		return
	_push_undo()
	_clear_hint()
	_coach_after_call()
	_make_call(0, R.suit(up), go_alone)


## Round two: you name a suit other than the turned one.
func name_suit(s: int) -> void:
	if phase != "call2" or turn != 0 or s < 0 or s > 3 or s == R.suit(up):
		return
	_push_undo()
	_clear_hint()
	_coach_after_call()
	_make_call(0, s, go_alone)


func _clear_hint() -> void:
	hint_call = null
	hint_card = -1


func _coach_after_call() -> void:
	if coach_step == 0:
		coach_step = 1


func _pass(seat: int) -> void:
	HandLog.add_call(hand_log, seat, -1, false)
	if seat == dealer:
		# Round one ends with the dealer; round two never reaches here (the dealer is stuck).
		phase = "call2"
		turn = R.next_seat(dealer)
		note = I18n.t("You turned it down.") if dealer == 0 else I18n.t("%s turned it down.") % seat_name(dealer)
	else:
		turn = R.next_seat(seat)
		if seat != 0:
			note = I18n.t("%s passed.") % seat_name(seat)
	persist()
	render()
	_pump()


func _make_call(seat: int, s: int, alone: bool) -> void:
	var round1 := phase == "call1"
	trump = s
	maker = seat
	alone_seat = seat if alone else -1
	go_alone = false
	HandLog.add_call(hand_log, seat, s, alone)
	note = call_line(seat, s, alone)
	if round1:
		if R.active(dealer, alone_seat):
			kitty.erase(up)
			hands[dealer].append(up)
			if dealer == 0:
				hands[0] = R.sorted_hand(hands[0], trump)
				phase = "discard"
				turn = 0
				note = I18n.t("Pick a card to discard.")
				Feedback.play("place", self)
				persist()
				render()
				return
			var drop := AI.choose_discard(hands[dealer], trump)
			hands[dealer].erase(drop)
			kitty.append(drop)
	Feedback.play("place", self)
	_start_play()


## Who named which trump, in words.
func call_line(seat: int, s: int, alone: bool) -> String:
	if seat == 0:
		return (I18n.t("You named %s and go alone.") if alone else I18n.t("You named %s.")) % R.suit_word(s)
	return (I18n.t("%s named %s and goes alone.") if alone else I18n.t("%s named %s.")) % [seat_name(seat), R.suit_word(s)]


## You, as dealer, drop one of six cards.
func discard(c: int) -> void:
	if phase != "discard" or dealer != 0 or not c in hands[0]:
		return
	_push_undo()
	hands[0].erase(c)
	kitty.append(c)
	_clear_hint()
	note = I18n.t("Discarded: %s.") % R.name_card(c)
	_start_play()


func _start_play() -> void:
	hands[0] = R.sorted_hand(hands[0], trump)
	leader = R.first_leader(dealer, alone_seat)
	turn = leader
	phase = "play"
	selected = -1
	persist()
	render()
	_pump()


func tap_card(c: int) -> void:
	if not c in hands[0] or turn != 0:
		return
	if phase == "discard":
		if selected == c:
			discard(c)
			return
		selected = c
		Feedback.play("tap", self)
		render()
		return
	if phase != "play":
		return
	var why := R.illegal_reason(hands[0], trick, trump, c)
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
	if selected < 0:
		return
	if phase == "discard":
		discard(selected)
	else:
		play_human(selected)


func play_human(c: int) -> void:
	if phase != "play" or turn != 0 or not c in R.legal(hands[0], trick, trump):
		return
	_push_undo()
	hint_card = -1
	_play(0, c)
	if coach_step == 1:
		coach_step = 2
	persist()
	render()
	_pump()


func _play(seat: int, c: int, code: String = "") -> void:
	HandLog.add_card(hand_log, code)
	if not trick.is_empty():
		var led := R.eff_suit(trick[0], trump)
		if R.eff_suit(c, trump) != led and not led in voids[seat]:
			voids[seat].append(led)
	hands[seat].erase(c)
	trick.append(c)
	trick_seats.append(seat)
	seen.append(c)
	selected = -1
	Feedback.play("place", self)
	if trick.size() == R.players_in(alone_seat):
		phase = "trick"
		var w := trick_winner()
		note = I18n.t("You won the trick.") if w == 0 else I18n.t("%s won the trick.") % seat_name(w)
	else:
		turn = R.next_active(seat, alone_seat)
		if turn == 0:
			note = I18n.t("Your turn.")


func trick_winner() -> int:
	return trick_seats[R.winning_index(trick, trump)] if not trick.is_empty() else -1


## True when a trick was collected this hand, so the last-trick peek has something to show.
func can_peek() -> bool:
	return not last_trick.is_empty()


func tricks_played() -> int:
	var n := 0
	for t in tricks:
		n += int(t)
	return n


## Clears a finished trick to its winner and moves on.
func collect() -> void:
	if phase != "trick":
		return
	var w := trick_winner()
	tricks[w] += 1
	last_trick = {"cards": trick.duplicate(), "seats": trick_seats.duplicate(), "winner": w}
	HandLog.add_trick(hand_log, trick, trick_seats, w)
	layout.collect(trick.duplicate(), w)
	trick = []
	trick_seats = []
	leader = w
	turn = w
	if coach_step == 2:
		coach_step = 3
	if tricks_played() == R.HAND_SIZE:
		_end_hand()
		return
	phase = "play"
	note = I18n.t("Your lead.") if w == 0 else I18n.t("%s leads.") % seat_name(w)
	persist()
	render()


func _end_hand() -> void:
	result = R.score_hand(tricks, maker, alone_seat >= 0)
	var before := scores.duplicate()
	if not practice:
		for t in 2:
			scores[t] = clampi(int(scores[t]) + int(result["delta"][t]), 0, 99)
	result["before"] = before
	result["tricks"] = tricks.duplicate()
	result["maker"] = maker
	result["trump"] = trump
	result["alone"] = alone_seat
	phase = "hand_end"
	undo_stack = []
	if not practice:
		_count_hand()
	persist()
	render()
	hud.stamp_hand(result)
	sheets.show_hand(result)


## The finished hand joins the list and the records; at the target so does the game.
func _count_hand() -> void:
	ledger.append({"hand": hand_no, "trump": trump, "maker_team": int(result["maker_team"]),
		"alone": alone_seat >= 0, "delta": [int(result["delta"][0]), int(result["delta"][1])]})
	if ledger.size() > SaveCheck.LEDGER_MAX:
		ledger = ledger.slice(ledger.size() - SaveCheck.LEDGER_MAX)
	if result["euchred"] and int(result["maker_team"]) == 1:
		euchres += 1
	if result["march"] and int(result["maker_team"]) == 0:
		marches += 1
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
## last hand, when the length was changed to one that a side had already passed.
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
		"call1", "call2":
			return AI_CALL_S if turn != 0 else -1.0
		"play":
			return AI_PLAY_S if turn != 0 else -1.0
		"trick":
			return TRICK_PAUSE_S
	return -1.0


func _auto_step() -> void:
	match phase:
		"call1":
			if turn != 0:
				var c: Dictionary = AI.round1(hands[turn], turn, dealer, up)
				if c["call"]:
					_make_call(turn, R.suit(up), c["alone"])
				else:
					_pass(turn)
		"call2":
			if turn != 0:
				var c: Dictionary = AI.round2(hands[turn], turn, R.suit(up), turn == dealer)
				if c["call"]:
					_make_call(turn, c["suit"], c["alone"])
				else:
					_pass(turn)
		"play":
			if turn != 0:
				var pick: Dictionary = AI.choose(context(turn))
				_play(turn, pick["card"], pick["code"])
				persist()
		"trick":
			collect()


func context(seat: int) -> Dictionary:
	return {"hand": hands[seat], "seat": seat, "trick": trick, "trick_seats": trick_seats, "trump": trump,
		"maker": maker, "alone": alone_seat, "tricks": tricks, "seen": seen, "voids": voids}


# ── hint and undo ───────────────────────────────────────────────────────────
func hint() -> void:
	if turn != 0:
		return
	match phase:
		"call1":
			var h: Dictionary = AI.round1(hands[0], 0, dealer, up)
			hint_call = "order" if h["call"] else "pass"
			go_alone = h["alone"]
			why_text = (I18n.t("Order up.") if h["call"] else I18n.t("Pass.")) + " " + str(h["reason"])
			note = I18n.t("Hint: order up.") if h["call"] else I18n.t("Hint: pass.")
		"call2":
			var h: Dictionary = AI.round2(hands[0], 0, R.suit(up), stuck())
			hint_call = int(h["suit"]) if h["call"] else "pass"
			go_alone = h["alone"]
			why_text = (I18n.t("Name %s.") % R.suit_word(h["suit"]) if h["call"] else I18n.t("Pass.")) + " " + str(h["reason"])
			note = I18n.t("Hint: name %s.") % R.suit_word(h["suit"]) if h["call"] else I18n.t("Hint: pass.")
		"discard":
			hint_card = AI.choose_discard(hands[0], trump)
			selected = hint_card
			why_text = I18n.t("Discard: %s. Keep trumps and aces, and try to empty a suit.") % R.name_card(hint_card)
			note = I18n.t("Hint: discard %s.") % R.name_card(hint_card)
		"play":
			var p: Dictionary = AI.choose(context(0))
			hint_card = p["card"]
			selected = hint_card
			why_text = I18n.t("Play: %s.") % R.name_card(hint_card) + " " + str(p["reason"])
			note = I18n.t("Hint: %s.") % R.name_card(hint_card)
		_:
			return
	Feedback.play("chime", self)
	render()


func can_hint() -> bool:
	return turn == 0 and phase in ["call1", "call2", "discard", "play"] and R.active(0, alone_seat)


func _push_undo() -> void:
	undo_stack.append(hand_snapshot())
	if undo_stack.size() > UNDO_DEPTH:
		undo_stack.pop_front()


func can_undo() -> bool:
	return not undo_stack.is_empty() and phase in SaveCheck.PHASES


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
		var w := maxi(R.winner(scores, target), 0)
		return I18n.t("%s won %d–%d.") % [I18n.t("Your team") if w == 0 else I18n.t("Them"), scores[w], scores[1 - w]]
	var coached: bool = turn == 0 and phase == ("call1" if coach_step == 0 else "play")
	if coach_step < COACH.size() and coached:
		return I18n.t(COACH[coach_step])
	match phase:
		"call1", "call2":
			if turn != 0:
				return I18n.t("%s is deciding.") % seat_name(turn)
			if hint_call != null or note == I18n.t("Undone."):
				return note
			if stuck():
				return I18n.t("Everyone passed: you must name trump.")
			return I18n.t("Order up or pass.") if phase == "call1" else I18n.t("Name trump or pass.")
		"discard":
			return note if hint_card >= 0 else I18n.t("Pick a card to discard.")
		"hand_end":
			return I18n.t("Hand over.")
	if not R.active(0, alone_seat) and phase == "play":
		return I18n.t("Partner is going alone. You sit out.")
	if note != "":
		return note
	return I18n.t("Your turn.") if turn == 0 else I18n.t("%s to play.") % seat_name(turn)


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
	f.pressed.connect(tap_card.bind(c))
	table.add_child(f)
	faces[c] = f
	return f


# ── QA hooks (tools/qa_shot.gd, store capture) ──────────────────────────────
func qa_reset(seed_value: int) -> void:
	QaHooks.reset(self, seed_value)


func qa_mode(mode: String) -> void:
	QaHooks.run(self, mode)
