extends Control
## Wake the Cat: the state of the open room and what the player does. The rules are room.gd, the rooms rooms.gd;
## room_view.gd and art.gd draw; screen.gd builds the page, fit.gd sizes it, every sentence is in words.gd and the
## sheets in sheets.gd and rooms_sheet.gd. See ../DESIGN.md.

const Room = preload("res://scripts/room.gd")
const Rooms = preload("res://scripts/rooms.gd")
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
const GUARD := 0.5  # seconds in which a second tap on Next room does nothing
const PAST := 200  # steps that can be undone

var data: Dictionary = {}  # see save.gd
var index := 0  # which of all rooms is open
var room: Dictionary = {}
var mirrors := {}  # square -> Room.SLASH or Room.BACK
var way: Dictionary = {}  # room.gd shine()
var lit := {}
var solved := false
var past: Array = []  # earlier mirrors, for Undo
var hint := {}  # the advice on the screen, and how plain it is: {"do", "at", "kind", "level"}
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
var room_view
var title: Label
var place: Label
var sentence: Label
var tray
var header_row: Control
var sentence_row: Control
var tool_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var rooms_btn: Button
var help_btn: Button
var menu_btn: Button
var hint_btn: Button
var undo_btn: Button
var clear_btn: Button
var next_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _guarded := 0  # until when Next room is deaf, in ms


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


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its room.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter(int(data["room"]))
	rebuild()


func persist() -> void:
	data["room"] = index
	data["reduced_motion"] = motion.reduced_motion
	if mirrors.is_empty():
		data["boards"].erase(str(index))
	else:
		data["boards"][str(index)] = Save.pack(mirrors)
	Save.write(data)


## Replaces the saved data with a backup's, and shows its room.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The room stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	room_view.tapped.connect(on_square)
	room_view.dragged.connect(on_pull)
	room_view.open(room, index)
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render(false)
	_fit_page()


