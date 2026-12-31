extends Control
## This Big: the game's state and flow. The rules are round.gd, the chances odds.gd, the others seat.gd;
## table_view.gd and art.gd draw; screen.gd builds the screen, fit.gd sizes it, every sentence is in words.gd and the
## sheets in sheets.gd. See ../DESIGN.md.

const Round = preload("res://scripts/round.gd")
const Odds = preload("res://scripts/odds.gd")
const Seat = preload("res://scripts/seat.gd")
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
const FIRST_SEED := 14  # the very first game always begins with these dice: see DESIGN.md › First 30 seconds
const PAUSE := 1.25  # seconds one of the others takes
const GUARD := 0.6  # seconds in which a second tap does nothing, when the buttons have just changed their meaning

var data: Dictionary = {}  # see save.gd
var game  # round.gd
var who: Array = []  # who sits in seats 1, 2 and 3 of this game
var pick: Array = [1, 2]  # the claim the player is putting together: [count, face]
var said := ""  # a hint, for words.gd: "doubt 38"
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
var table_view
var planks: TextureRect
var title: Label
var sentence: Label
var count_label: Label
var header_row: Control
var sentence_row: Control
var face_row: Control
var count_row: Control
var action_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var log_btn: Button
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var less_btn: Button
var more_btn: Button
var doubt_btn: Button
var spot_btn: Button
var go_btn: Button
var face_btns: Array = []
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _run := 0  # raised with every new roll: what waits for an older one stops
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _guarded := 0  # until when the bottom buttons are deaf, in ms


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
## Takes over saved data (at launch, or from a restored backup) and shows its game.
func _adopt(d: Dictionary) -> void:
	_run += 1
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	game = Round.from_dict(data["round"])
	if game != null and data["seats"].size() == game.seats - 1:
		who = data["seats"].duplicate()
		_begin_turn()
		if is_mine() and game.may_claim(data["pick"][0], data["pick"][1]):
			pick = data["pick"].duplicate()
	else:
		who = data["who"].duplicate()
		_set_table(Round.start(FIRST_SEED if data["played"] == 0 else _chance(), who.size() + 1, 0 if data["played"] == 0 else data["played"], data["wild"], data["spot"]))
	rebuild()
	_others()


func persist() -> void:
	data["round"] = game.to_dict()
	data["seats"] = who
	data["pick"] = pick
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its game.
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
	return Crypto.new().generate_random_bytes(8).decode_s64(0)


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language, look or company. The game stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	table_view.font = f_num
	table_view.small = f_ui_bold
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render(false)
	_fit_page()


func _fonts() -> void:
	# A word must come from one font: Oswald has no Greek letters, so Greek titles are Sofia Sans too.
	var greek := TranslationServer.get_locale().begins_with("el")
	f_num = Look.font("res://fonts/SofiaSans-Variable.ttf", 800)
	f_title = Look.font("res://fonts/SofiaSans-Variable.ttf", 800) if greek else Look.font("res://fonts/Oswald-Variable.ttf", 600)
	f_ui = Look.font("res://fonts/SofiaSans-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/SofiaSans-Variable.ttf", 750)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render(false)


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or go_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, go_btn.text, doubt_btn.visible, f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── a game ──────────────────────────────────────────────────────────────────
func _set_table(r) -> void:
	_run += 1
	game = r
	data["seen"] = false
	_begin_turn()


## Fresh dice for everybody, with whoever is chosen in the menu. The seat that begins moves on.
func new_game() -> void:
	at_rest()
	who = data["who"].duplicate()
	_set_table(Round.start(_chance(), who.size() + 1, int(data["played"]), data["wild"], data["spot"]))
	persist()
	Feedback.play("page", self)
	rebuild()
	_others()


func is_mine() -> bool:
	return game.turn == 0 and not game.is_open()


