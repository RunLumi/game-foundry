extends Control
## Rooftop Two: the game's state and flow. The rules are combo.gd and deal.gd, the other players brain.gd;
## house_view.gd, doors_view.gd, hand_view.gd and cards.gd draw; screen.gd builds the screen, fit.gd sizes it, every
## sentence is in words.gd and the sheets in sheets.gd, help_sheet.gd and hand_sheet.gd. See ../DESIGN.md.

const Deal = preload("res://scripts/deal.gd")
const Combo = preload("res://scripts/combo.gd")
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
const FIRST_SEED := 607  # the very first deal: see DESIGN.md › First 30 seconds
const PAUSE := 0.7  # seconds one of the others takes
const LOOK_AT_ROUND := 1.3  # seconds a finished round stays before somebody else leads
const GUARD := 0.4  # seconds in which a second tap does nothing, when the buttons have just changed their meaning
const THINK_MS := 7  # milliseconds of thinking in one frame

var data: Dictionary = {}  # see save.gd
var game  # deal.gd
var picked: Array = []  # the cards the player has lifted
var ways: Array = []  # what the player could play now, weakest first
var way := -1  # which of them the fan button shows
var said := ""  # a hint, for words.gd: "tried 60 31"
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
var house
var doors
var hand_view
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
var ways_btn: Button
var back_btn: Button
var go_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _run := 0  # raised with every new hand and every step back: what waits for an older one stops
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _guarded := 0  # until when the buttons are deaf, in ms
var _asked := 0  # raised when the player does something: a hint still being thought about is dropped
var _rise: Tween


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
	game = Deal.from_dict(data["hand"])
	if game == null:
		if is_new():
			_deal(FIRST_SEED, false)
		else:
			_deal(_chance())
	rebuild()
	_stand()
	if game.is_over():
		_count_up()
		render()
	else:
		_others()


## Nothing has been played on this device yet.
func is_new() -> bool:
	return int(data["first"][1]) == 0 and int(data["dealt"][0]) == 0


func is_first_hand() -> bool:
	return is_new() and game.seed_value == FIRST_SEED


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
	_stand()
	render()
	_fit_page()


func _fonts() -> void:
	# A word must come from one font: Bungee has Latin letters only, and not all of them.
	var poster := Look.font("res://fonts/Bungee-Regular.ttf", 400)
	f_num = Look.font("res://fonts/Manrope-Variable.ttf", 800)
	f_title = poster if Screen.poster_speaks(TranslationServer.get_locale()) else Look.font("res://fonts/Manrope-Variable.ttf", 800)
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 600)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 800)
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
		Display.large_text, sentence.text, go_btn.text, f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── hands and matches ───────────────────────────────────────────────────────
func _forget() -> void:
	_asked += 1
	picked = []
	way = -1
	said = ""


## The chosen first deal and a deal played again are not `by_chance`, so the score sheet does not count them.
func _deal(seed_: int, by_chance: bool = true) -> void:
	_run += 1
	_forget()
	game = Deal.deal(seed_, str(data["rules"]), bool(data["locks"]))
	data["counted"] = false
	data["chairs"] = [-1, -1, -1, -1]
	if by_chance:
		data["dealt"] = Save.logged(data["dealt"], game)


## The same deal played again with somebody else's cards. It changes nothing in the match.
func is_replay() -> bool:
	return game.chair > 0


func is_match_over() -> bool:
	return data["counted"] and data["totals"].max() >= int(data["target"])


func next_hand() -> void:
	_deal(_chance())
	_begin()


func new_match() -> void:
	at_rest()
	data["target"] = data["next_target"]
	data["totals"] = [0, 0, 0, 0]
	_deal(_chance())
	_begin()


## The player gets the cards this neighbour had, and the neighbour the player's.
func take_chair(seat: int) -> void:
	if not data["counted"]:
		return
	_run += 1
	_forget()
	game = Deal.deal(game.seed_value, game.rules, game.locks, seat)
	_begin()


func _begin() -> void:
	_guard()
	persist()
	Feedback.play("page", self)
	_stand()
	render()
	_others()


