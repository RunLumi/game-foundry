extends Control
## Yatzy Veranda: game state, flow, saving and Maren's turns. Rules: rules.gd. Dice: fate.gd.
## Maren: ai.gd. The hint: advisor.gd. Layout and drawing of the play screen: screen.gd, tray.gd,
## card.gd. Sheets: sheets.gd. Tokens and copy: palette.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Ai = preload("res://scripts/ai.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Fate = preload("res://scripts/fate.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const MarenPar = preload("res://scripts/maren_par.gd")
const P = preload("res://scripts/palette.gd")
const Screen = preload("res://scripts/screen.gd")
const Tray = preload("res://scripts/tray.gd")
const CardView = preload("res://scripts/card.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Look = preload("res://scripts/kit/skin.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const Save = preload("res://scripts/save.gd")
const QA = preload("res://scripts/qa.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const SAVE := "user://playtest_v1.json"
## Raise with every store release (the build number): the system review request is made at most
## once per release.
const RELEASE := 11
const MAREN_START_S := 0.7
const MAREN_STEP_S := 0.9
const COACH_DONE := 3
const REST_S := 2.0  # the pause after a finished game before the review request may show

# ── the game on the table (saved) ───────────────────────────────────────────
var style: int = R.CLASSIC
var mode: int = P.MODE_SOLO
var names: Array = ["You", P.MAREN_NAME]
var cards: Array = [{}, {}]
var turn := 0
var round_no := 0
var dice: Array = []
var last_dice: Array = []
var held := 0
var rolls := 0
var undo: Dictionary = {}
var seed_no := 1
var shared := false  # both players get the same dice
var day := -1  # the day of the dice of the day, or -1
var replay := false  # the same dice again: never a best score, a win or a loss
var traced := true  # all dice came from the seed; false for a game begun before 1.1.0
var before := -1  # the score these dice gave last time

# ── records and settings (saved) ────────────────────────────────────────────
var best: Array = [0, 0]
var games := 0
var wins := 0
var losses := 0
var results: Array = []  # one entry per finished game for the vine: 1 bonus, 2 Yatzy
var rolled: Array = [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]  # every face rolled, by you and by Maren
var daily_done: Array = []
var home_game: Dictionary = {}  # your own game while the dice of the day are on the table
var daily_game: Dictionary = {}  # an unfinished game with the dice of the day
var coach := 0
var reduced_motion := false
var same_dice := true
var lang := ""  # "" follows the device

# ── not saved ───────────────────────────────────────────────────────────────
var rng := RandomNumberGenerator.new()
var motion := Motion.new()
var review := ReviewBridge.new()
var par := MarenPar.new()
var advice: Dictionary = {}  # the last hint, until the dice change
var pending_mode: int = P.MODE_SOLO
var pending_style: int = R.CLASSIC
var confirm_new := false
var win_shown := false
var new_best := false
var new_bird := 0
var maren_on := false
var maren_reroll := false
var maren_token := 0
var today_override := -1
var note := ""
var screen: Screen
var tray: Tray
var card_view: CardView
var sheets: Sheets
var page: VBoxContainer
var scroll: ScrollContainer
var f_display: Font
var f_mark: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var title_label: Label
var help_button: Button
var menu_button: Button
var roll_key: Button
var undo_key: Button
var hint_key: Button
var readout: Label
var coach_card: PanelContainer
var fx_layer: Control
var sheet_layer: Control

## The tray's dice, exposed for tests and the motion stagger.
var slots: Array:
	get:
		return tray.dice


func _ready() -> void:
	motion.owner = self
	rng.randomize()
	_load()
	review.load_state()
	# Every string is translated explicitly (I18n.t), so the scene must not do it again.
	I18n.apply(lang)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fonts()
	motion.reduced_motion = reduced_motion
	_construct()
	pending_mode = mode
	pending_style = style
	render()
	Display.watch(self)
	get_viewport().size_changed.connect(render)
	if maren_turn():
		_maren_arm()
	elif not reduced_motion:
		motion.stagger_in(tray.visible_slots())


func _process(_delta: float) -> void:
	screen.tick()
	if par.arrived():
		sheets.show_par(par.total)


func _exit_tree() -> void:
	par.finish()


## Android's Back: a sheet closes first; with none open the game saves and leaves.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 650, {"opsz": 72}, {"lnum": 1})
	f_mark = Look.font(P.FONT_DISPLAY, 650, {"opsz": 72}, {"lnum": 1})
	f_num = Look.font(P.FONT_DISPLAY, 700, {"opsz": 48}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font(P.FONT_UI, 500)
	f_ui_bold = Look.font(P.FONT_UI, 700)
	Sheets.face = f_ui_bold
	font_fallbacks()


## Fallbacks for the current language (and, for the language list, every language's own name).
## A language this device cannot draw is shown in English rather than as blanks.
func font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_ui, f_ui_bold], with_names):
		TranslationServer.set_locale("en")
		I18n.attach_fallbacks([f_ui, f_ui_bold], with_names)
	var chain: Array[Font] = [Look.font(P.FONT_UI, 700)]
	chain.append_array(f_ui_bold.fallbacks)
	f_display.fallbacks = chain


func _construct() -> void:
	screen = Screen.new(self)
	screen.build()
	SafeArea.attach(scroll)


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
	render()


# ── persistence ─────────────────────────────────────────────────────────────
func read_data() -> Dictionary:
	return Save.read(SAVE)


func snapshot() -> Dictionary:
	return {"style": style, "mode": mode, "names": names, "cards": cards.duplicate(true), "turn": turn, "round": round_no,
		"dice": dice, "last_dice": last_dice, "held": held, "rolls": rolls, "undo": undo, "seed": seed_no,
		"shared": shared, "day": day, "replay": replay, "before": before, "traced": traced}


func persist() -> void:
	var s := snapshot()
	s.merge({"best": best, "games": games, "wins": wins, "losses": losses, "coach": coach,
		"reduced_motion": reduced_motion, "same_dice": same_dice, "lang": lang, "results": results,
		"rolled": rolled, "daily_done": daily_done, "home_game": home_game, "daily_game": daily_game})
	Save.write(SAVE, s)


func _load() -> void:
	var s := read_data()
	seed_no = Fate.new_seed(rng)
	if s.is_empty():
		return
	var r := Save.parse_records(s)
	best = r["best"]
	games = r["games"]
	wins = r["wins"]
	losses = r["losses"]
	results = r["results"]
	rolled = r["rolled"]
	daily_done = r["daily_done"]
	coach = r["coach"]
	reduced_motion = r["reduced_motion"]
	same_dice = r["same_dice"]
	lang = I18n.saved(s.get("lang"))
	home_game = Save.parse_game(s.get("home_game"), rng)
	daily_game = Save.parse_game(s.get("daily_game"), rng)
	var g := Save.parse_game(s, rng)
	if g.is_empty():
		g = home_game  # a damaged daily game must not take your own one with it
		home_game = {}
	if not g.is_empty():
		_restore(g)


func _restore(g: Dictionary) -> void:
	style = g["style"]
	mode = g["mode"]
	names = g["names"]
	cards = g["cards"]
	turn = g["turn"]
	round_no = g["round"]
	dice = g["dice"]
	last_dice = g["last_dice"]
	held = g["held"]
	rolls = g["rolls"]
	undo = g["undo"]
	seed_no = g["seed"]
	shared = g["shared"]
	day = g["day"]
	replay = g["replay"]
	before = g["before"]
	traced = g["traced"]


# ── game state helpers ──────────────────────────────────────────────────────
func nplayers() -> int:
	return 1 if mode == P.MODE_SOLO else 2


## The card on screen: the active player's in pass and play, otherwise yours.
func view_player() -> int:
	return turn if mode == P.MODE_PASS else 0


func total_of(i: int) -> int:
	return R.total(style, cards[i])


func is_over() -> bool:
	if not R.game_over(style, cards[0]):
		return false
	return nplayers() == 1 or R.game_over(style, cards[1])


func is_in_progress() -> bool:
	return not is_over() and (not cards[0].is_empty() or not cards[1].is_empty() or not dice.is_empty())


func maren_turn() -> bool:
	return mode == P.MODE_MAREN and turn == 1 and not is_over()


## True when the player's dice are on the tray and can be tapped.
func is_live() -> bool:
	return dice.size() == 5 and not maren_on and not is_over() and turn == view_player()


func can_roll() -> bool:
	if is_over() or maren_on or rolls >= 3:
		return false
	return dice.is_empty() or held != 31


## A player's name as shown.
func name_of(i: int) -> String:
	return Words.player(self, i)


func _delay(seconds: float) -> float:
	return 0.0 if is_instant() else seconds  # a pause to follow her play, not a movement


func is_instant() -> bool:
	return DisplayServer.get_name() == "headless"


func _teach(step: int) -> void:
	if coach == step:
		coach = step + 1


func today() -> int:
	return today_override if today_override >= 0 else Daily.today()


# ── starting games ──────────────────────────────────────────────────────────
## A fresh game. `with_seed` 0 draws new dice.
func start_game(m: int, s: int, with_seed: int = 0) -> void:
	_stop_maren()
	par.stop()
	if m == P.MODE_PASS and mode != P.MODE_PASS:
		names = ["Player 1", "Player 2"]
	elif m != P.MODE_PASS:
		names = ["You", P.MAREN_NAME]
	mode = m
	style = s
	pending_mode = m
	pending_style = s
	cards = [{}, {}]
	turn = 0
	round_no = 0
	dice = []
	last_dice = []
	held = 0
	rolls = 0
	undo = {}
	seed_no = with_seed if with_seed > 0 else Fate.new_seed(rng)
	shared = m == P.MODE_MAREN and same_dice
	day = -1
	replay = false
	traced = true
	before = -1
	advice = {}
	win_shown = false
	confirm_new = false
	note = ""
	persist()
	render()


## The finished game once more with the same dice. It never sets a best score, a win or a loss.
func play_again_same_dice() -> void:
	var was := {"names": names, "shared": shared, "day": day, "score": total_of(0)}
	start_game(mode, style, seed_no)
	names = was["names"]
	shared = was["shared"]
	day = was["day"]
	before = was["score"]
	replay = true
	note = I18n.t("Same dice again")
	persist()
	render()


## Opens today's dice, where they were left. Your own game is put aside and comes back after.
func play_daily() -> void:
	var t := today()
	if day == t and not is_over():
		return
	_stop_maren()
	var own := home_game if day >= 0 else snapshot()
	var left := daily_game
	if int(left.get("day", -1)) == t:
		_restore(left)
	else:
		start_game(P.MODE_SOLO, R.CLASSIC, Daily.seed_for(t))
		day = t
		replay = daily_done.has(t)
	home_game = own
	daily_game = {}
	win_shown = false
	advice = {}
	note = ""
	persist()
	render()


## Back from the dice of the day to your own game, exactly as it was left.
func leave_daily() -> void:
	if day < 0:
		return
	var left := {} if is_over() else snapshot()
	var own := home_game
	home_game = {}
	daily_game = left
	advice = {}
	note = ""
	win_shown = false
	if own.is_empty():
		start_game(P.MODE_SOLO, R.CLASSIC)
	else:
		_restore(own)
		pending_mode = mode
		pending_style = style
		if is_over():
			start_game(mode, style)
	persist()
	render()
	if maren_turn():
		_maren_arm()


# ── rolling and holding ─────────────────────────────────────────────────────
func roll() -> void:
	if not can_roll():
		return
	var moved := _apply_roll()
	note = ""
	_teach(0)
	if rolls >= 3:
		_teach(1)
	persist()
	render()
	tray.tumble(moved)
	Feedback.play("place", self)


## Rolls the dice (all five at the start of a turn, otherwise the unheld ones). Returns the
## places that moved. Clears the undo snapshot: undo is only allowed before the next roll.
func _apply_roll() -> Array:
	undo = {}
	advice = {}
	tray.reset_line()
	if dice.is_empty():
		held = 0
	var moved: Array = []
	for i in 5:
		if dice.is_empty() or ((held >> i) & 1) == 0:
			moved.append(i)
	dice = Fate.roll(seed_no, 0 if shared else turn, R.filled_count(style, cards[turn]), rolls, dice, held)
	rolls += 1
	var who := 1 if mode == P.MODE_MAREN and turn == 1 else 0
	rolled[who] = Fate.counted(rolled[who], dice, moved)
	return moved


func toggle_hold(i: int) -> void:
	if not is_live() or rolls < 1 or i < 0 or i > 4:
		return
	held = held ^ (1 << i)
	motion.press(tray.dice[i])
	if held != 0:
		_teach(1)
	note = ""
	persist()
	render()


# ── the hint ────────────────────────────────────────────────────────────────
## Marks the dice worth keeping, or the box worth taking. It moves nothing. Hold and score are
## the player's own; the reason waits behind "?".
func hint() -> void:
	if not is_live():
		return
	advice = Advisor.advise(style, dice, rolls, cards[turn])
	note = ""
	Feedback.play("tap", self)
	render()
	if advises_box():
		card_view.show_row(String(advice["box"]))


func advises_box() -> bool:
	return not advice.is_empty() and int(advice["keep"]) == Ai.KEEP_ALL


## The reason for the last hint, or for the underlined box when there is no hint.
func why_text() -> String:
	return Words.why(self)


# ── scoring ─────────────────────────────────────────────────────────────────
## Scores `box` for the active player. A zero asks for confirmation first.
func score_box(box: String, confirmed: bool = false) -> void:
	if not is_live():
		return
	if not R.legal(style, box, dice, cards[turn]):
		note = Words.why_not(self, box)
		Feedback.play("error", self)
		render()
		if card_view.row(box) != null:
			motion.shake(card_view.row(box))
		return
	if R.gain(style, box, dice, cards[turn]) == 0 and not confirmed:
		sheets.confirm_zero(box)
		return
	_commit(box, false)


func _commit(box: String, by_maren: bool) -> void:
	var p := turn
	var old: Dictionary = cards[p]
	var pts := R.gain(style, box, dice, old)
	var signature := box == "yatzy" and pts == R.YATZY
	var had_bonus := R.upper_bonus(style, old) > 0
	undo = {} if by_maren else {"player": p, "card": old.duplicate(), "dice": dice.duplicate(), "held": held,
		"rolls": rolls, "round": round_no}
	cards[p] = R.commit(style, box, dice, old)
	var line := "%s +%d" % [Words.box(box), pts]
	note = I18n.t("Maren: %s") % line if by_maren else line
	last_dice = dice.duplicate()
	dice = []
	held = 0
	rolls = 0
	advice = {}
	round_no += 1
	if by_maren:
		maren_on = false
	if is_over():
		_stop_maren()
		_finish()
	elif nplayers() == 2:
		turn = 1 - turn
	if maren_turn():
		_maren_arm()
	if not by_maren:
		coach = maxi(coach, COACH_DONE)
	persist()
	render()
	card_view.celebrate_row(box, p == view_player() or by_maren)
	if signature:
		screen.signature()
	elif not had_bonus and R.upper_bonus(style, cards[p]) > 0:
		Feedback.play("chime", self)


## Takes back the last score of the player, if no roll has happened since.
func undo_last() -> void:
	if undo.is_empty() or is_over():
		return
	var u := undo
	_stop_maren()
	var p: int = int(u["player"])
	cards[p] = u["card"]
	turn = p
	dice = u["dice"]
	held = int(u["held"])
	rolls = int(u["rolls"])
	round_no = int(u["round"])
	last_dice = []
	undo = {}
	advice = {}
	tray.reset_line()
	note = I18n.t("Taken back.")
	persist()
	render()


## Records a finished game once. The last box is never a choice, so it cannot be taken back.
func _finish() -> void:
	undo = {}
	new_best = false
	new_bird = 0
	win_shown = false
	note = ""
	_record()
	if mode == P.MODE_SOLO and traced:
		par.begin(seed_no, style, is_instant())
	sheets.ceremony.call_deferred()


func _record() -> void:
	var t0 := total_of(0)
	var t1 := total_of(1)
	games += 1
	new_bird = Milestones.reached(games - 1, games)
	# Dice played before are known dice: they grow a leaf but set no record.
	if mode == P.MODE_SOLO and not replay:
		new_best = t0 > int(best[style])
		best[style] = maxi(int(best[style]), t0)
	elif mode == P.MODE_MAREN and not replay:
		wins += 1 if t0 > t1 else 0
		losses += 1 if t1 > t0 else 0
	var leaf := (1 if R.upper_bonus(style, cards[0]) > 0 else 0) + (2 if int(cards[0].get("yatzy", 0)) == R.YATZY else 0)
	results = (results + [leaf]).slice(-Save.VINE_KEEP)
	if day >= 0:
		daily_done = Daily.mark(daily_done, day)
	review.record_completion(maxi(games, review.completions() + 1))
	if not is_instant():
		get_tree().create_timer(REST_S).timeout.connect(at_rest)


## The one place for the system review request: a finished, saved game with its result still open.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, is_over() and sheets.page == "result")


# ── Maren's turns ───────────────────────────────────────────────────────────
## Maren's turn plays one action at a time (roll, keep, reroll, score). Each action changes the
## real state at once; only the pause before the next one waits.
func _maren_arm() -> void:
	maren_on = true
	maren_reroll = false
	maren_token += 1
	_schedule(MAREN_START_S, maren_token)


func _stop_maren() -> void:
	maren_on = false
	maren_reroll = false
	maren_token += 1


func _schedule(seconds: float, token: int) -> void:
	get_tree().create_timer(_delay(seconds)).timeout.connect(_maren_tick.bind(token))


func _maren_tick(token: int) -> void:
	if token == maren_token and maren_on:
		_maren_act()


func _maren_act() -> void:
	if not maren_turn():
		maren_on = false
		render()
		return
	if dice.is_empty() or maren_reroll:
		maren_reroll = false
		var moved := _apply_roll()
		note = I18n.t("Maren rolls.")
		persist()
		render()
		tray.tumble(moved)
		_schedule(MAREN_STEP_S, maren_token)
		return
	var keep: int = Ai.KEEP_ALL
	if rolls < 3:
		keep = Ai.choose_hold(dice, 3 - rolls, cards[1], style, Fate.choice_seed(seed_no, R.filled_count(style, cards[1]), rolls))
	if keep == Ai.KEEP_ALL:
		_commit(Ai.choose_box(dice, cards[1], style), true)
		return
	held = keep
	maren_reroll = true
	note = I18n.t("Maren keeps these.") if keep != 0 else I18n.t("Maren keeps none.")
	persist()
	render()
	_schedule(MAREN_STEP_S, maren_token)


# ── input handlers ──────────────────────────────────────────────────────────
func _on_die(i: int) -> void:
	toggle_hold(i)


func _on_box(box: String) -> void:
	if card_view.row(box) != null:
		motion.press(card_view.row(box))
	score_box(box)


func _on_roll_key() -> void:
	motion.press(roll_key)
	if is_over():
		win_shown = false
		sheets.show_summary()
		return
	roll()


func _on_undo() -> void:
	motion.press(undo_key)
	undo_last()


func _on_hint() -> void:
	motion.press(hint_key)
	hint()


func _got_it() -> void:
	coach = mini(coach + 1, COACH_DONE)
	persist()
	render()


## Opens the "?" help sheet; closing it puts focus back on the "?" button.
func open_help() -> void:
	sheets.open_help(help_button)


func _open_menu(animate: bool = true) -> void:
	pending_mode = mode
	pending_style = style
	confirm_new = false
	sheets.open_menu(animate)


func _close_sheets() -> void:
	sheets.close_all()


func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


## Applies from the next game against Maren: dice never change in the middle of one.
func set_same_dice(on: bool) -> void:
	same_dice = on
	persist()


func replay_tips() -> void:
	coach = 0
	persist()
	sheets.close_all()
	render()


func set_pending_mode(m: int) -> void:
	pending_mode = m
	confirm_new = false
	sheets.refresh_menu()


func set_pending_style(s: int) -> void:
	pending_style = s
	confirm_new = false
	sheets.refresh_menu()


func rename_player(i: int, text: String) -> void:
	var clean := text.strip_edges()
	if clean.is_empty() or clean == I18n.t("Player %d") % (i + 1):
		clean = "Player %d" % (i + 1)
	names = names.duplicate()
	names[i] = clean.left(P.MAX_NAME)
	persist()
	render()


## Starts the chosen game, after one confirmation when a game of your own would be lost. The
## dice of the day are put aside, not lost, and so is nothing else.
func start_pending() -> void:
	var loses: bool = is_in_progress() if day < 0 else Save.in_progress(home_game)
	if loses and not confirm_new:
		confirm_new = true
		sheets.refresh_menu()
		return
	sheets.close_all()
	if day >= 0:
		daily_game = {} if is_over() else snapshot()
		home_game = {}
	start_game(pending_mode, pending_style)


func render() -> void:
	if screen != null and tray != null and sheets != null:
		screen.render()


# ── QA hooks (tools/qa_shot.gd, store capture, tests); see qa.gd ───────────
func qa_reset(seed_value: int) -> void:
	QA.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QA.play_moves(self, n)


func qa_mode(mode_name: String) -> void:
	QA.mode(self, mode_name)