func _fonts() -> void:
	f_num = Look.font("res://fonts/SofiaSans-Variable.ttf", 800)
	f_title = Look.font("res://fonts/Vollkorn-Variable.ttf", 900)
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
	if scroll == null or margin == null or next_btn == null:
		return
	var now := hash([get_viewport_rect().size, scroll.offset_top, scroll.offset_bottom, scroll.offset_left, scroll.offset_right,
		Display.large_text, sentence.text, next_btn.text, next_btn.visible, room.get("w"), room.get("h"), f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── a room ──────────────────────────────────────────────────────────────────
## Loads a room as it was left.
func _enter(i: int) -> void:
	index = clampi(i, 0, Rooms.count() - 1)
	room = Rooms.all()[index]
	mirrors = Room.clean_mirrors(room, Save.unpack(data["boards"].get(str(index))))
	past.clear()
	hint = {}
	said = ""
	_look()


func _look() -> void:
	way = Room.shine(room, mirrors)
	lit = way["lit"]
	solved = Room.is_done(room, mirrors)


func open_room(i: int) -> void:
	persist()
	_enter(i)
	persist()
	Feedback.play("page", self)
	room_view.open(room, index)
	render(false)
	if not instant:
		motion.slide_swap(room_view)


## The next room in the house that is not done yet; after the last one, the first that is left. -1 when all are done.
func next_room() -> int:
	for step in range(1, Rooms.count()):
		var i := (index + step) % Rooms.count()
		if not data["done"].has(str(i)):
			return i
	return -1


# ── play ────────────────────────────────────────────────────────────────────
## One tap: a mirror; again: turned; again: taken back. On anything else, a word about it.
func on_square(at: Vector2i) -> void:
	if solved:
		return
	if not Room.is_floor(room, at):
		hint = {}
		said = "about " + Room.letter(room, at)
		Feedback.play("tap", self)
		render(false)
		return
	var next := mirrors.duplicate()
	match int(mirrors.get(at, 0)):
		0:
			if mirrors.size() >= int(room["n"]):
				hint = {}
				said = "full"
				Feedback.play("error", self)
				render(false)
				return
			next[at] = Room.SLASH
		Room.SLASH:
			next[at] = Room.BACK
		_:
			next.erase(at)
	_change(next, at)


## A mirror pulled to another square. Onto another mirror the two change places.
func on_pull(from: Vector2i, to: Vector2i) -> void:
	if solved or not mirrors.has(from) or not Room.is_floor(room, to) or from == to:
		return
	var next := mirrors.duplicate()
	next.erase(from)
	if mirrors.has(to):
		next[from] = mirrors[to]
	next[to] = mirrors[from]
	_change(next, to)


func _change(next: Dictionary, at: Vector2i) -> void:
	past.append(mirrors)
	if past.size() > PAST:
		past.pop_front()
	_set_mirrors(next, at)


func _set_mirrors(next: Dictionary, at := Vector2i(-1, -1)) -> void:
	var baby := Room.baby_lit(room, lit)
	mirrors = next
	hint = {}
	said = ""
	_look()
	if solved:
		_finish()
	elif Room.baby_lit(room, lit) and not baby:
		Feedback.play("error", self)
	else:
		Feedback.play("place", self)
	persist()
	render(true, at)


func on_undo() -> void:
	if not solved and not past.is_empty():
		_set_mirrors(past.pop_back())


## All mirrors back in the hand. Can be undone, except in a finished room, which starts afresh.
func on_clear() -> void:
	if solved:
		mirrors = {}
		past.clear()
		_set_mirrors({})
	elif not mirrors.is_empty():
		_change({}, Vector2i(-1, -1))


## First where to look, then the square itself, then the mirror stands there. A mirror in a wrong place is named first.
func on_hint() -> void:
	if solved:
		return
	var now := Room.advice(room, mirrors)
	var level := 0
	if not hint.is_empty() and hint["do"] == now["do"] and hint["at"] == now["at"]:
		level = int(hint["level"]) + 1
	elif now["do"] != "put":
		level = 1
	if level >= 2:
		var next := mirrors.duplicate()
		if now["do"] == "take":
			next.erase(now["at"])
		else:
			next[now["at"]] = now["kind"]
		data["helped"][str(index)] = true
		_change(next, now["at"])
		return
	Feedback.play("tap", self)
	hint = now
	hint["level"] = level
	if now["do"] != "put":
		said = now["do"]
	elif level == 1:
		said = "put"
	else:
		said = "row" if _row_says_more(now["at"]) else "column"
	render(false)


## Of the row and the column, the one with fewer free squares.
func _row_says_more(at: Vector2i) -> bool:
	var free := func(squares: Array) -> int: return squares.filter(func(p: Vector2i) -> bool: return Room.is_floor(room, p) and not mirrors.has(p)).size()
	return free.call(range(room["w"]).map(func(x: int) -> Vector2i: return Vector2i(x, at.y))) <= free.call(range(room["h"]).map(func(y: int) -> Vector2i: return Vector2i(at.x, y)))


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
	var i := next_room()
	if i < 0:
		sheets.open_rooms()
	else:
		open_room(i)


## A room is done and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, solved)


func let_go() -> void:
	pass  # sheets.gd asks before it opens; a mirror in the hand simply stays where it was


# ── render ──────────────────────────────────────────────────────────────────
func render(moving: bool = true, from := Vector2i(-1, -1)) -> void:
	if room_view == null or not is_inside_tree():
		return
	room_view.show_state(mirrors, way, solved, _ring(), moving and not instant and not motion.reduced_motion, from)
	for at in room_view.buttons:
		room_view.buttons[at].accessibility_name = Words.square(self, at)
	place.text = Words.place(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	tray.all = int(room["n"])
	tray.left = int(room["n"]) - mirrors.size()
	tray.accessibility_name = I18n.t("Mirrors left: %d.") % tray.left
	tray.visible = not solved
	tray.queue_redraw()
	next_btn.visible = solved
	next_btn.text = I18n.t("Next room") if next_room() >= 0 else I18n.t("All rooms")
	next_btn.accessibility_name = next_btn.text
	hint_btn.disabled = solved
	hint_btn.on = not hint.is_empty()
	undo_btn.disabled = solved or past.is_empty()
	clear_btn.disabled = mirrors.is_empty()
	for b in [hint_btn, undo_btn, clear_btn]:
		b.queue_redraw()
	_fitted = 0
	_fit_page()


func _ring() -> Dictionary:
	match said:
		"row":
			return {"row": hint["at"].y}
		"column":
			return {"column": hint["at"].x}
		"take", "turn", "put":
			return {"at": hint["at"]}
	return {}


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
			if is_node_ready() and not room.is_empty():
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not solved and not mirrors.is_empty(), Words.place(self).replace(" · ", " "), data["done"].size(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
