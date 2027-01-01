extends Control
## Still House: the state of the open board and what the player does. The rules are board.gd, the boards boards.gd;
## board_view.gd and art.gd draw; screen.gd builds the page, fit.gd sizes it, every sentence is in words.gd and the
## sheets in sheets.gd and boards_sheet.gd. See ../DESIGN.md.

const Board = preload("res://scripts/board.gd")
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
const GUARD := 0.5  # seconds in which a second tap on Next board does nothing
const TITLE_FONT := "res://fonts/Vollkorn-Variable.ttf"
const PAST := 200  # steps that can be undone

var data: Dictionary = {}  # see save.gd
var index := 0  # which of all boards is open
var board: Dictionary = {}
var own := {}  # square -> screen or mark, see board.gd
var marking := false  # a tap puts down a mark ("this stays open") and not a screen
var winds: Array = []  # every straight line of open floor through three rooms
var windy := {}  # the squares those lines pass
var shut_in := {}  # squares of floor that are cut off
var too_many: Array = []  # rooms with more screens than their number
var plain := {}  # squares the game itself shows as open
var solved := false
var past: Array = []  # earlier steps, for Undo: [what stood, whether the hint had helped]
var ringed := {}  # what the board rings just now, see _ring()
var hint := {}  # the advice on the screen, and how plain it is: {"do", "at", "why", "level"}, see Board.advice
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
var board_view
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
var boards_btn: Button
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
var _guarded := 0  # until when Next board is deaf, in ms
var _stroke := -1  # what a finger that is moving across the board puts down; -1 when none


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
## Takes over saved data (at launch, or from a restored backup) and shows its board.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_enter(int(data["board"]))
	rebuild()


func persist() -> void:
	data["board"] = index
	data["reduced_motion"] = motion.reduced_motion
	if own.is_empty():
		data["boards"].erase(str(index))
	else:
		data["boards"][str(index)] = Save.pack(board, own)
	Save.write(data)


## Replaces the saved data with a backup's, and shows its board.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The board stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	board_view.tapped.connect(on_square)
	board_view.stroked.connect(on_stroke)
	board_view.font = f_num
	board_view.breeze = not instant and not motion.reduced_motion
	tray.pressed.connect(on_tool)
	board_view.stroke_began.connect(on_stroke_began)
	board_view.open(board, index)
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render(false)
	_fit_page()


func _fonts() -> void:
	f_num = Look.font("res://fonts/SofiaSans-Variable.ttf", 800)
	f_title = Look.font(TITLE_FONT, 800)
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
		Display.large_text, sentence.text, next_btn.text, next_btn.visible, board.get("w"), board.get("h"), f_ui.fallbacks])
	if now != _fitted:
		_fitted = now
		_settling = 3
	if _settling > 0:
		_settling -= 1
		Fit.apply(self)


# ── a board ─────────────────────────────────────────────────────────────────
## Loads a board as it was left.
func _enter(i: int) -> void:
	index = clampi(i, 0, Boards.count() - 1)
	board = Boards.all()[index]
	own = Board.clean(board, Save.unpack(board, data["boards"].get(str(index))))
	past.clear()
	hint = {}
	said = ""
	_stroke = -1
	_look()


func _look() -> void:
	winds = Board.winds(board, own)
	windy = {}
	for line in winds:
		for sq in line:
			windy[sq] = true
	shut_in = Board.shut(board, own)
	too_many = Board.over(board, own)
	plain = Board.plain_floor(board, own)
	solved = Board.is_done(board, own)


func open_board(i: int) -> void:
	persist()
	_enter(i)
	persist()
	Feedback.play("page", self)
	board_view.open(board, index)
	render(false)
	if not instant:
		motion.slide_swap(board_view)


## The next board that is not done yet; after the last one, the first that is left. -1 when all are done.
func next_board() -> int:
	for step in range(1, Boards.count()):
		var i := (index + step) % Boards.count()
		if not data["done"].has(str(i)):
			return i
	return -1


# ── play ────────────────────────────────────────────────────────────────────
## What a tap would leave on this square: with the screen tool a screen, or nothing where one stands; with
## the mark tool a mark, or nothing where one is.
func _wanted(at: Vector2i) -> int:
	var tool := Board.MARK if marking else Board.SCREEN
	return 0 if own.get(at, 0) == tool else tool


func on_square(at: Vector2i) -> void:
	if solved or not Board.inside(board, at):
		return
	_put(at, _wanted(at), true)


## A finger goes down on a square and moves on: every square it enters gets what the first one got.
func on_stroke_began(at: Vector2i) -> void:
	if solved:
		return
	_stroke = _wanted(at)
	_put(at, _stroke, true)


## The finger has come to this square.
func on_stroke(at: Vector2i) -> void:
	if solved or _stroke < 0 or not Board.inside(board, at):
		return
	if _stroke == 0 and own.get(at, 0) != (Board.MARK if marking else Board.SCREEN):
		return  # taking away takes only what the tool puts down
	if _stroke == Board.MARK and own.has(at):
		return  # a mark never replaces a screen in passing
	_put(at, _stroke, false)


