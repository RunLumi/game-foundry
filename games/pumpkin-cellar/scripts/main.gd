extends Control
## Pumpkin Cellar: the state of the open garden and what the player does. The rules are garden.gd, the search for the
## hint solver.gd, the gardens gardens.gd; garden_view.gd draws; screen.gd builds the page, fit.gd sizes it, every
## sentence is in words.gd and the sheets in sheets.gd and gardens_sheet.gd. See ../DESIGN.md.

const Garden = preload("res://scripts/garden.gd")
const Gardens = preload("res://scripts/gardens.gd")
const Solver = preload("res://scripts/solver.gd")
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
const GUARD := 0.6  # seconds in which a second tap on Next garden does nothing

var data: Dictionary = {}  # see save.gd
var index := 0  # which of all gardens is open
var garden: Dictionary = {}
var boxes := 0  # the pumpkins, see garden.gd
var man := 0  # the badger
var past: Array = []  # earlier positions [boxes, man], for Undo; kept in the save
var picked := 0  # the pumpkin that was tapped
var trips := {}  # where it can go, see garden.gd trips()
var hint := {}  # the advice on the screen: what solver.gd says, and "level"
var said := ""  # what words.gd says instead of the usual
var solved := false
var instant := false  # no waiting for animation or threads (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var garden_view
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
var gardens_btn: Button
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var undo_btn: Button
var over_btn: Button
var next_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _guarded := 0  # until when Next garden is deaf, in ms
var _task := -1  # the search in the worker thread
var _asked := []  # the position it was asked about
var _answer := {}
var _want := false  # a hint was asked for while an older search was still running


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
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_collect()


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its garden.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter(int(data["garden"]))
	rebuild()


func persist() -> void:
	data["garden"] = index
	data["reduced_motion"] = motion.reduced_motion
	if past.is_empty() and boxes == garden["start"] and man == garden["man"]:
		data["boards"].erase(str(index))
	else:
		data["boards"][str(index)] = Garden.pack(boxes, man)
	if past.is_empty() or solved:
		data["past"].erase(str(index))
	else:
		data["past"][str(index)] = past.map(func(p: Array) -> Array: return Garden.pack(p[0], p[1]))
	Save.write(data)


## Replaces the saved data with a backup's, and shows its garden.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The garden stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	garden_view.tapped.connect(on_square)
	garden_view.picked_up.connect(pick)
	garden_view.let_go.connect(on_pull)
	garden_view.open(garden, index)
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render()
	garden_view.show_now(self)
	_fit_page()


func _fonts() -> void:
	f_num = Look.font("res://fonts/Commissioner-Variable.ttf", 750)
	f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 900)
	f_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 480)
	f_ui_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	if garden_view != null:
		garden_view.queue_redraw()


## Called every frame, because the window and the fonts settle late; works only when something changed.
func _fit_page() -> void:
	if scroll == null or margin == null or next_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, next_btn.text, next_btn.visible, garden.get("w"), garden.get("h"), f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── a garden ────────────────────────────────────────────────────────────────
## Loads a garden as it was left.
func _enter(i: int) -> void:
	index = clampi(i, 0, Gardens.count() - 1)
	garden = Gardens.open(index)
	var left := Garden.unpack(garden, data["boards"].get(str(index)))
	boxes = left[0] if not left.is_empty() else garden["start"]
	man = left[1] if not left.is_empty() else garden["man"]
	past = []
	if not left.is_empty():
		for p in data["past"].get(str(index), []):
			var then := Garden.unpack(garden, p)
			if not then.is_empty():
				past.append(then)
	if boxes != garden["start"] and (past.is_empty() or past[0] != [garden["start"], garden["man"]]):
		past.push_front([garden["start"], garden["man"]])  # the way back to the beginning is never lost
	_quiet()
	solved = Garden.is_done(garden, boxes)


func _quiet() -> void:
	picked = 0
	trips = {}
	hint = {}
	said = ""
	_asked = []
	_want = false


func open_garden(i: int) -> void:
	persist()
	_enter(i)
	persist()
	Feedback.play("page", self)
	garden_view.open(garden, index)
	render()
	garden_view.show_now(self)
	if not instant:
		motion.slide_swap(garden_view)


## The next garden that is not done yet; after the last one, the first that is left. -1 when all are done.
func next_garden() -> int:
	for step in range(1, Gardens.count()):
		var i := (index + step) % Gardens.count()
		if not data["done"].has(str(i)):
			return i
	return -1


# ── play ────────────────────────────────────────────────────────────────────
## A tap: on a pumpkin it is chosen; then on a dot it is rolled there; on free floor the badger walks.
func on_square(bit: int) -> void:
	if solved or not bit & garden["floor"]:
		return
	if bit & boxes:
		if bit == picked:
			_quiet()
			_say("")
		else:
			pick(bit)
	elif picked and trips.has(bit):
		_roll(trips[bit])
	elif picked:
		_quiet()
		_say("no")
	elif bit == man:
		_quiet()
		_say("badger")
	elif bit & Garden.reach(garden, boxes, man):
		_walk(bit)
	else:
		_quiet()
		_say("far")


func pick(bit: int) -> void:
	if solved or not bit & boxes:
		return
	var advice := hint if hint.get("from") == bit else {}
	_quiet()
	hint = advice  # who takes the pumpkin of the hint still sees where it goes
	trips = Garden.trips(garden, boxes, man, bit)
	if trips.is_empty():
		Feedback.play("error", self)
		_say("held")
		return
	picked = bit
	Feedback.play("tap", self)
	_say("where" if hint.get("level", 0) > 0 else "picked")


