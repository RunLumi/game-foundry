extends Control
## Goodnight Row: the open house and what the player does to it. The rules are lights.gd, the houses houses.gd;
## house_view.gd draws; screen.gd builds the street, every sentence is in words.gd, and the pages (menu, all
## houses, help) are pages.gd, street_page.gd and help_page.gd. See ../DESIGN.md.

const Lights = preload("res://scripts/lights.gd")
const Houses = preload("res://scripts/houses.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Pages = preload("res://scripts/pages.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const GUARD := 0.5  # seconds in which a second tap on Next house does nothing
const PAST := 300  # steps that can be undone

var data: Dictionary = {}  # see save.gd
var index := 0  # which of all houses is open
var house: Dictionary = {}
var pressed := 0  # windows pressed an odd number of times, as bits
var presses := 0  # presses made, every one counted
var lit := 0
var solved := false
var past: Array = []  # [pressed, presses, helped] before each step, for Undo
var ring := -1  # the window the hint points at
var ring_left := 0  # how many presses the hint counted
var last_grade := 0  # how this house was just put to sleep (save.gd), 0 when it was found asleep
var instant := false  # no waiting for animation (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_title: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var pages: Pages
var house_view
var frame: MarginContainer
var under: ColorRect
var page_layer: Control
var sentence: Label
var sign_btn: Button
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var again_btn: Button
var next_btn: Button
var quit_app: Callable  # replaced by tests, so no test really quits
var _back_frame := -9
var _guarded := 0  # until when Next house is deaf, in ms


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a page first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its house.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter(int(data["house"]))
	rebuild()


func persist() -> void:
	data["house"] = index
	data["reduced_motion"] = motion.reduced_motion
	if presses == 0:
		data["boards"].erase(str(index))
	else:
		data["boards"][str(index)] = [pressed, presses]
	Save.write(data)


## Replaces the saved data with a backup's, and shows its house.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The house stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	f_title = Look.font("res://fonts/Piazzolla-Variable.ttf", 800)
	f_ui = Look.font("res://fonts/Manrope-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Manrope-Variable.ttf", 750)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	pages = Pages.new(self)
	Screen.build(self)
	house_view.pressed_at.connect(on_press)
	house_view.open(house, index)
	SafeArea.attach(frame)
	Display.apply(self)
	render(false)


func _resized() -> void:
	render(false)


# ── a house ─────────────────────────────────────────────────────────────────
## Loads a house as it was left.
func _enter(i: int) -> void:
	index = clampi(i, 0, Houses.count() - 1)
	house = Houses.all()[index]
	var kept := Save.board(data["boards"].get(str(index)), index)
	pressed = kept[0] if not kept.is_empty() else 0
	presses = kept[1] if not kept.is_empty() else 0
	past.clear()
	ring = -1
	last_grade = 0
	_look()
	if solved and not data["done"].has(str(index)):  # a backup written by hand: a dark house counts as asleep
		data["done"][str(index)] = Save.FEWEST if presses <= int(house["par"]) else Save.ALONE


func _look() -> void:
	lit = Lights.lights(house["front"], house["start"], pressed)
	solved = lit == 0


func open_house(i: int) -> void:
	persist()
	_enter(i)
	persist()
	Feedback.play("page", self)
	house_view.open(house, index)
	render(false)
	if not instant:
		motion.slide_swap(house_view)


## The next house down the row that is still lit; after the last one, the first that is left. -1 when all sleep.
func next_house() -> int:
	for step in range(1, Houses.count()):
		var i := (index + step) % Houses.count()
		if not data["done"].has(str(i)):
			return i
	return -1


# ── play ────────────────────────────────────────────────────────────────────
func _helped() -> bool:
	return data["helped"].has(str(index))


func _remember() -> void:
	past.append([pressed, presses, _helped()])
	if past.size() > PAST:
		past.pop_front()


## One press: this window and the ones right beside, above and below it switch.
func on_press(i: int) -> void:
	if solved or i < 0 or i >= int(house["front"]["n"]) or presses >= Save.MOST_PRESSES:
		return
	_remember()
	_switch(i)
	if solved:
		_finish()
	else:
		Feedback.play("place", self)
	persist()
	render(true)


## Presses window `i`. When the hint points at a window that is pressed, pressing it takes that press back:
## the count goes down by one, as Undo would have done.
func _switch(i: int) -> void:
	var back := ring == i and bool(pressed >> i & 1) and presses > 0
	pressed ^= 1 << i
	presses += -1 if back else 1
	ring = -1
	_look()


func on_undo() -> void:
	if solved or past.is_empty():
		return
	var was: Array = past.pop_back()
	pressed = was[0]
	presses = was[1]
	if was[2]:
		data["helped"][str(index)] = true
	else:
		data["helped"].erase(str(index))
	ring = -1
	_look()
	Feedback.play("tap", self)
	persist()
	render(true)


## The house as it first stood. Can be undone, except after it has gone to sleep.
func on_again() -> void:
	if presses == 0:
		return
	if solved:
		past.clear()
	else:
		_remember()
	pressed = 0
	presses = 0
	ring = -1
	last_grade = 0
	data["helped"].erase(str(index))
	_look()
	Feedback.play("tap", self)
	persist()
	render(true)


## First the hint points at a window of a shortest way and says how many presses are left; asked again, it
## presses that window. A window that was pressed to no purpose is pointed at first.
func on_hint() -> void:
	if solved:
		return
	var way := Lights.shortest(house["front"], lit)
	if way <= 0:
		return
	var at := -1
	for i in int(house["front"]["n"]):
		if way >> i & 1 and (at < 0 or (pressed >> i & 1 and not pressed >> at & 1)):
			at = i
	if ring == at:
		if presses >= Save.MOST_PRESSES:
			return
		_remember()
		data["helped"][str(index)] = true
		ring = at
		_switch(at)
		if solved:
			_finish()
		else:
			Feedback.play("place", self)
		persist()
		render(true)
		return
	ring = at
	ring_left = Lights.count(way)
	Feedback.play("tap", self)
	render(false)


func _finish() -> void:
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)
	last_grade = Save.HELPED if _helped() else Save.FEWEST if presses <= int(house["par"]) else Save.ALONE
	data["done"][str(index)] = maxi(last_grade, int(data["done"].get(str(index), 0)))
	data["helped"].erase(str(index))
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on when the save was lost
	review.record_completion(int(data["finished"]))
	Feedback.play("solve", self)


