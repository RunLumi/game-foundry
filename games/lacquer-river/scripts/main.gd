extends Control
## Lacquer River: state, saving and the play screen's glue. Rules in rules.gd, the computer in
## ai.gd (on a thread, see computer.gd), a game in game_flow.gd, a crossing in position_play.gd, the
## screen in screen.gd, the page's size in fit.gd, sheets in sheets.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const GameFlow = preload("res://scripts/game_flow.gd")
const EndFlow = preload("res://scripts/end_flow.gd")
const PositionPlay = preload("res://scripts/position_play.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)

var data: Dictionary = {}  # saved settings, the current game and records, see save.gd
var st: Dictionary = {}  # the state on the board: a game, or the open crossing
var me := 0  # you sit at the bottom and move up: side 0
var pos_index := -1  # the crossing open, or -1 in a game
var position_solved := false
var sel := -1  # -1, or the point of the piece picked up
var targets: Array = []  # where the selection can go
var hint_m := -1  # the move the hint shows, or -1
var hint_h: Dictionary = {}
var hint_why := ""
var warn := ""  # why the last tap was refused; cleared by the next legal action
var note := ""  # what just happened (the computer's take, the reply to a wrong check)
var busy := ""  # "", "think" (the computer is choosing), "show" (its move is being shown), "hint"
var epoch := 0  # raised when the game is replaced, so a waiting answer is dropped
var instant := false  # no animation waits (headless tests and captures)
var using_keys := false
var result_waiting := false
var checkers: Array = []  # the squares of pieces that give check now
var reasons: Array = []  # the mate lines of a finished game or a solved crossing
var reasons_t := 0.0  # how far the mate lines are drawn, 0..1
var face := "pictures"
var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var f_zh: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var board
var sentence: Label
var sentence_row: Control
var action_row: Control
var play_btn: Button
var play_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_label: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var mid_btn: Button
var last_btn: Button
var sheets: Sheets
var flow: GameFlow
var pos_play: PositionPlay
var quit_app: Callable  # replaced by tests, so no test really quits
var ending  # end_flow.gd: how a game ends on the board


func _ready() -> void:
	flow = GameFlow.new(self)
	pos_play = PositionPlay.new(self)
	ending = EndFlow.new(self)
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	review.load_state()
	_adopt(Save.read())
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_resume()


func _exit_tree() -> void:
	new_epoch()


func _process(_delta: float) -> void:
	# The window can settle to its real size after the page was built: fit again when it changes.
	_fit_page()


## Takes over saved data (at launch, or from a restored backup) and shows its game.
func _adopt(d: Dictionary) -> void:
	data = d
	new_epoch()
	result_waiting = false
	motion.reduced_motion = bool(data["reduced_motion"])
	face = str(data["face"])
	me = 0
	_load_current()
	rebuild()


## The state on the board, from the saved log: a game, or the open crossing.
func _load_current() -> void:
	clear_marks()
	if data["mode"] == "position":
		pos_index = int(data["pos"])
		st = PositionPlay.state_of(pos_index, data["pos_log"])
		position_solved = Problems.status(pos_index, st) == "solved"
	else:
		pos_index = -1
		position_solved = false
		st = R.replay(int(data["head"]), data["log"])
		if st.is_empty():
			st = R.new_game(int(data["head"]))


func _resume() -> void:
	if not in_position() and over() and not bool(data["recorded"]):
		ending.finish_game()  # the app was closed between the last move and its record
		return
	if computers_turn():
		flow.start_computer()
	render()


func persist() -> void:
	if in_position():
		data["pos"] = pos_index
		data["pos_log"] = (st["log"] as Array).duplicate()
	else:
		data["log"] = (st["log"] as Array).duplicate()
	data["me"] = me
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
	_resume()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The game carries on.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	clear_marks()
	pal = Palette.tokens(str(data["look"]))
	var was_computing := busy == "show"
	if busy == "show":
		busy = ""
	var due: Callable = ending.then  # the result sheet still to come after the mate lines
	ending.kill()
	if board != null:
		board.stop()
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	SafeArea.attach(scroll)
	Display.apply(self)
	if str(st.get("over", "")) == "mate":
		reasons = R.mate_reasons(st)  # a finished game or a solved crossing keeps its lines
		reasons_t = 1.0
	_fit_page()
	render()
	if was_computing:
		flow.played(epoch)
	if due.is_valid():
		due.call_deferred()


func _drop_children() -> void:
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio":
			gone.append(c)
	# safe_area.gd binds viewport signals to controls and those connections outlive them.
	var resized_signal := get_viewport().size_changed
	for conn in resized_signal.get_connections():
		var cb: Callable = conn["callable"]
		for arg in cb.get_bound_arguments():
			if typeof(arg) != TYPE_OBJECT:
				continue
			if not is_instance_valid(arg) or (arg is Node and gone.any(func(g: Node) -> bool: return g == arg or g.is_ancestor_of(arg))):
				resized_signal.disconnect(cb)
				break
	for c in gone:
		remove_child(c)
		c.queue_free()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_zh = load("res://fonts/LXGWWenKaiTC-Faces.ttf")  # only the characters on the pieces; iOS has no font Godot can read
	f_ui = Look.font("res://fonts/Commissioner-Variable.ttf", 500)
	f_ui_bold = Look.font("res://fonts/Commissioner-Variable.ttf", 700)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")
	for f in [f_ui, f_ui_bold]:  # the help sheet writes each piece's character beside its name
		var chain: Array[Font] = f.fallbacks.duplicate()
		chain.append(f_zh)
		f.fallbacks = chain


## The font of the letters or characters on the pieces.
func f_face() -> Font:
	return f_zh if face == "chinese" else f_num


func _resized() -> void:
	_fit_page.call_deferred()
	render()


func _fit_page() -> void:
	if scroll != null and margin != null:
		Fit.apply(self)
		scroll.queue_sort.call_deferred()


# ── who is who ──────────────────────────────────────────────────────────────
func opponent() -> String:
	if in_position():
		return I18n.t("Them")
	if data["two"]:
		return I18n.t("the other player")
	return Palette.NAMES[str(data["level"])]


## Two players: Red and Black, the colours of their lacquer. Against the computer: You, or the computer's name.
func side_name(side: int) -> String:
	if data["two"] and not in_position():
		return I18n.t("Red") if side == 0 else I18n.t("Black")
	return I18n.t("You") if side == my_side() else opponent()


## Your side: always side 0, at the bottom of the board.
func my_side() -> int:
	return me


func in_position() -> bool:
	return pos_index >= 0 and data["mode"] == "position"


func over() -> bool:
	return not in_position() and str(st.get("over", "")) != ""


func winner() -> int:
	return int(st["winner"]) if over() else -1


func computers_turn() -> bool:
	return not data["two"] and not in_position() and not over() and int(st["turn"]) != me


func my_turn() -> bool:
	return busy == "" and not computers_turn() and not over()


func can_undo() -> bool:
	if in_position():
		return pos_play.can_undo() and busy == ""
	return busy == "" and not bool(data["recorded"]) and not over() and flow.undo_keeps() >= 0


## A game with moves that has not been recorded yet: a new game asks first.
func in_play() -> bool:
	return not bool(data["recorded"]) and not (data["log"] as Array).is_empty()


func first_steps_done() -> int:
	var n := 0
	for i in Problems.count():
		if Problems.chapter_of(i) == 0 and i in data["solved"]:
			n += 1
	return n


# ── your taps ───────────────────────────────────────────────────────────────
## Every tap on the board either does something or says why not.
func tap_point(p: int) -> void:
	if ending.running():
		ending.skip()
		return
	if over():
		refuse(I18n.t("The game is over."))
		return
	if in_position() and pos_play.state() != "play":
		refuse(I18n.t("Solved. Next, or look at the board.") if position_solved else I18n.t("This line is over. Undo takes it back."))
		return
	if busy == "hint":
		refuse(I18n.t("Looking for a good move."))
		return
	if busy == "show":
		refuse(I18n.t("The last move is being shown."))
		return
	if computers_turn() or busy == "think":
		refuse(I18n.t("Wait: %s is thinking.") % opponent())
		return
	flow.tap(p)


## A press on one of the mover's pieces picks it up, so a drag can carry it.
func drag_from(p: int) -> void:
	if can_lift(p):
		flow.select(p)


## Whether a finger may carry the piece on p: one of the mover's, while a move can be made.
func can_lift(p: int) -> bool:
	if busy != "" or over() or computers_turn() or ending.running():
		return false
	if in_position() and pos_play.state() != "play":
		return false
	var v := int(st["board"][p])
	return v != 0 and R.side_of(v) == int(st["turn"])


func drop_at(p: int) -> void:
	if p < 0:
		flow.put_down()
	else:
		tap_point(p)


func refuse(text: String) -> void:
	warn = text
	Feedback.play("error", self)
	render()


func clear_marks() -> void:
	sel = -1
	targets = []
	clear_words()
	reasons = []
	reasons_t = 0.0


## The sentence line starts afresh: an old refusal or remark never covers the next one.
func clear_words() -> void:
	clear_hint()
	warn = ""
	note = ""


func clear_hint() -> void:
	hint_m = -1
	hint_h = {}
	hint_why = ""


## Every change of the game ends here: saved, shown, the record kept, the computer asked if it is its turn.
func after_change() -> void:
	persist()
	if over() and not bool(data["recorded"]):
		ending.finish_game()
		return
	render()
	if computers_turn():
		flow.start_computer()


## Shows a move on the board: the state is already final, and nothing waits for the animation.
func show_move(m: int, old: Dictionary, next: Dictionary) -> void:
	var to := R.to_of(m)
	var taken := int(old["board"][to])
	st = next
	clear_marks()
	board.play_move(m, taken, instant)
	Feedback.play("chime" if taken != 0 else "place", self)


## The computer's answer, from the thread (see computer.gd).
func computer_answered(mine: int, code: int) -> void:
	flow.answered(mine, code)


func celebrate() -> void:
	motion.celebrate(fx_layer, board.get_global_rect().get_center(), [pal["cinnabar"], pal["foam"], pal["field"]])


## The result sheet was closed and nothing is happening: the one pause where the system review
## request may appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, bool(data["recorded"]) and busy == "")


## Stops the computer's thread and any shown move; answers that arrive later are dropped.
func new_epoch() -> void:
	epoch += 1
	if flow != null:
		flow.computer.stop()
	if board != null:
		board.stop()
	ending.kill()
	busy = ""


# ── buttons ─────────────────────────────────────────────────────────────────
func on_undo() -> void:
	if in_position():
		pos_play.undo()
	else:
		flow.undo()


func on_mid() -> void:
	if in_position():
		pos_play.hint()
	else:
		flow.hint()


func on_last() -> void:
	if over():
		sheets.show_result()
	elif in_position():
		_next_crossing()
	elif in_play():
		sheets.confirm_restart({}, "NewGame")
	else:
		new_game()


func _next_crossing() -> void:
	var i: int = pos_play.next_unsolved(pos_index)
	if i < 0:
		note = I18n.t("All sixty are solved. Choose one from the shelf.")
		render()
		return
	pos_play.open(i)


## The crossing screen's button: back to a game in progress, or a first game against Pearl.
func play_pearl() -> void:
	if in_play():
		resume_game()
		return
	data["level"] = "gentle"
	data["two"] = false
	new_game()


## From a crossing back to the game in progress.
func resume_game() -> void:
	new_epoch()
	data["mode"] = "game"
	_load_current()
	persist()
	_resume()


## A new game with the current settings. The head start decides who moves first.
func new_game(keep_menu: bool = false) -> void:
	if not keep_menu and sheet_layer.get_child_count() > 0:
		sheets.close_sheets()
		menu_btn.grab_focus()
	new_epoch()
	data["game_no"] = int(data["game_no"]) + 1
	data["mode"] = "game"
	data["recorded"] = false
	data["log"] = []
	result_waiting = false
	st = R.new_game(int(data["head"]))
	pos_index = -1
	position_solved = false
	clear_marks()
	persist()
	Feedback.play("page", self)
	render()
	if computers_turn():
		flow.start_computer()


## Changes who you play, the head start, and starts again. A game in play is not thrown
## away without asking; `refocus` is the menu control to show again if that question is kept.
func set_up(changes: Dictionary, sure: bool = false, refocus: String = "", keep_menu: bool = false) -> void:
	if not changes.is_empty() and changes.keys().all(func(k: String) -> bool: return data[k] == changes[k]):
		sheets.close_and_return()
		if in_position():  # chosen from a crossing: play that game, or go back to it
			if in_play():
				resume_game()
			else:
				new_game()
		return
	if in_play() and not sure:
		sheets.confirm_restart(changes, refocus)
		return
	for k in changes:
		data[k] = changes[k]
	new_game(keep_menu)


## The crossing shelf's choice: opens crossing i.
func open_position(i: int) -> void:
	sheets.close_sheets()
	pos_play.open(i)


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if board == null or not is_inside_tree():
		return
	checkers = R.checkers(st)
	pos_play.coach()
	title_label.text = _title()
	Fit.fit_title(self, get_viewport_rect().size.x)
	board.refresh()
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = Words.spoken(self)
	_actions()
	play_row.visible = in_position() and (in_play() or first_steps_done() >= Palette.FIRST_STEPS_FOR_PLAY)
	_label(play_btn, I18n.t("Keep playing") if in_play() else I18n.t("Play Pearl"))
	_fit_page()


## The pieces taken so far, by side and type, for the river: from the start army in a game, from the
## crossing's own start in a crossing.
func taken_counts() -> Array:
	if not in_position():
		return R.taken(st)
	var out: Array = [PackedInt32Array(), PackedInt32Array()]
	var start: PackedInt32Array = Problems.start(pos_index)["board"]
	for side in 2:
		out[side].resize(8)
	for p in R.POINTS:
		if start[p] != 0:
			out[R.side_of(start[p])][R.type_of(start[p])] += 1
		var v := int(st["board"][p])
		if v != 0:
			out[R.side_of(v)][R.type_of(v)] -= 1
	return out


func _title() -> String:
	if in_position():
		var ch: int = Problems.chapter_of(pos_index)
		return I18n.t("%s %d") % [I18n.t(Words.TITLES[ch]), _crossing_number(pos_index)]
	return "Lacquer River"


## A crossing's number within its chapter, counted from 1.
func _crossing_number(i: int) -> int:
	var ch: int = Problems.chapter_of(i)
	var k := 0
	for j in range(i + 1):
		if Problems.chapter_of(j) == ch:
			k += 1
	return k


func _actions() -> void:
	undo_btn.disabled = not can_undo()
	_label(undo_btn, I18n.t("Undo"))
	if in_position():
		_label(mid_btn, I18n.t("Hint"))
		mid_btn.disabled = position_solved
		_label(last_btn, I18n.t("Next"))
		last_btn.disabled = false  # a crossing may be left for later
		Screen.set_primary(self, last_btn, position_solved)
	elif over():
		_label(mid_btn, I18n.t("Hint"))
		mid_btn.disabled = true
		_label(last_btn, I18n.t("Result"))
		last_btn.disabled = false
		Screen.set_primary(self, last_btn, true)
	else:
		_label(mid_btn, I18n.t("Hint"))
		mid_btn.disabled = not my_turn()
		_label(last_btn, I18n.t("New game"))
		last_btn.disabled = busy != ""
		Screen.set_primary(self, last_btn, false)


func _label(b: Button, text: String) -> void:
	b.text = text
	b.accessibility_name = text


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
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and Nudges.available():
				nudges.offer(st, bool(data["two"]), opponent(), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_no: int, level: String = "steady", two: bool = false) -> void:
	QaStage.reset(self, seed_no, level, two)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
