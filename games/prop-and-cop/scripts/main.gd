extends Control
## Prop & Cop: the game's state and flow. The rules are hand.gd, the other players brain.gd; window_view.gd,
## table_view.gd, hand_view.gd, ticket.gd and cards.gd draw; screen.gd builds the screen, fit.gd sizes it, every
## sentence is in words.gd and the sheets in sheets.gd. See ../DESIGN.md.

const Hand = preload("res://scripts/hand.gd")
const Brain = preload("res://scripts/brain.gd")
const Cards = preload("res://scripts/cards.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const FIRST_SEED := 797  # the very first deal: see DESIGN.md › First 30 seconds
const PAUSE := 0.55  # seconds one of the others takes
const LOOK_AT_TRICK := 1.15  # seconds a finished trick stays before somebody else leads
const GUARD := 0.5  # seconds in which a second tap does nothing, when the buttons have just changed their meaning
const THINK_MS := 7  # milliseconds of thinking in one frame

var data: Dictionary = {}  # see save.gd
var game  # hand.gd
var said := ""  # a hint, for words.gd: "bid 3 52 60"
var advised := -1  # the card the hint names
var advised_bid := -1  # the bid or the suit it names
var refused := false  # a card was touched that may not be played
var peek := false  # the last trick is shown again
var instant := false  # no waiting for animation (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var window_view
var table_view
var hand_view
var tickets: Array = []
var title: Label
var sentence: Label
var header_row: Control
var sentence_row: Control
var action_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var score_btn: Button
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var back_btn: Button
var last_btn: Button
var go_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _run := 0  # raised with every new hand and every step back: what waits for an older one stops
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _guarded := 0  # until when the buttons are deaf, in ms


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


func _exit_tree() -> void:
	_run += 1


func _process(_delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its hand.
func _adopt(d: Dictionary) -> void:
	_run += 1
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_forget()
	game = Hand.from_dict(data["hand"])
	if game == null:
		if is_new():
			_deal(FIRST_SEED, 3, false)
		else:
			_deal(_chance(), _chance())
	rebuild()
	if game.phase == "over":
		_count_up()
		render()
	else:
		_others()


## Nothing has been played on this device yet.
func is_new() -> bool:
	return int(data["played"]) == 0 and int(data["hand_no"]) == 0 and int(data["deals"][0]) == 0


func is_first_hand() -> bool:
	return int(data["played"]) == 0 and int(data["hand_no"]) == 0 and game.seed_value == FIRST_SEED and game.dealer == 3


func persist() -> void:
	data["hand"] = game.to_dict()
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its hand.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


## A seed from the device's own source of chance.
static func _chance() -> int:
	return Crypto.new().generate_random_bytes(6).decode_u32(0) * 65536 + Crypto.new().generate_random_bytes(2).decode_u16(0)


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The hand stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Cards.four_colors = bool(data["four_colors"])
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render()
	_fit_page()


func _fonts() -> void:
	# A word must come from one font: Limelight has Latin letters only, and not all of them.
	var poster := Look.font("res://fonts/Limelight-Regular.ttf", 400)
	f_num = Look.font("res://fonts/Commissioner-Variable.ttf", 800)
	f_title = poster if Screen.poster_speaks(TranslationServer.get_locale()) else Look.font("res://fonts/Commissioner-Variable.ttf", 800)
	f_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render()


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or go_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, go_btn.text, tickets.size(), f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── hands and journeys ──────────────────────────────────────────────────────
func _forget() -> void:
	said = ""
	advised = -1
	advised_bid = -1
	refused = false
	peek = false


## The chosen first deal is not `by_chance`, so the score sheet does not count it.
func _deal(seed_: int, dealer: int, by_chance: bool = true) -> void:
	_run += 1
	_forget()
	game = Hand.deal(seed_, dealer, bool(data["stops"]))
	data["counted"] = false
	if by_chance:
		data["deals"] = Save.dealt(data["deals"], game)


func is_journey_over() -> bool:
	return game.phase == "over" and not game.is_thrown_in() and int(data["hand_no"]) + 1 >= int(data["length"])


## The next deal of this journey. A hand that was thrown in does not count; the deal moves on all the same.
func next_hand() -> void:
	if not game.is_thrown_in():
		data["hand_no"] = int(data["hand_no"]) + 1
	_deal(_chance(), game.dealer + 1)
	_begin()


func new_journey() -> void:
	at_rest()
	data["hand_no"] = 0
	data["length"] = data["next_length"]
	data["totals"] = [0, 0, 0, 0]
	_deal(_chance(), _chance())
	_begin()


func _begin() -> void:
	_guard()
	persist()
	Feedback.play("page", self)
	window_view.travel = 0.0
	render()
	_others()


## Adds the hand on the table to the journey, once.
func _count_up() -> void:
	if data["counted"] or game.phase != "over":
		return
	data["counted"] = true
	var won: Array = game.score()
	data["totals"] = range(4).map(func(s: int) -> int: return int(data["totals"][s]) + won[s])
	data["bids"] = Save.logged(data["bids"], game)
	if is_journey_over():
		data["played"] = int(data["played"]) + 1
		if has_won():
			data["won"] = int(data["won"]) + 1
		review.record_completion(int(data["played"]))
	persist()


## More points than anybody else, or as many as the best of them.
func has_won() -> bool:
	return data["totals"][0] >= data["totals"].max()


func is_mine() -> bool:
	return game.turn == 0


## The trick to look at: the one being played; the finished one until somebody leads again, or when asked for.
func shown_trick() -> Array:
	return game.last_trick() if peek or game.trick().is_empty() else game.trick()


# ── the others ──────────────────────────────────────────────────────────────
## The same place in the same deal always thinks the same, so taking a card back changes nobody's mind.
func _seed() -> int:
	return hash("%d/%d/%d/%d" % [game.seed_value, game.bids.size(), game.plays.size(), game.trumps])


## Lets the others speak and play until it is the player's turn or the hand is over.
func _others() -> void:
	var run := _run
	if not is_inside_tree():
		return
	while not is_mine() and game.phase != "over":
		var seat: int = game.turn
		var brain := Brain.new()
		brain.begin(Brain.look(game, seat), Brain.TRIES[data["level"]], _seed())
		if instant:
			while not brain.is_done():
				brain.step()
		else:
			render()
			var from := Time.get_ticks_msec()
			var rest: float = LOOK_AT_TRICK if game.trick().is_empty() and not game.plays.is_empty() else PAUSE
			while Time.get_ticks_msec() - from < rest * 1000.0 or not brain.is_done() or sheet_layer.get_child_count() > 0:
				var until := Time.get_ticks_msec() + THINK_MS
				while not brain.is_done() and Time.get_ticks_msec() < until:
					brain.step()
				await get_tree().process_frame  # nobody plays behind an open sheet
				if run != _run or not is_inside_tree():
					return
		var does: int = brain.best(Brain.NERVE[Words.WHO[seat - 1]])[0]
		match game.phase:
			"bid":
				game.say(does)
				Feedback.play("tap", self)
			"suit":
				game.name_trumps(does)
			"play":
				_put(does)
	_after_move()


## A card goes to the table.
func _put(card: int) -> void:
	var seat: int = game.turn
	var tricks: int = game.plays.size() / 4
	if not game.play(card):
		return
	peek = false
	Feedback.play("place", self)
	table_view.send((seat + 3) % 4, not instant and not motion.reduced_motion)
	if game.plays.size() / 4 > tricks:
		_travel()


## The train goes on after every trick.
func _travel() -> void:
	var to := float(game.plays.size() / 4)
	if instant or motion.reduced_motion:
		window_view.travel = to
		window_view.queue_redraw()
		return
	var t := create_tween()
	t.tween_method(func(x: float) -> void:
		window_view.travel = x
		window_view.queue_redraw(), window_view.travel, to, 1.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _after_move() -> void:
	if game.phase == "over":
		_guard()
		_count_up()
		_arrive()
	else:
		_guard()
		persist()
	render()


## The hand is over: the train stands at a stop.
func _arrive() -> void:
	var mine: int = game.score()[0]
	Feedback.play("solve" if mine > 0 else "chime", self)
	if mine > 0 and game.contract != Hand.PASS and game.declarer == 0 and not instant:
		motion.celebrate(fx_layer, window_view.get_global_rect().get_center(), [Palette.GOLD, pal["main"], pal["panel"]])


# ── play ────────────────────────────────────────────────────────────────────
func _deaf() -> bool:
	return not instant and Time.get_ticks_msec() < _guarded


func _guard() -> void:
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)


## A ticket was taken: a bid, or a suit for an abundance.
func on_ticket(what: int) -> void:
	if _deaf() or not is_mine():
		return
	if game.phase == "suit":
		if not game.name_trumps(what):
			return
	elif not game.phase == "bid" or not game.say(what):
		return
	_moved("place")


func _moved(sound: String) -> void:
	_forget()
	_guard()
	Feedback.play(sound, self)
	persist()
	render()
	_others()


func on_card(card: int) -> void:
	if not is_mine() or game.phase != "play" or _deaf() or not card in game.hand(0):
		return
	if not card in game.legal(0):
		said = ""
		advised = -1
		peek = false
		refused = true
		Feedback.play("error", self)
		render()
		return
	_forget()
	_put(card)
	_guarded = 0
	persist()
	render()
	_others()


## Tries the possible moves in many deals that fit what the player has seen, and says which worked best, and why.
func on_hint() -> void:
	if not is_mine() or _deaf():
		return
	Feedback.play("tap", self)
	_forget()
	var brain := Brain.new()
	brain.begin(Brain.look(game, 0), Brain.HINT_TRIES, _seed())
	while not brain.is_done():
		brain.step()
	var best := brain.best(0.5, true)
	match game.phase:
		"bid":
			if best[0] == Hand.PASS:
				said = "throw" if game.is_left_alone() else "pass"
			else:
				advised_bid = best[0]
				said = "bid %d %d %d" % [best[0], roundi(best[1] * brain.tried), brain.tried]
		"suit":
			advised_bid = best[0]
			said = "suit"
		"play":
			advised = best[0]
			said = Words.reason(game, best[0], brain.tried, brain.is_all_one())
	render()


## Back to before the player's last card or bid. The others then do what they would have done anyway.
func on_back() -> void:
	if not can_go_back() or _deaf():
		return
	_run += 1
	game = game.before_last_of(0)
	_forget()
	_guard()
	window_view.travel = float(game.plays.size() / 4)
	Feedback.play("page", self)
	if game.phase == "over":
		_after_move()  # "Stop a hand once it is decided" was switched on since: it counts
		return
	persist()
	render()


## While a hand is being played. Once it is over, its cards have been seen and it counts.
func can_go_back() -> bool:
	return game.phase != "over" and is_mine() and game.before_last_of(0) != null


func can_peek() -> bool:
	return game.phase == "play" and is_mine() and not game.trick().is_empty() and not game.last_trick().is_empty()


func on_last() -> void:
	if not can_peek():
		return
	var on := not peek
	_forget()
	peek = on
	Feedback.play("tap", self)
	render()


## The main button: Pass, Play it, Next hand or Result.
func on_go() -> void:
	if _deaf():
		return
	match game.phase:
		"over":
			if is_journey_over():
				sheets.open_result()
			else:
				next_hand()
		"bid":
			if is_mine() and game.say(Hand.PASS):
				_moved("tap")
		"play":
			if is_mine() and advised >= 0:
				on_card(advised)


## A setting changed: it counts at once.
func settings_changed() -> void:
	Cards.four_colors = bool(data["four_colors"])
	if game.phase != "over":
		game.stops = bool(data["stops"])
		if game.settle():
			_run += 1  # whoever was about to lead stays seated
			_after_move()
			return
	persist()
	render()


## A journey is over and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, is_journey_over())


func let_go() -> void:
	pass  # nothing is dragged in this game; sheets.gd asks


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if table_view == null or not is_inside_tree():
		return
	_render_window()
	_render_table()
	var mine := is_mine()
	hand_view.show_cards(game.hand(0), game.legal(0), advised, mine and game.phase == "play")
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text if advised < 0 else Words.card(advised) + ". " + sentence.text
	hint_btn.disabled = not mine
	hint_btn.on = said != ""
	hint_btn.queue_redraw()
	back_btn.disabled = not can_go_back()
	back_btn.queue_redraw()
	last_btn.disabled = not can_peek()
	last_btn.on = peek
	last_btn.queue_redraw()
	go_btn.text = Words.action(self)
	go_btn.accessibility_name = go_btn.text if advised < 0 else go_btn.text + ": " + Words.card(advised)
	var works: bool = game.phase == "over" or mine and (game.phase == "bid" or advised >= 0)
	go_btn.disabled = not works
	Screen.dress(self, go_btn, works and (game.phase != "bid" or said in ["pass", "throw"]))
	_fitted = 0  # dressing sets the text size again
	_fit_page()


func _render_window() -> void:
	window_view.hand_no = int(data["hand_no"])
	window_view.hands = int(data["length"])
	window_view.stopped = game.phase == "over" and not game.is_thrown_in()
	window_view.turned = game.turned if game.phase == "bid" or game.is_thrown_in() else -1
	window_view.trumps = -2 if game.phase == "suit" else game.trumps
	window_view.open_hand = []
	for s in range(1, 4):
		if game.is_shown(s) and game.phase == "play":
			window_view.open_hand = preload("res://scripts/hand_view.gd").sorted(game.hand(s))
	window_view.queue_redraw()


func _render_table() -> void:
	var on := shown_trick()
	var best: int = Hand.winner_of(on, game.trumps)[0] if on.size() == 4 else -1
	var plates: Array = []
	for s in [1, 2, 3, 0]:
		var card := -1
		for p in on:
			if p[0] == s:
				card = p[1]
		plates.append({"name": Words.name_of(s), "line": Words.plate(self, s), "turn": game.turn == s, "dealer": game.dealer == s,
			"star": game.phase != "bid" and (s == game.declarer or s == game.partner), "card": card, "best": s == best})
	table_view.plates = plates
	Screen.lay_tickets(self, Words)
	table_view.shows_cards = tickets.is_empty()
	table_view.accessibility_name = Words.table(self)
	table_view.queue_redraw()


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		using_keys = true
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		using_keys = false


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
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and game != null:
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(game.phase == "play", preload("res://scripts/window_view.gd").stop_name(int(data["hand_no"])), int(data["played"]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