## What the player would most likely want to say first: the number they hold most of, or the smallest raise.
func _begin_turn() -> void:
	said = ""
	if not is_mine() or not game.can_raise():
		return
	if game.claims.is_empty():
		var mine: Array = game.dice(0)
		var best := 6
		for f in range(5, 1 if game.wild else 0, -1):
			if Odds.own(mine, f, game.wild) > Odds.own(mine, best, game.wild):
				best = f
		pick = [maxi(1, Odds.own(mine, best, game.wild)), best]
		return
	var face: int = game.claim()[1]
	if game.least(face) == 0:
		face = range(1, 7).filter(func(f: int) -> bool: return game.least(f) > 0)[0]
	pick = [game.least(face), face]


# ── the others ──────────────────────────────────────────────────────────────
## Lets the others speak until it is the player's turn or the mugs are up.
func _others() -> void:
	var run := _run
	if not is_inside_tree():
		return
	if is_mine() or game.is_open():
		persist()
		render(false)
		return
	while not is_mine() and not game.is_open():
		if not instant:
			render()
			var from := Time.get_ticks_msec()
			while Time.get_ticks_msec() - from < PAUSE * 1000.0 or sheet_layer.get_child_count() > 0:
				await get_tree().process_frame  # nobody speaks behind an open sheet
				if run != _run or not is_inside_tree():
					return
		var does: Dictionary = Seat.choose(who[game.turn - 1], Seat.view(game), _dream())
		if does["do"] == "claim" and game.say(does["count"], does["face"]):
			Feedback.play("place", self)
		else:
			_open("spot" if does["do"] == "spot" else "doubt")
	if not game.is_open():
		_begin_turn()
	persist()
	render()


## The mood of the moment: from the seed, so that closing the game and coming back changes nothing.
func _dream() -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d/%d/%d mood" % [game.seed_value, game.roll, game.claims.size()])
	return rng.randf()


# ── play ────────────────────────────────────────────────────────────────────
func on_face(face: int) -> void:
	if not is_mine() or game.least(face) == 0:
		return
	said = ""
	pick = [maxi(pick[0], 1) if game.claims.is_empty() else game.least(face), face]
	Feedback.play("tap", self)
	render()


func on_count(by: int) -> void:
	if not is_mine() or not game.may_claim(pick[0] + by, pick[1]):
		return
	said = ""
	pick = [pick[0] + by, pick[1]]
	Feedback.play("tap", self)
	render()


## Says what the odds are for somebody who sees only the player's dice, and what a careful player would do: the
## same rules Maud follows, with the same knowledge the player has.
func on_hint() -> void:
	if not is_mine():
		return
	Feedback.play("tap", self)
	var mine: Array = game.dice(0)
	var unseen: int = game.total() - mine.size()
	var advice := Seat.choose("maud", Seat.view(game), 1.0)
	if advice["do"] == "claim":
		pick = [advice["count"], advice["face"]]
		var p := percent(Odds.holds(pick[0], pick[1], mine, unseen, game.wild))
		var c0: Array = game.claim()
		said = ("steal %d" if not c0.is_empty() and Odds.holds(c0[0], c0[1], mine, unseen, game.wild) >= 0.5 else "raise %d") % p
		render()
		return
	var c: Array = game.claim()
	if advice["do"] == "spot":
		said = "spot %d" % percent(Odds.exactly(Odds.spread(Odds.hidden(unseen, c[1], game.wild)), c[0] - Odds.own(mine, c[1], game.wild)))
	else:
		said = "doubt %d" % percent(Odds.holds(c[0], c[1], mine, unseen, game.wild))
	render()


## 0 and 100 only for what is certain.
static func percent(p: float) -> int:
	return 0 if p <= 0.0 else 100 if p >= 1.0 - 0.0000001 else clampi(roundi(p * 100.0), 1, 99)


func _deaf() -> bool:
	return not instant and Time.get_ticks_msec() < _guarded


func _guard() -> void:
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)


## Doubt it, or Exactly.
func on_call(kind: String) -> void:
	if _deaf() or not is_mine() or game.claims.is_empty():
		return
	_guard()
	_open(kind)
	persist()
	render()


## The mugs go up. Only now does the log book learn what lay under them.
func _open(kind: String) -> void:
	if not game.call_it(kind):
		return
	said = ""
	_guard()
	data["log"] = Save.logged(data["log"], game, who)
	Feedback.play("chime" if not 0 in game.result["losers"] else "error", self)
	if game.is_over():
		_finish()