## A pumpkin was pulled and let go. `bit` is 0 when it was let go where it cannot go, and its own square when it was
## put back.
func on_pull(box: int, bit: int) -> void:
	if solved or box != picked:
		return
	if trips.has(bit):
		_roll(trips[bit])
	else:
		_quiet()
		_say("" if bit == box else "no")


func _say(what: String) -> void:
	said = what
	render()
	garden_view.show_marks(self)


func _walk(bit: int) -> void:
	var steps := Garden.walk(garden["floor"] & ~boxes, man, bit).map(func(d: int) -> Array: return [d, false])
	var before := man
	man = bit
	_quiet()
	Feedback.play("tap", self)
	persist()
	render()
	garden_view.play(self, boxes, before, steps)


## One pumpkin goes one way; one tap on Undo takes all of it back.
func _roll(pushes: Array) -> void:
	var then := Garden.perform(garden, boxes, man, pushes)
	if then["steps"].is_empty():
		return
	var before := [boxes, man]
	past.append(before)
	if past.size() > Save.PAST:
		past.remove_at(1)  # the beginning stays
	boxes = then["boxes"]
	man = then["man"]
	_quiet()
	solved = Garden.is_done(garden, boxes)
	if solved:
		_finish()
	else:
		Feedback.play("error" if Garden.stuck(garden, boxes) else "place", self)
	persist()
	render()
	garden_view.play(self, before[0], before[1], then["steps"])


func on_undo() -> void:
	if not solved and not past.is_empty():
		_back(1)


func _back(steps: int) -> void:
	var then: Array = past[past.size() - steps]
	past = past.slice(0, past.size() - steps)
	_stand(then)


func _stand(then: Array) -> void:
	boxes = then[0]
	man = then[1]
	_quiet()
	solved = false
	Feedback.play("tap", self)
	persist()
	render()
	garden_view.show_now(self)


## The garden as it was. Can be undone, except in a finished garden, which begins afresh.
func on_over() -> void:
	if solved:
		past = []
	elif boxes != garden["start"]:
		past.append([boxes, man])
		if past.size() > Save.PAST:
			past.remove_at(1)
	elif man == garden["man"]:
		return
	data["helped"].erase(str(index))
	_stand([garden["start"], garden["man"]])


# ── the hint ────────────────────────────────────────────────────────────────
## First which pumpkin, then where to, then the badger does it. When the garden cannot be finished any more: first
## that it is so, then back to where it still could.
func on_hint() -> void:
	if solved:
		return
	if _task >= 0:
		if _asked != [boxes, man]:
			_quiet()
			_want = true
			_say("think")
		return
	if not hint.is_empty():
		_more()
		return
	_quiet()
	_asked = [boxes, man]
	if instant:
		_answer = Solver.advise(garden, boxes, man, past)
		_advice()
		return
	var g := garden
	var b := boxes
	var m := man
	var p := past.duplicate()
	_task = WorkerThreadPool.add_task(func() -> void: _answer = Solver.advise(g, b, m, p))
	_say("think")


func _collect() -> void:
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if _asked == [boxes, man] and not solved:
		_advice()
	elif _want:
		on_hint()
	elif said == "think":
		_say("")


func _advice() -> void:
	hint = _answer
	hint["level"] = 0
	data["helped"][str(index)] = true
	persist()
	Feedback.play("tap", self)
	_say("back" if hint["do"] == "back" else "which")


func _more() -> void:
	if hint["do"] == "back":
		if past.is_empty():
			on_over()
		else:
			_back(mini(hint["steps"], past.size()))
	elif hint["level"] == 0:
		hint["level"] = 1
		Feedback.play("tap", self)
		_say("where")
	else:
		_roll(hint["pushes"])


## The squares the hint points at.
func ring() -> Array[int]:
	var out: Array[int] = []
	if hint.get("do") == "roll":
		out.append(hint["from"])
		if hint["level"] > 0:
			out.append(hint["to"])
	return out


# ── the end ─────────────────────────────────────────────────────────────────
func _finish() -> void:
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)
	var best := 1 if data["helped"].has(str(index)) else 2
	data["done"][str(index)] = maxi(best, int(data["done"].get(str(index), 0)))
	data["helped"].erase(str(index))
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on when the save was lost
	review.record_completion(int(data["finished"]))
	Feedback.play("solve", self)


func on_next() -> void:
	if not solved or (not instant and Time.get_ticks_msec() < _guarded):
		return
	at_rest()
	var i := next_garden()
	if i < 0:
		sheets.open_gardens()
	else:
		open_garden(i)


## A garden is done and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, solved)


## sheets.gd asks before it opens: nothing stays chosen behind a sheet.
func let_go() -> void:
	if picked:
		_quiet()
		_say("")


# ── render ──────────────────────────────────────────────────────────────────
## Words and buttons. The picture is shown by garden_view.show_now(), show_marks() or play().
func render() -> void:
	if garden_view == null or not is_inside_tree():
		return
	for bit in garden_view.buttons:
		garden_view.buttons[bit].accessibility_name = Words.square(self, bit)
	place.text = Words.place(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	next_btn.visible = solved
	next_btn.text = I18n.t("Next garden") if next_garden() >= 0 else I18n.t("All gardens")
	next_btn.accessibility_name = next_btn.text
	hint_btn.disabled = solved
	hint_btn.on = not hint.is_empty()
	undo_btn.disabled = solved or past.is_empty()
	over_btn.disabled = not solved and boxes == garden["start"] and man == garden["man"]
	for b in [hint_btn, undo_btn, over_btn]:
		b.queue_redraw()
	garden_view.still = instant or motion.reduced_motion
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
			if is_node_ready() and not garden.is_empty():
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not solved and not past.is_empty(), Words.place(self).replace(" · ", " "), data["done"].size(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
