extends Control
## Box Forecast: the state of the open box and what the player does. The arithmetic is rules.gd, a box as data box.gd,
## the dice dice.gd, the boxes with known rolls boards.gd; box_view.gd draws; screen.gd builds the page, fit.gd sizes
## it, every sentence is in words.gd and the sheets in sheets.gd and the files it names. See ../DESIGN.md.

const Rules = preload("res://scripts/rules.gd")
const Box = preload("res://scripts/box.gd")
const Dice = preload("res://scripts/dice.gd")
const Boards = preload("res://scripts/boards.gd")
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
const GUARD := 0.6  # seconds in which a second tap on the big button does nothing after a box has ended

var data: Dictionary = {}  # see save.gd
var mode := "alone"  # alone, two (people with one phone) or known (rolls)
var box: Dictionary = {}  # see box.gd
var up := 0  # the plates that stand
var picked := 0  # the plates chosen for this throw, still standing
var fits := 0  # the plates that can join them
var over := false
var master := 0  # what the harbour master leaves with these dice
var hint := {}  # the advice on the screen
var said := ""  # what words.gd says instead of the usual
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
var view
var title: Label
var place: Label
var sentence: Label
var header_row: Control
var sentence_row: Control
var tool_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var games_btn: Button
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var undo_btn: Button
var side_btn: Button  # one die, or the look back at the end
var go_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _guarded := 0  # until when the big button is deaf, in ms


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