func _put(at: Vector2i, what: int, aloud: bool) -> void:
	if what == Board.SCREEN and Board.refusal(own, at) != "":
		if aloud or said != "beside":
			Feedback.play("error", self)
		_say("beside")
		return
	_change(Board.with(board, own, at, what))


## The tool beside the buttons: screens or marks.
func on_tool() -> void:
	marking = not marking
	Feedback.play("tap", self)
	render(false)


## Something to say instead of the usual line; the board stays as it is.
func _say(what: String) -> void:
	hint = {}
	said = what
	render(false)


func _change(next: Dictionary) -> void:
	if next == own:
		return
	past.append([own, data["helped"].has(str(index))])
	if past.size() > PAST:
		past.pop_front()
	_set_own(next)


func _set_own(next: Dictionary) -> void:
	var before := shut_in.size() + too_many.size()
	own = next
	hint = {}
	said = ""
	_look()
	if solved:
		_finish()
	elif shut_in.size() + too_many.size() > before:
		Feedback.play("tap", self)  # allowed while working, so no sound of a mistake
	else:
		Feedback.play("place", self)
	if own.is_empty():
		data["helped"].erase(str(index))  # an empty house is a fresh start
	persist()
	render(true)


func on_undo() -> void:
	if not solved and not past.is_empty():
		var was: Array = past.pop_back()
		_set_own(was[0])
		if was[1] and not own.is_empty():  # the step back brings back what the hint stood, so its help counts again
			data["helped"][str(index)] = true
		else:  # or takes away what the hint did, and its help with it
			data["helped"].erase(str(index))
		persist()


## Everything out of the house. Can be undone, except on a finished board, which starts afresh.
func on_clear() -> void:
	if solved:
		past.clear()
		_set_own({})
	elif not own.is_empty():
		_change({})


## First where to look, then the square and why, then the screen stands there. A screen or a mark in the wrong
## place is named first, and taken away when asked again.
func on_hint() -> void:
	if solved:
		return
	var now := Board.advice(board, own)
	if now.is_empty():
		return
	var level := 0
	if not hint.is_empty() and hint["do"] == now["do"] and hint["at"] == now["at"]:
		level = int(hint["level"]) + 1
	if level >= 2 or (level == 1 and now["do"] == "take"):
		var before: bool = data["helped"].has(str(index))
		var steps := past.size()
		data["helped"][str(index)] = true
		_change(Board.with(board, own, now["at"], Board.SCREEN if now["do"] == "put" else 0))
		if past.size() > steps or (steps == PAST and not past.is_empty()):
			past[past.size() - 1][1] = before  # a step back from here is a step back from the help too
		return
	Feedback.play("tap", self)
	hint = now
	hint["level"] = level
	if now["do"] == "take" or level == 1:
		said = now["why"]
	else:
		said = "look_room" if now.has("room") else "look_line" if now.has("line") else "look"
	render(false)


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
	var i := next_board()
	if i < 0:
		sheets.open_boards()
	else:
		open_board(i)


## A board is done and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, solved)


func let_go() -> void:
	pass  # sheets.gd asks before it opens; nothing is held in the hand here


# ── render ──────────────────────────────────────────────────────────────────
func render(moving: bool = true) -> void:
	if board_view == null or not is_inside_tree():
		return
	ringed = _ring()
	board_view.show_state(own, {"winds": winds, "shut": shut_in, "over": too_many, "plain": plain}, solved, ringed, moving and not instant and not motion.reduced_motion)
	for at in board_view.buttons:
		board_view.buttons[at].accessibility_name = Words.square(self, at)
	place.text = Words.place(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	tray.marking = marking
	tray.accessibility_name = I18n.t("Tool: marks for open floor. Tap to change.") if marking else I18n.t("Tool: screens. Tap to change.")
	tray.visible = not solved
	tray.queue_redraw()
	next_btn.visible = solved
	next_btn.text = I18n.t("Next board") if next_board() >= 0 else I18n.t("All boards")
	next_btn.accessibility_name = next_btn.text
	hint_btn.disabled = solved
	hint_btn.on = not hint.is_empty()
	undo_btn.disabled = solved or past.is_empty()
	clear_btn.disabled = own.is_empty()
	for b in [hint_btn, undo_btn, clear_btn]:
		b.queue_redraw()
	_fitted = 0
	_fit_page()


## What the board rings: the hint, or on the first boards the first screen of the advice until one stands.
func _ring() -> Dictionary:
	if hint.is_empty():
		if index < Boards.FIRST.size() and not solved and said == "" and own.is_empty():
			return {"at": Board.advice(board, own)["at"]}
		return {}
	if hint["do"] == "take" or int(hint["level"]) >= 1:
		var out := {"at": hint["at"]}
		if hint.has("line"):
			out["line"] = hint["line"]
		return out
	if hint.has("room"):
		return {"room": hint["room"]}
	if hint.has("line"):
		return {"line": hint["line"]}
	return {"at": hint["at"]}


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
			if is_node_ready() and not board.is_empty():
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not solved and not own.is_empty(), Words.place(self).replace(" · ", " "), data["done"].size(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
