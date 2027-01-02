extends Control
## Every Field Once: the open field map and what the player does to its road. The rules are rules.gd and the
## maps parish.gd; field_map.gd draws the land and hears the finger; layout.gd builds the screen; the clerk
## (clerk.gd) says every sentence; the pages are pages.gd, parish_page.gd and guide_page.gd. See ../DESIGN.md.

const Rules = preload("res://scripts/rules.gd")
const Parish = preload("res://scripts/parish.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Clerk = preload("res://scripts/clerk.gd")
const Pages = preload("res://scripts/pages.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Layout = preload("res://scripts/layout.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const GUARD := 0.5  # seconds in which a second tap on Next field map does nothing
const PAST := 300  # steps that can be undone
const TITLE_FONT := "res://fonts/Alegreya-Variable.ttf"
const TEXT_FONT := "res://fonts/SofiaSans-Variable.ttf"

var data: Dictionary = {}  # see save.gd
var index := 0  # which of all field maps is open
var board: Rules = null  # its rules.gd board
var road: Array = []  # true per laid stretch
var done := false
var past: Array = []  # [the road as a line, helped] before each step, for Undo
var pointing := -1  # the stretch the hint names, while it is shown
var hint: Dictionary = {}  # what rules.gd said about that stretch
var last_hint: Dictionary = {}  # the last hint on this map, for "Why?" on the help page
var trouble: Array = []  # what is wrong with the road: [{"kind", "squares"}]
var selected := -1  # the square chosen by a tap or a key, waiting for the one beside it
var last_grade := 0  # how this road was just finished (save.gd), 0 when it was found finished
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
var field_map
var frame: MarginContainer
var country  # the land round the map, country.gd
var scale_bar  # fields called at, scale_bar.gd
var page_layer: Control
var status: Label
var place_btn: Button
var help_btn: Button
var undo_btn: Button
var hint_btn: Button
var again_btn: Button
var next_btn: Button
var quit_app: Callable  # replaced by tests, so no test really quits
var _guarded := 0  # until when Next field map is deaf, in ms
var _lesson := -1  # the stretch the first lesson shows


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
## Takes over saved data (at launch, or from a restored backup) and shows its field map.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter(int(data["map"]))
	rebuild()


func persist() -> void:
	data["map"] = index
	data["reduced_motion"] = motion.reduced_motion
	if laid() == 0:
		data["roads"].erase(str(index))
	else:
		data["roads"][str(index)] = Save.line(road)
	Save.write(data)


## Replaces the saved data with a backup's, and shows its field map.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The road stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Layout.clear(self)
	f_title = Look.font(TITLE_FONT, 700)
	f_ui = Look.font(TEXT_FONT, 500)
	f_ui_bold = Look.font(TEXT_FONT, 750, {}, {"lnum": 1})
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	pages = Pages.new(self)
	Layout.build(self)
	field_map.stretch_asked.connect(on_stretch)
	field_map.square_chosen.connect(on_choose)
	field_map.placed.connect(func() -> void: Layout.survey(self))
	field_map.open(board, Parish.crops(index), road)
	SafeArea.attach(frame)
	Display.apply(self)
	render()


func _resized() -> void:
	render()


# ── a field map ─────────────────────────────────────────────────────────────
## Loads a field map as it was left.
func _enter(i: int) -> void:
	index = clampi(i, 0, Parish.count() - 1)
	board = Parish.board(index)
	road = Save.road(data["roads"].get(str(index)), index)
	if road.is_empty():
		road.resize(board.ne)
		road.fill(false)
	past.clear()
	pointing = -1
	hint = {}
	last_hint = {}
	selected = -1
	last_grade = 0
	_survey()
	_lesson = -1
	if coach_step() == 1:
		_lesson = int(board.hint(road).get("edge", -1))
	if done and not data["done"].has(str(index)):  # a backup written by hand: a finished road counts
		data["done"][str(index)] = Save.HELPED if data["helped"].has(str(index)) else Save.ALONE


## Looks the road over: finished, or what is already wrong with it.
func _survey() -> void:
	done = board.is_done(road)
	trouble = [] if done else _troubles()


## rules.gd names a fork, a field called at twice, a number passed and a ring closed too early. When the
## whole road is one closed ring and still not the answer, the ring is named more exactly: a field it misses,
## a milestone it falls short of, or two empty squares that face each other across a hedge.
func _troubles() -> Array:
	var found: Array = board.problems(road)
	if found.size() != 1 or found[0]["kind"] != Rules.P_RING:
		return found
	var deg: PackedInt32Array = board.degrees(road)
	var on_road := 0
	for c in deg.size():
		if deg[c] > 0:
			on_road += 1
	if found[0]["squares"].size() != on_road:
		return found
	for f in board.number.size():
		if board.count_in(f, deg) == 0:
			return [{"kind": "missed", "squares": Array(board.squares[f])}]
	for f in board.number.size():
		if board.number[f] >= 0 and board.count_in(f, deg) < board.number[f]:
			return [{"kind": "under", "squares": Array(board.squares[f])}]
	for pair in board.hedges:
		if deg[pair.x] == 0 and deg[pair.y] == 0:
			return [{"kind": "facing", "squares": [pair.x, pair.y]}]
	return found


func open_map(i: int) -> void:
	persist()
	_enter(i)
	persist()
	Feedback.play("page", self)
	field_map.open(board, Parish.crops(index), road)
	render()
	if not instant:
		motion.slide_swap(field_map)


## The next map along that has no finished road; after the last one, the first that is left. -1 when every
## road is finished. (data["done"] holds exactly the maps whose stored road is finished: save.gd.)
func next_map() -> int:
	for step in range(1, Parish.count()):
		var i := (index + step) % Parish.count()
		if not data["done"].has(str(i)):
			return i
	return -1


## Stretches laid.
func laid() -> int:
	return road.count(true)


## Fields the road passes through.
func called_at() -> int:
	var deg: PackedInt32Array = board.degrees(road)
	var n := 0
	for f in board.number.size():
		if board.count_in(f, deg) > 0:
			n += 1
	return n


## The first lesson, on the first map of a player who has not finished a road yet: 1 before any stretch, 2 for the next few, 3 for a
## few more, then 0. It goes on only by what the player really lays.
func coach_step() -> int:
	if index != 0 or done or int(data["finished"]) > 0:
		return 0
	var n := laid()
	return 1 if n == 0 else 2 if n < 4 else 3 if n < 8 else 0


# ── play ────────────────────────────────────────────────────────────────────
func _helped() -> bool:
	return data["helped"].has(str(index))


func _remember() -> void:
	past.append([Save.line(road), _helped()])
	if past.size() > PAST:
		past.pop_front()


## The player asks for the stretch between two squares side by side: it is laid, or lifted when it lay there.
## Nothing is refused.
func on_stretch(a: int, c: int) -> void:
	var e: int = board.between(a, c) if board != null else -1
	if done or e < 0:
		return
	_remember()
	road[e] = not road[e]
	selected = -1
	_after_move(e if road[e] else -1, a)


## A square chosen by a tap, a key or a screen reader. Chosen after a square beside it, it lays or lifts the
## stretch between the two and stays chosen, so a road can be walked square by square.
func on_choose(c: int) -> void:
	if done or c < 0 or c >= board.w * board.h:
		return
	if selected == c:
		selected = -1
	elif selected >= 0 and board.between(selected, c) >= 0:
		var from := selected
		on_stretch(from, c)
		if not done:
			selected = c
			render()
		return
	else:
		selected = c
	Feedback.play("tap", self)
	render()


func _after_move(new_stretch: int, from: int) -> void:
	var before := str(trouble)
	pointing = -1
	hint = {}
	_survey()
	if done:
		_finish()
	elif not trouble.is_empty() and str(trouble) != before:
		Feedback.play("error", self)
		field_map.pulse()
	else:
		Feedback.play("place", self)
	persist()
	render(new_stretch, from)
	if done:  # the way on is the next thing to press, also for keys and screen readers
		next_btn.grab_focus(not using_keys)


func on_undo() -> void:
	if done or past.is_empty():
		return
	var was: Array = past.pop_back()
	road.assign(Save.road(was[0], index))
	if road.is_empty():
		road.resize(board.ne)
		road.fill(false)
	if was[1]:
		data["helped"][str(index)] = true
	else:
		data["helped"].erase(str(index))
	pointing = -1
	hint = {}
	selected = -1
	_survey()
	Feedback.play("tap", self)
	persist()
	render()


## The map with no road. Can be undone, except after the road was finished: then the map is no longer
## finished, here and on the parish map.
func on_again() -> void:
	if laid() == 0:
		return
	if done:
		past.clear()
		data["done"].erase(str(index))
	else:
		_remember()
	road.fill(false)
	pointing = -1
	hint = {}
	last_hint = {}
	selected = -1
	last_grade = 0
	data["helped"].erase(str(index))
	_survey()
	Feedback.play("tap", self)
	persist()
	render()


## First the hint shows a stretch and the status line says why it must be there; asked again, it lays the
## stretch, and the road then counts as finished with help. A stretch of the player's that is not part of the
## road is shown first, and asked again, lifted.
func on_hint() -> void:
	if done:
		return
	if pointing >= 0 and not hint.is_empty():
		var e := pointing
		_remember()
		data["helped"][str(index)] = true
		road[e] = not bool(hint.get("wrong", false))
		selected = -1
		var deg: PackedInt32Array = board.degrees(road)
		var from: int = board.ends[e].x if deg[board.ends[e].x] > 1 else board.ends[e].y
		_after_move(e if road[e] else -1, from)
		return
	var h: Dictionary = board.hint(road)
	if h.is_empty():
		return
	hint = h
	last_hint = h
	pointing = int(h["edge"])
	selected = -1
	Feedback.play("tap", self)
	render()


func _finish() -> void:
	_guarded = Time.get_ticks_msec() + int(GUARD * 1000.0)
	last_grade = Save.HELPED if _helped() else Save.ALONE
	data["done"][str(index)] = maxi(last_grade, int(data["done"].get(str(index), 0)))
	data["helped"].erase(str(index))
	data["finished"] = maxi(int(data["finished"]), review.completions()) + 1  # goes on when the save was lost
	review.record_completion(int(data["finished"]))
	selected = -1
	Feedback.play("solve", self)
	field_map.locked = true
	field_map.still = instant or motion.reduced_motion
	field_map.drive()


func on_next() -> void:
	if not done or (not instant and Time.get_ticks_msec() < _guarded):
		return
	at_rest()
	var i := next_map()
	if i < 0:
		pages.open_parish()
	else:
		open_map(i)


## A road is finished and the player moves on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, done)


# ── render ──────────────────────────────────────────────────────────────────
## Shows the state. `new_stretch` was just laid from square `from` and draws itself.
func render(new_stretch: int = -1, from: int = -1) -> void:
	if field_map == null or not is_inside_tree():
		return
	field_map.trouble = trouble
	field_map.pointing = pointing
	field_map.subject_kind = Clerk.subject_kind(hint) if pointing >= 0 else ""
	field_map.subject = int(hint.get("subject", -1)) if pointing >= 0 else -1
	field_map.selected = selected
	field_map.locked = done
	field_map.still = instant or motion.reduced_motion
	field_map.show_focus = using_keys
	field_map.coach = _lesson if coach_step() == 1 else -1
	field_map.refresh(new_stretch, from)
	for c in field_map.buttons.size():
		field_map.buttons[c].accessibility_name = Clerk.square(self, c)
		field_map.buttons[c].disabled = done
	place_btn.text = Clerk.place(index)
	place_btn.accessibility_name = I18n.t("All field maps") + ". " + place_btn.text
	status.text = Clerk.sentence(self)
	status.accessibility_name = status.text
	next_btn.visible = done
	next_btn.text = I18n.t("Next field map") if next_map() >= 0 else I18n.t("All field maps")
	next_btn.accessibility_name = next_btn.text
	scale_bar.show_state(called_at(), board.number.size())
	undo_btn.visible = not done
	hint_btn.visible = not done
	undo_btn.disabled = past.is_empty()
	again_btn.disabled = laid() == 0
	hint_btn.on = pointing >= 0
	for b in [hint_btn, undo_btn, again_btn]:
		b.queue_redraw()
	Layout.fit(self)
	Layout.survey(self)


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		if not using_keys and field_map != null:
			using_keys = true
			field_map.show_focus = true
			field_map.queue_redraw()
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
			# Android's Back closes the page on top first, then saves and leaves.
			if is_node_ready() and not pages.back():
				persist()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and board != null:
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not done and laid() > 0, Clerk.place(index).replace(" · ", " "), Nudges.last_left(data), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