func _process(_delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built
	if view != null and sheet_layer != null:
		view.set_process(sheet_layer.get_child_count() == 0)  # nobody sees the sea behind a sheet


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its box.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter()
	rebuild()


func persist() -> void:
	var key := str(box["size"])
	match mode:
		"alone":
			data["alone"][key] = box
		"two":
			data["two"][key]["box"] = box
		"known":
			if box["turns"].is_empty():
				data["boards"].erase(str(data["board"]))
			else:
				data["boards"][str(data["board"])] = box["turns"]
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its box.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


## Shows the box the saved data points at, or opens a fresh one.
func _enter() -> void:
	mode = data["mode"]
	var size: int = data["size"]
	var key := str(size)
	match mode:
		"known":
			box = Boards.resume(data["board"], data["boards"].get(str(data["board"])))
		"two":
			if not data["two"].has(key):
				data["two"][key] = {"box": Box.open(size, Dice.new_seed()), "points": [[], []]}
			box = data["two"][key]["box"]
		_:
			if not data["alone"].has(key):
				data["alone"][key] = Box.open(size, Dice.new_seed())
			box = data["alone"][key]
	_look()


## Works out everything that follows from the box.
func _look() -> void:
	up = Box.standing(box)
	over = Box.over(box)
	picked = 0
	hint = {}
	said = ""
	master = Box.master(box["size"], box["seed"]) if over and mode == "alone" else 0
	_reckon()


func _reckon() -> void:
	fits = Rules.fitting(box["size"], up, Box.total(box), picked) if Box.waiting(box) else 0


func match_points() -> Array:
	return data["two"][str(box["size"])]["points"]


## Whose box is on the table, 0 or 1.
func player() -> int:
	var n: int = match_points()[0].size() + match_points()[1].size()
	return (n - 1 if over else n) % 2


func round_no() -> int:
	return maxi(1, match_points()[player()].size() + (0 if over else 1))


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The box stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	view.plate_pressed.connect(on_plate)
	view.dial_pressed.connect(func() -> void: sheets.open_dial())
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render()
	view.show_now(self)
	_fit_page()


func _fonts() -> void:
	f_num = Look.font("res://fonts/Bitter-Variable.ttf", 850)
	# Bitter has a few stray Greek letters, which would mix with another font inside one word.
	f_title = Look.font("res://fonts/%s-Variable.ttf" % ("SofiaSans" if TranslationServer.get_locale() == "el" else "Bitter"), 800)
	f_ui = Look.font("res://fonts/SofiaSans-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/SofiaSans-Variable.ttf", 750)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	f_title.fallbacks = [f_ui_bold] as Array[Font] + f_title.fallbacks


func _resized() -> void:
	_fit_page.call_deferred()


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or go_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, go_btn.text, side_btn.text, side_btn.visible, undo_btn.visible, box["size"], f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── play ────────────────────────────────────────────────────────────────────
## A tap on a plate chooses it, or gives it back. One that cannot join the others starts a new choice.
func on_plate(n: int) -> void:
	var bit := Rules.bit(n)
	if over or not bit & up:
		return
	hint = {}
	said = ""
	if not Box.waiting(box):
		said = "later"
		Feedback.play("error", self)
	elif bit & picked:
		picked ^= bit
		Feedback.play("tap", self)
	else:
		var sum := Box.total(box)
		if not Rules.ways_with(box["size"], up, sum, picked | bit).is_empty():
			picked |= bit
			Feedback.play("tap", self)
		elif not Rules.ways_with(box["size"], up, sum, bit).is_empty():
			picked = bit
			Feedback.play("tap", self)
		else:
			said = "misfit"
			Feedback.play("error", self)
			view.refuse(n)
	_reckon()
	if picked == up and Rules.points(picked) == Box.total(box):
		_put_down()  # nothing is left to roll for
		return
	render()
	view.show_marks(self)


## The plates that stay bright: those that can join the choice; once it is complete, all that could begin another one.
func lit() -> int:
	return Rules.fitting(box["size"], up, Box.total(box), 0) if chosen() else fits


func chosen() -> bool:
	return Box.waiting(box) and picked > 0 and Rules.points(picked) == Box.total(box)


## May the next roll be made with one die?
func one_allowed() -> bool:
	return mode != "known" and not over and (chosen() or not Box.waiting(box)) and Rules.can_take_one(up ^ picked)


## The big button: put the chosen plates down and roll, or open the next box.
func on_go(dice: int = 2) -> void:
	if over:
		if instant or Time.get_ticks_msec() >= _guarded:
			next_box()
		return
	if Box.waiting(box):
		if not chosen():
			return
		box = Box.put_down(box, picked)
		Feedback.play("place", self)
	else:
		Feedback.play("tap", self)
	box = Box.throw(box, dice)
	_look()
	if over:
		_finish()
	persist()
	render()
	view.play(self)


func on_side() -> void:
	if over:
		if instant or Time.get_ticks_msec() >= _guarded:  # the second of two quick taps on Roll is not meant for this
			sheets.open_account()
	elif one_allowed():
		on_go(1)


func _put_down() -> void:
	box = Box.put_down(box, picked)
	_look()
	_finish()
	persist()
	render()
	view.play(self)


func on_undo() -> void:
	if mode != "known" or box["turns"].size() < 2:
		return
	box = Box.back(box)
	_look()
	Feedback.play("tap", self)
	persist()
	render()
	view.show_now(self)


func _finish() -> void:
	var left := Rules.points(up)
	var won := left == 0
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)
	var key := str(box["size"])
	match mode:
		"known":
			if not won:
				Feedback.play("error", self)
				return  # a dead end, not an end: Undo goes back
			var at := str(data["board"])
			data["done"][at] = maxi(1 if data["helped"].has(at) else 2, int(data["done"].get(at, 0)))
			data["helped"].erase(at)
		"two":
			match_points()[0 if match_points()[0].size() == match_points()[1].size() else 1].append(left)
		_:
			if not data["again"].has(key):
				var old: Array = data["log"].get(key, [0, 0, 0, 999, 0])
				data["log"][key] = [old[0] + 1, old[1] + int(won), old[2] + left, mini(old[3], left), old[4] + master]
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on when the save was lost
	review.record_completion(int(data["finished"]))
	Feedback.play("solve" if won else "chime", self)


## The box after this one: fresh dice, the other player, or the next board that is not done yet.
func next_box() -> void:
	at_rest()
	match mode:
		"known":
			var i := next_board()
			if i < 0:
				sheets.open_games()
			else:
				open_board(i)
			return
		"two":
			if match_points()[1].size() == Save.ROUNDS:
				data["two"][str(box["size"])]["points"] = [[], []]
	if mode == "alone":
		data["again"].erase(str(box["size"]))
	_fresh(Dice.new_seed())


## The same dice once more; the log does not count this box.
func play_again() -> void:
	if mode != "alone" or not over:
		return
	data["again"][str(box["size"])] = true
	_fresh(box["seed"])


func _fresh(seed_value: int) -> void:
	box = Box.open(box["size"], seed_value)
	_look()
	persist()
	Feedback.play("page", self)
	render()
	view.show_now(self, true)


## Another way to play, or another size of box. The one on the table stays as it is for the next time.
func choose(what: String, size: int) -> void:
	persist()
	data["mode"] = what
	data["size"] = size
	_enter()
	persist()
	Feedback.play("page", self)
	render()
	view.show_now(self, true)


