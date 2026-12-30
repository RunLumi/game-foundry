extends Control
## Mind the Piano: state, saving and the play screen's glue. Rules in rules.gd, exact hints in
## guide.gd, the room in board.gd, the music in music.gd and stave.gd, the screen in screen.gd, the
## page's size in fit.gd, sheets in sheets.gd. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const Guide = preload("res://scripts/guide.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const Music = preload("res://scripts/music.gd")
const Stave = preload("res://scripts/stave.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)

var data: Dictionary = {}  # saved settings, the open room and the records, see save.gd
var room: Dictionary = {}
var pos := PackedInt32Array()
var moves: Array = []  # [[piece, anchor], ...] since the room was opened
var sel := -1  # the piece picked up by a tap, or -1
var warn := ""  # why the last tap did nothing; cleared by the next action
var hint_line := ""
var hint_why := ""  # for "Why?" in the help sheet
var before_restart: Array = []  # the moves a restart took away; Undo brings them back
var counted := false  # this room was cleared since it was opened, and is counted once
var hinted_at := -1  # the number of moves made when the hint said its distance
var instant := false  # no animation waits (headless tests and captures)
var using_keys := false
var printed := Stave.ALL  # beats of the open room's phrase shown on the stave
var pal: Dictionary = {}
var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var f_music: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var music: Music
var board
var stave
var stave_row: Control
var sentence: Label
var sentence_row: Control
var action_row: Control
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_label: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var next_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _print: Tween = null


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	music = Music.new()
	music.name = "Music"
	add_child(music)
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


func _process(_delta: float) -> void:
	# The window can settle to its real size after the page was built: fit again when it changes.
	_fit_page()


## Takes over saved data (at launch, or from a restored backup) and shows its room.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	room = R.room(data["room"])
	moves = (data["moves"] as Array).duplicate(true)
	pos = R.replay(room, moves)
	before_restart = []
	counted = cleared()
	clear_marks()
	rebuild()


func persist() -> void:
	data["room"] = room["i"]
	data["moves"] = moves.duplicate(true)
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its room.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	hush()
	_adopt(d)
	persist()
	return true


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The room carries on.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	hush()
	clear_marks()
	pal = Palette.tokens(str(data["look"]))
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	SafeArea.attach(scroll)
	Display.apply(self)
	_fit_page()
	board.open_room(room, pos)
	render()


func _drop_children() -> void:
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio" and c != music:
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
	# Playfair Display and Jost hold only stray Greek letters, and Jost not all Vietnamese or Ukrainian ones. A word
	# must come from one font, so these languages get others.
	var lang := TranslationServer.get_locale().left(2)
	var display := "res://fonts/GFSDidot-Greek.ttf" if lang == "el" else "res://fonts/PlayfairDisplay-Variable.ttf"
	var plain := "res://fonts/Commissioner-Wide.ttf" if lang in ["el", "vi", "uk"] else "res://fonts/Jost-Variable.ttf"
	f_title = Look.font(display, 700, {}, {"lnum": 1})
	f_num = Look.font("res://fonts/PlayfairDisplay-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font(plain, 500)
	f_ui_bold = Look.font(plain, 700)
	f_music = load("res://fonts/NotoMusic-Marks.ttf")
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title, f_num]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render()


func _fit_page() -> void:
	if scroll != null and margin != null:
		Fit.apply(self)


# ── the room ────────────────────────────────────────────────────────────────
func cleared() -> bool:
	return not room.is_empty() and R.solved(room, pos)


func is_done(i: int) -> bool:
	return (data["best"] as Dictionary).has(str(i))


func done_in(chapter: int) -> int:
	var n := 0
	for k in R.PER_CHAPTER:
		if is_done(chapter * R.PER_CHAPTER + k):
			n += 1
	return n


func clear_marks() -> void:
	sel = -1
	warn = ""
	hint_line = ""
	hint_why = ""
	hinted_at = -1


## Opens a room where it was left, or from its start. The room on the screen is kept for later.
func open_room(i: int, fresh: bool = false) -> void:
	hush()
	var open: Dictionary = data["open"]
	if not room.is_empty() and not moves.is_empty() and not cleared():
		open[str(room["i"])] = moves
	room = R.room(i)
	moves = [] if fresh else (open.get(str(i), []) as Array).duplicate(true)
	open.erase(str(i))
	pos = R.replay(room, moves)
	before_restart = []
	counted = false
	clear_marks()
	persist()
	_fit_page()
	board.open_room(room, pos)
	Feedback.play("page", self)
	render()


## Every tap on a piece either does something or says why not.
func tap_piece(i: int) -> void:
	if cleared():
		skip()
		return
	if i == board.hint_piece():  # the marked piece follows its arrow
		move(i, board.hint_target())
		return
	if i == sel:
		clear_marks()
		_marks()
		render()
		return
	var to := R.reach(room, pos, i)
	if to.is_empty():
		clear_marks()
		_marks()
		warn = I18n.t("%s: no room to move.") % Words.piece_name(board.pieces[i].kind, board.pieces[i].variant)
		motion.shake(board.pieces[i])
		render()
	elif to.size() == 1:
		move(i, to[0])
	else:
		clear_marks()
		sel = i
		_marks()
		Feedback.play("tap", self)
		render()


func tap_place(anchor: int) -> void:
	if sel >= 0:
		move(sel, anchor)


func tap_floor() -> void:
	if cleared():
		skip()
	elif sel >= 0:
		clear_marks()
		_marks()
		render()


## A drag ended with piece i at `anchor`.
func drop(i: int, anchor: int) -> void:
	if cleared():
		return
	if anchor == pos[i]:
		clear_marks()
		_marks()
		render()
	else:
		move(i, anchor, true)


## One move: played, saved and shown. The state is final before anything slides.
func move(i: int, to: int, by_hand: bool = false) -> void:
	var next := R.slide(room, pos, i, to)
	if next == pos:
		return
	var way := PackedInt32Array([to]) if by_hand else R.path(room, pos, i, to)  # a dragged piece only settles
	pos = next
	moves.append([i, to])
	clear_marks()
	_marks()
	board.play(i, way, pos, instant or motion.reduced_motion)
	if using_keys:
		board.pieces[i].grab_focus()  # the dot that was pressed is gone
	Feedback.play("place", self)
	if cleared():
		_clear_room()
		return
	persist()
	render()


func _clear_room() -> void:
	var key := str(room["i"])
	var best: Dictionary = data["best"]
	best[key] = mini(int(best.get(key, moves.size())), moves.size())
	if not counted:
		counted = true
		data["finished"] = int(data["finished"]) + 1
		review.record_completion(int(data["finished"]))
	printed = 0.0
	persist()
	render()
	board.leave(instant or motion.reduced_motion, _play_phrase)


## The bar is printed while it is heard.
func _play_phrase() -> void:
	var p: int = room["ch"]
	var k: int = room["i"] % R.PER_CHAPTER
	Feedback.play("solve", self)
	music.play(p, [k])
	if instant or motion.reduced_motion:
		set_printed(Stave.ALL)
		return
	_print = create_tween()
	_print.tween_method(set_printed, 0.01, Stave.beats(p, k), Stave.seconds(p, k))
	_print.tween_callback(set_printed.bind(Stave.ALL))


func set_printed(b: float) -> void:
	printed = b
	if stave != null:
		stave.shown = b
		stave.queue_redraw()


## A tap while the piano leaves or plays: everything is shown at once. The music may ring on.
func skip() -> void:
	if board.leaving():
		var heard := music.playing
		board.stop()
		if not heard:
			_play_phrase()
	if _print != null:
		_print.kill()
		_print = null
	set_printed(Stave.ALL)
	render()


## Stops the music and every animation.
func hush() -> void:
	if music != null:
		music.stop()
	if _print != null:
		_print.kill()
		_print = null
	printed = Stave.ALL
	if board != null and is_instance_valid(board):
		board.stop()


# ── buttons ─────────────────────────────────────────────────────────────────
func can_undo() -> bool:
	return not moves.is_empty() or not before_restart.is_empty()


func on_undo() -> void:
	if not can_undo():
		return
	hush()
	if moves.is_empty():  # the room was started again: everything comes back
		_bring_back()
		return
	var was := pos
	var last: Array = moves.pop_back()
	var before: int = room["start"][last[0]]  # where that piece stood: its move before, or the start
	for m in moves:
		if m[0] == last[0]:
			before = m[1]
	pos = was.duplicate()
	pos[last[0]] = before
	clear_marks()
	_marks()
	var way := PackedInt32Array()
	if not R.solved(room, was):
		way = R.path(room, was, last[0], pos[last[0]])
	board.pieces[0].visible = true
	board.play(last[0], way, pos, instant or motion.reduced_motion or way.is_empty())
	board._swing(0.0)
	persist()
	Feedback.play("place", self)
	render()
	if using_keys and undo_btn.disabled:
		hint_btn.grab_focus()


func _bring_back() -> void:
	moves = before_restart
	before_restart = []
	pos = R.replay(room, moves)
	clear_marks()
	persist()
	board.open_room(room, pos)
	Feedback.play("place", self)
	render()


## The first press says how far the door is; the second, on the same position, shows the next move.
func on_hint() -> void:
	if cleared():
		return
	var next := Guide.next(room, pos)
	if next.is_empty():
		return
	var again := hinted_at == moves.size() and hint_line != ""
	clear_marks()
	_marks()
	hinted_at = moves.size()
	var left := int(next["left"])
	if again or left == 1:
		_mark_next(next)
		var p = board.pieces[next["piece"]]
		hint_line = Words.next_move(Words.piece_name(p.kind, p.variant), left)
	else:
		hint_line = Words.distance(left)
	hint_why = I18n.t("Every way out of this room was counted beforehand. From here the shortest takes %d.") % left
	Feedback.play("tap", self)
	render()


func _mark_next(next: Dictionary) -> void:
	board.show_hint(next["piece"], R.path(room, pos, next["piece"], next["to"]))


func on_next() -> void:
	at_rest()
	open_room(next_open(room["i"]))


## The first room after `from` that is not cleared yet, going round; the next one when all are.
func next_open(from: int) -> int:
	for k in range(1, R.count()):
		var i := (from + k) % R.count()
		if not is_done(i):
			return i
	return (from + 1) % R.count()


## Starts the room again. Undo, pressed at the start, takes that back.
func restart() -> void:
	var was := [] if cleared() else moves.duplicate(true)
	moves = []
	open_room(room["i"], true)
	if not was.is_empty():
		before_restart = was
		render()


## Plays the cleared phrases of a piece of music, from the list of rooms.
func play_piece(p: int) -> void:
	hush()
	music.play(p, range(R.PER_CHAPTER).filter(func(k: int) -> bool: return is_done(p * R.PER_CHAPTER + k)))


## A room is cleared and the player goes on: the one pause where the system review request may
## appear. The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, cleared() and not board.leaving())


# ── render ──────────────────────────────────────────────────────────────────
## The dots of the picked piece; the first room marks its next move until it is cleared once.
func _marks() -> void:
	board.pick(sel, R.reach(room, pos, sel) if sel >= 0 else PackedInt32Array())
	board.show_hint(-1, PackedInt32Array())


func render() -> void:
	if board == null or not is_inside_tree():
		return
	if room["i"] == 0 and not is_done(0) and sel < 0 and not cleared():
		_mark_next(Guide.next(room, pos))
	title_label.text = title()
	Fit.fit_title(self, get_viewport_rect().size.x)
	var k: int = room["i"] % R.PER_CHAPTER
	stave.marks = range(R.PER_CHAPTER).map(func(j: int) -> bool: return is_done(int(room["ch"]) * R.PER_CHAPTER + j))
	stave.show_phrase(room["ch"], k, printed if is_done(room["i"]) else 0.0)
	stave.accessibility_name = I18n.t("Rooms cleared in this piece: %d of 10") % done_in(room["ch"])
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text + (". " + board.hint_place() if board.hint_piece() >= 0 and not cleared() else "")
	_label(undo_btn, I18n.t("Undo"))
	_label(hint_btn, I18n.t("Hint"))
	_label(next_btn, I18n.t("Next"))
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = cleared()
	Screen.set_primary(self, next_btn, cleared())
	_fit_page()


func title() -> String:
	return "%s · %d" % [I18n.t(Words.TITLES[room["ch"]]), room["i"] % R.PER_CHAPTER + 1]


func _label(b: Button, text: String) -> void:
	b.text = text
	b.accessibility_name = text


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
		NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready():
				hush()
				render()
				if Nudges.available():
					nudges.offer(moves.size(), cleared(), I18n.t(Words.TITLES[room["ch"]]), done_in(room["ch"]), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_no: int) -> void:
	QaStage.reset(self, seed_no)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