## Adds the hand on the table to the match, once; a deal played again only notes its points.
func _count_up() -> void:
	if not game.is_over():
		return
	if is_replay():
		data["chairs"][game.chair] = game.points()[0]
		persist()
		return
	if data["counted"]:
		return
	data["counted"] = true
	var lost: Array = game.points()
	data["totals"] = range(4).map(func(s: int) -> int: return int(data["totals"][s]) + lost[s])
	data["chairs"] = [lost[0], -1, -1, -1]
	data["first"] = [data["first"][0] + (1 if game.winner == 0 else 0), data["first"][1] + 1]
	if is_match_over():
		data["played"] = int(data["played"]) + 1
		if has_won():
			data["won"] = int(data["won"]) + 1
		review.record_completion(int(data["played"]))
	persist()


## Fewer points than anybody else, or as few as the best of them.
func has_won() -> bool:
	return data["totals"][0] <= data["totals"].min()


func is_mine() -> bool:
	return game.turn == 0 and not game.is_over()


# ── the others ──────────────────────────────────────────────────────────────
## The same place in the same deal always thinks the same, so taking back changes nobody's mind.
func _seed() -> int:
	return hash("%d/%d/%s" % [game.seed_value, game.chair, str(game.plays)])


## Lets the others play until it is the player's turn or the hand is over.
func _others() -> void:
	var run := _run
	if not is_inside_tree():
		return
	while not is_mine() and not game.is_over():
		var brain := Brain.new()
		brain.begin(Brain.look(game, game.turn), Brain.TRIES[data["level"]], _seed())
		if instant:
			while not brain.is_done():
				brain.step()
		else:
			render()
			var from := Time.get_ticks_msec()
			var rest: float = LOOK_AT_ROUND if game.top.is_empty() and not game.plays.is_empty() else PAUSE
			while Time.get_ticks_msec() - from < rest * 1000.0 or not brain.is_done() or sheet_layer.get_child_count() > 0:
				var until := Time.get_ticks_msec() + THINK_MS
				while not brain.is_done() and Time.get_ticks_msec() < until:
					brain.step()
				await get_tree().process_frame  # nobody plays behind an open sheet
				if run != _run or not is_inside_tree():
					return
		_put(brain.best()[0])
	_after_move()


## Cards go to the house, or the player on turn passes.
func _put(cards: Array) -> bool:
	if cards.is_empty():
		if not game.pass_by():
			return false
		Feedback.play("tap", self)
		return true
	if not game.play(cards):
		return false
	Feedback.play("place", self)
	_build_up()
	return true


## A storey is added to the house.
func _build_up() -> void:
	var to := float(game.storeys().size())
	if _rise != null and _rise.is_valid():
		_rise.kill()
	if instant or motion.reduced_motion:
		house.grown = to
		return
	house.grown = minf(house.grown, to - 1.0) if to > 1.0 else 0.0
	_rise = create_tween()
	_rise.tween_method(func(x: float) -> void:
		house.grown = x
		house.queue_redraw(), house.grown, to, 0.34).set_trans(Tween.TRANS_BACK if to > 1.0 else Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## The house as it stands, without movement.
func _stand() -> void:
	if _rise != null and _rise.is_valid():
		_rise.kill()
	if house != null:
		house.grown = float(game.storeys().size())


func _after_move() -> void:
	_guard()
	if game.is_over():
		_count_up()
		Feedback.play("solve" if game.winner == 0 else "chime", self)
		if game.winner == 0 and not instant:
			motion.celebrate(fx_layer, house.get_global_rect().get_center(), [Palette.GOLD, pal["main"], pal["panel"]])
	else:
		persist()
	render()


# ── play ────────────────────────────────────────────────────────────────────
func _deaf() -> bool:
	return not instant and Time.get_ticks_msec() < _guarded


func _guard() -> void:
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)


## A card is lifted or put back.
func on_card(card: int) -> void:
	if game.is_over() or not card in game.hand(0):
		return
	if card in picked:
		picked.erase(card)
	elif picked.size() < 5:
		picked.append(card)
	else:
		picked = [card]
	picked.sort()
	_asked += 1
	way = -1
	said = ""
	Feedback.play("tap", self)
	render()