func open_board(i: int) -> void:
	persist()
	data["mode"] = "known"
	data["board"] = clampi(i, 0, Boards.count() - 1)
	if data["boards"].has(str(i)) and Box.shut(Boards.resume(i, data["boards"][str(i)])):
		data["boards"].erase(str(i))  # a shut box opens afresh
	_enter()
	persist()
	Feedback.play("page", self)
	render()
	view.show_now(self, true)


## The next board that is not done yet; after the last one, the first that is left. -1 when all are done.
func next_board() -> int:
	for step in range(1, Boards.count()):
		var i: int = (int(data["board"]) + step) % Boards.count()
		if not data["done"].has(str(i)):
			return i
	return -1


# ── the hint ────────────────────────────────────────────────────────────────
## First how many ways there are, then which plates are best and why, then it chooses them. The player still rolls.
func on_hint() -> void:
	if over:
		return
	if not hint.is_empty() and hint["do"] == "plates":
		if hint["level"] == 0:
			hint["level"] = 1
		else:
			picked = hint["plates"]
			hint = {}
			_reckon()
			if picked == up:
				Feedback.play("tap", self)
				_put_down()
				return
	elif Box.waiting(box) and not chosen():
		_advise()
	elif one_allowed():
		hint = {"do": "dice", "dice": Rules.best_dice(box["size"], up ^ picked)}
	said = ""
	Feedback.play("tap", self)
	persist()
	render()
	view.show_marks(self)


func _advise() -> void:
	var size: int = box["size"]
	var sum := Box.total(box)
	var all := Rules.ways(size, up, sum)
	if mode == "known":
		data["helped"][str(data["board"])] = true
		var way := Rules.safe_way(size, up, box["rolls"], box["turns"].size() - 1)
		if way == 0:
			hint = {"do": "back"}
			return
		hint = {"do": "plates", "level": 0, "ways": all.size(), "safe": Boards.safe_ways(box)[0], "plates": way, "forecast": 0.0, "next": -1.0}
		return
	var best := Rules.best_way(size, up, sum)
	var next := -1.0
	for g in all:
		if g != best and (next < 0.0 or Rules.forecast(size, up ^ g) < next):
			next = Rules.forecast(size, up ^ g)
	hint = {"do": "plates", "level": 0, "ways": all.size(), "plates": best, "forecast": Rules.forecast(size, up ^ best), "next": next}


## The plates the hint points at.
func ring() -> int:
	return hint["plates"] if hint.get("do") == "plates" and hint["level"] > 0 else 0


## The number on the dial: what stands at the end on average, or what does stand. With known rolls there is no chance;
## the dial counts the points that still stand.
func forecast() -> float:
	return float(Rules.points(up)) if over or mode == "known" else Box.forecast(box)


## A box is over and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, over)


## sheets.gd calls this before it opens.
func let_go() -> void:
	said = ""


# ── render ──────────────────────────────────────────────────────────────────
## Words and buttons. The picture is shown by view.show_now(), show_marks() or play().
func render() -> void:
	if view == null or not is_inside_tree():
		return
	place.text = Words.place(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = (Words.tray(self) + ". " if Words.tray(self) != "" else "") + sentence.text
	var won := over and up == 0
	var dead: bool = mode == "known" and over and not won
	go_btn.text = Words.go(self)
	go_btn.accessibility_name = go_btn.text
	go_btn.disabled = dead or (not over and Box.waiting(box) and not chosen())
	side_btn.visible = (over and mode != "known") or one_allowed()
	side_btn.text = I18n.t("Look back") if over else I18n.t("One die")
	side_btn.accessibility_name = side_btn.text
	hint_btn.disabled = over or not ((Box.waiting(box) and not chosen()) or one_allowed())
	hint_btn.on = not hint.is_empty()
	undo_btn.visible = mode == "known"
	undo_btn.disabled = box["turns"].size() < 2
	for b in [hint_btn, undo_btn]:
		b.queue_redraw()
	view.still = instant or motion.reduced_motion
	view.name_all(self)
	_fitted = 0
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
			if is_node_ready() and not box.is_empty():
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not over and box["turns"].size() > 1, str(Rules.plates(up).size()), int(data["finished"]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(what: String) -> void:
	QaStage.enter(self, what)
