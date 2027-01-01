extends Control
## Half Turn: the state of the open board and what the player does. The rules are board.gd, the boards boards.gd;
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
var own := {}  # square -> pin, see board.gd
var chosen := -1  # the pin whose paper is being laid
var astray := {}  # squares that have come away from their pin
var solved := false
var past: Array = []  # earlier boards, for Undo
var hint := {}  # the advice on the screen, and how plain it is: {"do", "at", "pin", "only", "level"}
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
	if own.size() == board["home"].size():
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
	chosen = -1
	past.clear()
	hint = {}
	said = ""
	_look()


func _look() -> void:
	astray = Board.all_loose(board, own)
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
## A tap on paper chooses its pin; on the chosen paper it takes the square and its twin away. A tap on bare
## cork lays paper for the chosen pin, there and on the twin square.
func on_square(at: Vector2i) -> void:
	if solved or not Board.inside(board, at):
		return
	var who: int = own.get(at, -1)
	if who >= 0 and who != chosen:
		chosen = who
		_say("")
		Feedback.play("tap", self)
	elif who >= 0 and board["home"].has(at):
		_say("home")
		Feedback.play("tap", self)
	elif who >= 0:
		_change(Board.without(board, own, at), at)
	elif chosen < 0:
		_say("nopin")
		Feedback.play("error", self)
	else:
		_lay(chosen, at, true)


## A finger goes down on a square and moves on: the paper under it is chosen.
func on_stroke_began(at: Vector2i) -> void:
	if solved:
		return
	if own.has(at) and own[at] != chosen:
		chosen = own[at]
		_say("")
	elif not own.has(at) and chosen < 0:
		_say("nopin")


## The finger has come to this square.
func on_stroke(pin: int, at: Vector2i) -> void:
	if solved or pin < 0 or own.get(at, -1) == pin:
		return
	chosen = pin
	_lay(pin, at, false)


func _lay(pin: int, at: Vector2i, aloud: bool) -> void:
	var why := Board.refusal(board, pin, at)
	if why != "":
		if aloud or said != why:
			Feedback.play("error", self)
		_say(why)
		return
	_change(Board.with(board, own, pin, at), at)


## Something to say instead of the usual line; the board stays as it is.
func _say(what: String) -> void:
	hint = {}
	said = what
	render(false)


## `was`: the pin that was chosen before this step, when the step itself chose another.
func _change(next: Dictionary, at: Vector2i, was: int = -2) -> void:
	if next == own:
		return
	past.append([own, chosen if was == -2 else was, data["helped"].has(str(index))])
	if past.size() > PAST:
		past.pop_front()
	_set_own(next, at)


func _set_own(next: Dictionary, at := Vector2i(-1, -1)) -> void:
	var before := astray.size()
	own = next
	hint = {}
	said = ""
	_look()
	if solved:
		chosen = -1
		_finish()
	elif astray.size() > before:
		Feedback.play("tap", self)  # a piece came away: allowed while working, so no sound of a mistake
	else:
		Feedback.play("place", self)
	if own.size() == board["home"].size():
		data["helped"].erase(str(index))  # a bare board is a fresh start
	persist()
	render(true, at)


func on_undo() -> void:
	if not solved and not past.is_empty():
		var was: Array = past.pop_back()
		chosen = was[1]
		if was[2]:  # taking all paper down had wiped the mark of the hint
			data["helped"][str(index)] = true
		_set_own(was[0])


## All paper down, only the pins stay. Can be undone, except on a finished board, which starts afresh.
func on_clear() -> void:
	if solved:
		past.clear()
		_set_own(Board.bare(board))
	elif own.size() > board["home"].size():
		_change(Board.bare(board), Vector2i(-1, -1))


## First the square, then its pin and why, then the paper lies there. A square on the wrong paper is named first.
func on_hint() -> void:
	if solved:
		return
	var now := Board.advice(board, own)
	var level := 0
	if not hint.is_empty() and hint["do"] == now["do"] and hint["at"] == now["at"]:
		level = int(hint["level"]) + 1
	if level >= 2 or (level == 1 and now["do"] == "take"):
		data["helped"][str(index)] = true
		if now["do"] == "take":
			_change(Board.without(board, own, now["at"]), now["at"])
		else:
			var was := chosen
			chosen = now["pin"]
			_change(Board.with(board, own, now["pin"], now["at"]), now["at"], was)
		return
	Feedback.play("tap", self)
	hint = now
	hint["level"] = level
	if now["do"] == "take":
		said = "take"
	elif level == 0:
		said = "look"
	else:
		said = "only" if now["only"] else "pin"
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
func render(moving: bool = true, from := Vector2i(-1, -1)) -> void:
	if board_view == null or not is_inside_tree():
		return
	board_view.show_state(own, chosen, astray, solved, _ring(), moving and not instant and not motion.reduced_motion, from)
	for at in board_view.buttons:
		board_view.buttons[at].accessibility_name = Words.square(self, at)
	place.text = Words.place(self)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	tray.paper = pal["papers"][board["tint"][chosen]] if chosen >= 0 else Color(0, 0, 0, 0)
	tray.accessibility_name = I18n.t("Chosen: pin %d.") % (chosen + 1) if chosen >= 0 else I18n.t("No pin chosen.")
	tray.visible = not solved
	tray.queue_redraw()
	next_btn.visible = solved
	next_btn.text = I18n.t("Next board") if next_board() >= 0 else I18n.t("All boards")
	next_btn.accessibility_name = next_btn.text
	hint_btn.disabled = solved
	hint_btn.on = not hint.is_empty()
	undo_btn.disabled = solved or past.is_empty()
	clear_btn.disabled = own.size() <= board["home"].size()
	for b in [hint_btn, undo_btn, clear_btn]:
		b.queue_redraw()
	_fitted = 0
	_fit_page()


func _ring() -> Dictionary:
	if hint.is_empty():
		# The first boards show one pin and one square that go together, until something is laid.
		if index < Boards.FIRST.size() and not solved and said == "" and own.size() == board["home"].size():
			var start := Board.advice(board, own)
			return {"at": start["at"], "pin": start["pin"]} if chosen < 0 else {"at": start["at"]} if chosen == start["pin"] else {}
		return {}
	var out := {"at": hint["at"]}
	if said in ["only", "pin"]:
		out["pin"] = hint["pin"]
	return out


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
					nudges.offer(not solved and own.size() > board["home"].size(), Words.place(self).replace(" · ", " "), data["done"].size(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