## The main button: Claim, Next roll, Result or Next game.
func on_go() -> void:
	if _deaf():
		return
	if game.is_over():
		if data["seen"]:
			new_game()
		else:
			sheets.open_result()
		return
	if game.is_open():
		game.next_roll()
		_run += 1
		_guard()
		_begin_turn()
		Feedback.play("page", self)
	elif is_mine() and game.say(pick[0], pick[1]):
		said = ""
		_guard()
		Feedback.play("place", self)
	else:
		return
	persist()
	render()
	_others()


func _finish() -> void:
	data["played"] = int(data["played"]) + 1
	if game.has_won():
		data["won"] = int(data["won"]) + 1
	review.record_completion(int(data["played"]))
	persist()
	if instant:
		sheets.open_result()
		return
	var run := _run
	await get_tree().create_timer(3.4).timeout  # first the dice, then the result
	if run != _run or not is_inside_tree() or not game.is_over() or sheet_layer.get_child_count() > 0:
		return
	if game.has_won():
		Feedback.play("solve", self)
		motion.celebrate(fx_layer, table_view.get_global_rect().get_center(), [pal["fish"], pal["main"], pal["sea"]])
		await get_tree().create_timer(1.2).timeout
		if run != _run or not is_inside_tree() or sheet_layer.get_child_count() > 0:
			return
	sheets.open_result()


## The result has been looked at: from now on the main button begins the next game.
func seen_result() -> void:
	data["seen"] = true
	Save.write(data)


## A setting changed: it counts at once.
func settings_changed() -> void:
	persist()
	render()


## A game is over and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, game.is_over())


func let_go() -> void:
	pass  # nothing is dragged in this game; sheets.gd asks


# ── render ──────────────────────────────────────────────────────────────────
func render(moving: bool = true) -> void:
	if table_view == null or not is_inside_tree():
		return
	var mine := is_mine()
	var open: bool = game.is_open()
	var raise: bool = mine and game.can_raise()
	var face: int = pick[1] if raise else 0 if game.claims.is_empty() else game.claim()[1]
	table_view.ghost = pick[0] if raise else 0
	table_view.likely_face = face
	table_view.likely = Odds.likely(face, game.dice(0), game.total() - game.dice(0).size(), game.wild) if data["likely"] and face > 0 and not open else 0
	table_view.show_round(game, who, moving and not instant and not motion.reduced_motion)
	table_view.accessibility_name = Words.table(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	count_label.text = "%d ×" % pick[0] if raise else "–"
	count_label.accessibility_name = "%d × %d" % pick if raise else ""
	for b in face_btns:
		b.wild = game.wild
		b.chosen = raise and b.value == pick[1]
		b.disabled = not raise or game.least(b.value) == 0
		b.accessibility_name = str(b.value) if not b.chosen else I18n.t("%s, selected") % str(b.value)
		Screen.dress(self, b, b.chosen)
		b.queue_redraw()
	less_btn.disabled = not raise or not game.may_claim(pick[0] - 1, pick[1])
	more_btn.disabled = not raise or not game.may_claim(pick[0] + 1, pick[1])
	hint_btn.disabled = not mine
	hint_btn.on = said != ""
	hint_btn.queue_redraw()
	doubt_btn.visible = not open
	spot_btn.visible = not open and game.spot
	doubt_btn.disabled = not mine or game.claims.is_empty()
	spot_btn.disabled = doubt_btn.disabled
	go_btn.text = Words.action(self)
	go_btn.accessibility_name = go_btn.text
	go_btn.disabled = not open and not raise
	var advice := said.get_slice(" ", 0)
	Screen.dress(self, doubt_btn, advice == "doubt")
	Screen.dress(self, spot_btn, advice == "spot")
	Screen.dress(self, go_btn, open or (raise and not advice in ["doubt", "spot"]))
	_fitted = 0  # dressing sets the text size again
	_fit_page()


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
					nudges.offer(not game.is_over() and game.roll > 0, Words.name_of(self, 1), int(data["played"]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