func on_next() -> void:
	if not solved or (not instant and Time.get_ticks_msec() < _guarded):
		return
	at_rest()
	var i := next_house()
	if i < 0:
		pages.open_houses()
	else:
		open_house(i)


## A house sleeps and the player walks on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, solved)


## On the very first house, before anything is pressed, a frame shows the window to press. -1 otherwise.
func first_press() -> int:
	if index != 0 or presses != 0 or solved or not data["done"].is_empty():
		return -1
	var way := Lights.shortest(house["front"], lit)
	for i in int(house["front"]["n"]):
		if way >> i & 1:
			return i
	return -1


# ── render ──────────────────────────────────────────────────────────────────
func render(moving: bool = true) -> void:
	if house_view == null or not is_inside_tree():
		return
	house_view.show_state(lit, pressed, ring if ring >= 0 else first_press(), solved, moving and not instant and not motion.reduced_motion)
	for i in house_view.buttons.size():
		house_view.buttons[i].accessibility_name = Words.window(self, i)
		house_view.buttons[i].disabled = solved
	sign_btn.text = Words.place(index)
	sign_btn.accessibility_name = I18n.t("All houses") + ". " + sign_btn.text
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	next_btn.visible = solved
	next_btn.text = I18n.t("Next house") if next_house() >= 0 else I18n.t("All houses")
	next_btn.accessibility_name = next_btn.text
	undo_btn.visible = not solved
	hint_btn.visible = not solved
	undo_btn.disabled = past.is_empty()
	again_btn.disabled = presses == 0
	hint_btn.on = ring >= 0
	for b in [hint_btn, undo_btn, again_btn]:
		b.queue_redraw()
	Screen.fit(self)


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		using_keys = true
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		using_keys = false


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and page_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the page on top first, then saves and leaves. Android 16 reports a
			# Back key twice within a frame (a swipe or the button on the screen only once).
			var again := Engine.get_process_frames() - _back_frame <= 1
			_back_frame = Engine.get_process_frames()
			if not again and is_node_ready() and not pages.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and not house.is_empty():
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not solved and presses > 0, Words.place(index).replace(" · ", " "), data["done"].size(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