## Lifts the next thing that can be played.
func on_ways() -> void:
	if not is_mine() or ways.is_empty():
		return
	_asked += 1
	way = (way + 1) % ways.size()
	said = ""
	picked = ways[way].duplicate()
	picked.sort()
	Feedback.play("tap", self)
	render()


## Tries the possible plays in many deals that fit what the player has seen, lifts the best one and says why.
func on_hint() -> void:
	if not is_mine():
		return
	Feedback.play("tap", self)
	_forget()
	var brain := Brain.new()
	brain.begin(Brain.look(game, 0), Brain.HINT_TRIES, _seed())
	var asked := _asked
	hint_btn.on = true
	hint_btn.queue_redraw()
	while not brain.is_done():
		var until := Time.get_ticks_msec() + THINK_MS
		while not brain.is_done() and (instant or Time.get_ticks_msec() < until):
			brain.step()
		if not instant:
			await get_tree().process_frame
			if asked != _asked or not is_inside_tree():
				return
	var best := brain.best()
	picked = best[0].duplicate()
	picked.sort()
	said = Words.reason(game, picked, brain.tried, best[1])
	render()


## Back to before the player's last move. The others then do what they would have done anyway.
func on_back() -> void:
	if not can_go_back() or _deaf():
		return
	_run += 1
	game = game.before_last_of(0)
	_forget()
	_guard()
	_stand()
	Feedback.play("page", self)
	persist()
	render()


## While a hand is being played. Once it is over, its cards have been seen and it counts.
func can_go_back() -> bool:
	return is_mine() and game.plays.any(func(p: Array) -> bool: return p[0] == 0)


## The main button: Play, Pass or Count up.
func on_go() -> void:
	if _deaf():
		return
	if game.is_over():
		sheets.open_hand()
		return
	if not is_mine() or not _put(picked):
		return
	_forget()
	if not game.is_over():
		persist()
		render()
	_others()


## A setting changed: it counts at once.
func settings_changed() -> void:
	Cards.four_colors = bool(data["four_colors"])
	persist()
	render()


## A match is over and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, is_match_over())


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if house == null or not is_inside_tree():
		return
	var mine := is_mine()
	ways = game.options() if mine else []
	_render_house()
	var cards: Array = game.hand(0)
	picked = picked.filter(func(c: int) -> bool: return c in cards)
	hand_view.show_cards(cards, _faces(cards), picked)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text if said == "" or picked.is_empty() else ", ".join(PackedStringArray(_faces(picked).map(func(f: int) -> String: return Words.card(f)))) + ". " + sentence.text
	hint_btn.disabled = not mine
	hint_btn.on = said != ""
	ways_btn.disabled = ways.is_empty()
	ways_btn.on = way >= 0
	back_btn.disabled = not can_go_back()
	for b in [hint_btn, ways_btn, back_btn]:
		b.queue_redraw()
	go_btn.text = Words.action(self)
	go_btn.accessibility_name = go_btn.text
	var works: bool = game.is_over() or mine and (game.can_pass() if picked.is_empty() else game.refusal(picked) == "")
	go_btn.disabled = not works
	Screen.dress(self, go_btn, works and (not picked.is_empty() or game.is_over() or ways.is_empty() or said != ""))
	_fitted = 0  # dressing sets the text size again
	_fit_page()


func _faces(cards: Array) -> Array:
	return cards.map(func(c: int) -> int: return Combo.face(c, game.rules))


func _render_house() -> void:
	house.storeys = game.storeys().map(func(p: Array) -> Dictionary: return {"seat": p[0], "name": Words.name_of(p[0]), "cards": _faces(p[1])})
	house.pinned = not game.top.is_empty()
	house.flag = game.top_seat if game.top.is_empty() and not game.plays.is_empty() or game.is_over() else -1
	house.accessibility_name = Words.table(self)
	house.queue_redraw()
	doors.doors = range(1, 4).map(func(s: int) -> Dictionary: return {"seat": s, "name": Words.name_of(s), "line": Words.door(self, s),
		"count": game.hand(s).size(), "turn": game.turn == s and not game.is_over(), "out": game.has_passed(s) and not game.is_over()})
	doors.accessibility_name = Words.doors(self)
	doors.queue_redraw()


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
					nudges.offer(not game.is_over(), Words.NAMES[1 + game.seed_value % 3], int(data["first"][1]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
