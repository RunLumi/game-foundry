extends Control
## Queen & Cover: the game's state and flow. The rules are table.gd, the physics sim.gd, the aiming line aim.gd, the
## regulars and the hint brain.gd; board_view.gd, plates_view.gd and strength.gd draw; screen.gd builds the screen,
## fit.gd sizes it, every sentence is in words.gd, the sheets in sheets.gd, help_sheet.gd and board_sheet.gd.

const Sim = preload("res://scripts/sim.gd")
const Table = preload("res://scripts/table.gd")
const Brain = preload("res://scripts/brain.gd")
const Aim = preload("res://scripts/aim.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Sounds = preload("res://scripts/sounds.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const PAUSE := 1.1  # seconds one of the regulars takes at least
const SHOW := 0.55  # of these, the striker already lies where it will be struck
const THINK_MS := 7  # milliseconds of thinking in one frame
const NUDGE := 0.5  # degrees the two small buttons turn the line
const KEEP := 12  # strokes that can be taken back

var data: Dictionary = {}  # see save.gd
var table  # table.gd
var phase := "aim"  # "aim": a person; "think": a regular; "roll": discs are moving; "over"
var x := 37.0  # the striker on its line, as the person who plays sees it
var angle := 0.0
var power := 0.8
var said := ""  # a hint, for words.gd
var took_back := false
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
var sounds: Node
var board
var plates
var strength
var title: Label
var sentence: Label
var header_row: Control
var strength_row: Control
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
var back_btn: Button
var left_btn: Button
var right_btn: Button
var go_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _run := 0  # raised with every new board and every step back: what waits for an older one stops
var _fitted := 0  # what the page was last laid out for, see _fit_page()
var _settling := 0  # frames in which it is laid out once more
var _asked := 0  # raised when the player does something: a hint still being thought about is dropped
var _placed := -1.0  # where one of the regulars has put the striker down, before the stroke
var _clock := 0.0  # time the moving discs are behind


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


func _process(delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built
	if phase == "roll" and not instant:
		_roll(delta)


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its board.
func _adopt(d: Dictionary) -> void:
	_run += 1
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_forget()
	power = data["power"]
	table = Table.from_dict(data["board"])
	if table == null:
		_lay()
	elif not data["shot"].is_empty():
		# The app was closed while the discs were moving: the stroke is played to its end.
		table.strike(data["shot"][0], data["shot"][1], data["shot"][2])
		table.sim.finish()
		table.settle()
		data["shot"] = []
	rebuild()
	_next()


## Nothing has been played on this device yet.
func is_new() -> bool:
	return int(data["boards"]) == 0 and table.strokes == 0 and data["points"] == [0, 0]


## While discs are moving the saved board stays the one from before the stroke, which is saved beside it: a setting
## may be changed meanwhile, and the app may be closed.
func persist() -> void:
	if phase != "roll":
		data["board"] = table.to_dict()
	data["power"] = power
	data["reduced_motion"] = motion.reduced_motion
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


func is_alone() -> bool:
	return data["who"] == "alone"


func is_two() -> bool:
	return data["who"] == "two"


func rival() -> String:
	return "" if is_alone() or is_two() else str(data["who"])


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The board stays as it is.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	var tracks: Array = [] if board == null else [board.tracks, board.older, board.goal]
	Screen.clear(self)
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	if sounds == null or not is_instance_valid(sounds) or sounds.is_queued_for_deletion():
		sounds = Sounds.new()
		add_child(sounds)
	if not tracks.is_empty():
		board.tracks = tracks[0]
		board.older = tracks[1]
		board.goal = tracks[2]
	_fitted = 0
	SafeArea.attach(scroll)
	Display.apply(self)
	render()
	_fit_page()


func _fonts() -> void:
	# A word must come from one font: Rozha One has Latin and Devanagari letters only.
	var poster := Look.font("res://fonts/RozhaOne-Regular.ttf", 400)
	f_num = Look.font("res://fonts/FiraSans-ExtraBold.ttf", 800)
	f_title = poster if Screen.poster_speaks(TranslationServer.get_locale()) else Look.font("res://fonts/FiraSans-ExtraBold.ttf", 800)
	f_ui = Look.font("res://fonts/FiraSans-SemiBold.ttf", 600)
	f_ui_bold = Look.font("res://fonts/FiraSans-ExtraBold.ttf", 800)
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


# ── boards and matches ──────────────────────────────────────────────────────
func _forget() -> void:
	_asked += 1
	said = ""
	if board != null:
		board.goal = []


## A fresh board. Who begins changes from board to board; the first one is the player's.
func _lay() -> void:
	_run += 1
	_forget()
	table = Table.new()
	table.start(int(data["laid"]) % 2, is_alone())
	data["laid"] = int(data["laid"]) + 1
	data["back"] = []
	data["shot"] = []
	data["counted"] = false
	took_back = false
	x = 37.0
	angle = 0.0
	if board != null:
		board.tracks = []
		board.older = []


func is_match_over() -> bool:
	return data["counted"] and (is_alone() or data["points"].max() >= int(data["target"]))


func next_board() -> void:
	_lay()
	_begin()


func new_match() -> void:
	at_rest()
	data["who"] = data["next_who"]
	data["target"] = data["next_target"]
	data["points"] = [0, 0]
	data["laid"] = 0
	_lay()
	_begin()


func _begin() -> void:
	persist()
	Feedback.play("page", self)
	_next()


## Adds the board to the match and the record, once.
func _count_up() -> void:
	if data["counted"] or not table.over:
		return
	data["counted"] = true
	data["boards"] = int(data["boards"]) + 1
	if is_alone():
		if int(data["best"]) == 0 or table.strokes < int(data["best"]):
			data["best"] = table.strokes
	else:
		var p: Array = data["points"].duplicate()
		p[table.winner] += table.points
		data["points"] = p
		if is_match_over() and rival() != "":
			var row: Array = data["record"][rival()]
			data["record"][rival()] = [row[0] + (1 if p[0] > p[1] else 0), row[1] + 1]
	if is_match_over():
		review.record_completion(int(data["boards"]))


# ── turns ───────────────────────────────────────────────────────────────────
func is_mine() -> bool:
	return phase == "aim"


## Everything lies still: whose turn is it?
func _next() -> void:
	if table.over:
		phase = "over"
		_count_up()
		persist()
		render()
		return
	if rival() != "" and table.turn == 1:
		phase = "think"
		render()
		_rival()
		return
	phase = "aim"
	x = _free(x)
	persist()
	render()


## The player's view of the line: on the far side left and right change places.
func _to_board(seat_x: float) -> float:
	return Sim.SIZE - seat_x if table.turn == 1 else seat_x


func _free(seat_x: float) -> float:
	return _to_board(table.clamp_place(table.turn, _to_board(seat_x)))


## One of the regulars looks for a line, puts the striker down and plays.
func _rival() -> void:
	var run := _run
	_placed = -1.0
	var brain := Brain.new()
	brain.begin(table, Brain.WHO[rival()], hash([table.strokes, int(data["boards"]), str(table.to_dict()["at"])]))
	if instant:
		while not brain.is_done():
			brain.step()
	else:
		var from := Time.get_ticks_msec()
		var placed := 0
		while placed == 0 or Time.get_ticks_msec() - placed < SHOW * 1000.0 or sheet_layer.get_child_count() > 0:
			var until := Time.get_ticks_msec() + THINK_MS
			while not brain.is_done() and Time.get_ticks_msec() < until:
				brain.step()
			if placed == 0 and brain.is_done() and Time.get_ticks_msec() - from > (PAUSE - SHOW) * 1000.0:
				placed = Time.get_ticks_msec()
				_placed = brain.stroke()[0]
				brain._rng.seed = hash([table.strokes, 7])  # looking at the stroke used up chance: start again
				_render_board()
			await get_tree().process_frame  # nobody plays behind an open sheet
			if run != _run or not is_inside_tree():
				return
	brain._rng.seed = hash([table.strokes, 7])
	var s := brain.stroke()
	_stroke(s[0], s[1], s[2])


## The striker leaves. What was played is saved first, so closing the app is no way out of a bad stroke.
func _stroke(at: float, way: float, hard: float) -> void:
	at = Save.exact(at)
	way = Save.exact(way)
	hard = Save.exact(hard)
	_placed = -1.0
	data["shot"] = [at, way, hard]
	persist()
	phase = "roll"
	_clock = 0.0
	board.older = board.tracks
	board.tracks = []
	board.sinking = {}
	table.sim.tracing = true
	table.strike(at, way, hard)
	if instant:
		table.sim.finish()
		_still()
		return
	sounds.play("flick", hard)
	render()


func _roll(delta: float) -> void:
	_clock += minf(delta, 0.05)
	while _clock > 0.0:
		var dt: float = table.sim.step()
		for e in table.sim.events:
			sounds.play(e[0], e[2])
		if dt <= 0.0:
			_still()
			return
		_clock -= dt
	for i in table.sim.fell:
		if not board.sinking.has(i):
			board.sinking[i] = 0.0
	for i in board.sinking:
		board.sinking[i] = 1.0 if motion.reduced_motion else minf(1.0, board.sinking[i] + delta * 5.0)
	_show_tracks()
	board.queue_redraw()


func _show_tracks() -> void:
	var out: Array = []
	for i in Sim.COUNT:
		if i < table.sim.tracks.size() and table.sim.tracks[i].size() > 1:
			var pts: PackedVector2Array = table.sim.tracks[i].duplicate()
			if table.sim.on[i] == 1 or i in table.sim.fell:
				pts.append(table.sim.pos[i])
			out.append([i, pts])
	board.tracks = out


func _still() -> void:
	_show_tracks()
	board.sinking = {}
	table.settle()
	data["shot"] = []
	_forget()
	angle = 0.0
	if not instant:
		if table.over:
			var mine: bool = table.winner == 0 or is_two()
			Feedback.play("solve" if mine else "chime", self)
			if mine:
				motion.celebrate(fx_layer, board.get_global_rect().get_center(), [Palette.GOLD, Palette.QUEEN, Palette.CREAM])
		elif table.last["foul"]:
			Feedback.play("error", self)
		elif table.last["own"] > 0 or table.last["queen"] in ["up", "covered"]:
			Feedback.play("chime", self)
	_next()


# ── play ────────────────────────────────────────────────────────────────────
func on_slide(to: float) -> void:
	if not is_mine():
		return
	x = _free(to)
	_touched()


func on_aim(to: float) -> void:
	if not is_mine():
		return
	angle = wrapf(to, -PI, PI)
	_touched()


func on_turn(steps: float) -> void:
	on_aim(angle + deg_to_rad(NUDGE * steps))


func on_strength(value: float) -> void:
	power = clampf(value / 100.0, 0.0, 1.0)
	_asked += 1
	if is_mine() and said != "":
		_forget()
		render()


func _touched() -> void:
	_asked += 1  # a hint still being thought about must not undo what the player sets now
	if said != "" or not board.goal.is_empty():
		_forget()
		render()
	else:
		_render_board()


## Plays the most promising strokes through on a board in mind, sets the best one and says what it does.
func on_hint() -> void:
	if not is_mine():
		return
	Feedback.play("tap", self)
	_forget()
	var brain := Brain.new()
	brain.begin(table, Brain.HINT, 1)
	var asked := _asked
	hint_btn.on = true
	hint_btn.queue_redraw()
	while not brain.is_done():
		var until := Time.get_ticks_msec() + THINK_MS
		while not brain.is_done() and (instant or Time.get_ticks_msec() < until):
			brain.step()
		if not instant:
			await get_tree().process_frame
			if asked != _asked or not is_inside_tree() or not is_mine():
				return
	if brain.best.is_empty():
		said = "none"
		render()
		return
	x = Save.exact(_to_board(brain.best[0]))
	angle = Save.exact(brain.best[1])
	power = Save.exact(brain.best[2])
	strength.set_value_no_signal(power * 100.0)
	strength.queue_redraw()
	said = Words.reason(brain)
	board.goal = brain.best_goal if said != "none" else []
	render()


## Everything goes back to where it lay before the player's last stroke. Its tracks stay in the powder.
func on_back() -> void:
	if not can_go_back():
		return
	var back: Array = data["back"]
	var was: Dictionary = back[-1]
	_run += 1
	_forget()
	var played: int = table.strokes
	table = Table.from_dict(was["board"])
	if is_alone():
		table.strokes = played  # alone every stroke counts, also one that is taken back
	x = was["x"]
	angle = was["angle"]
	power = was["power"]
	strength.set_value_no_signal(power * 100.0)
	strength.queue_redraw()
	data["back"] = back.slice(0, -1)
	took_back = true
	phase = "aim"
	# What the other side did since is gone; what the player did is what one wants to see.
	board.tracks = was.get("tracks", [])
	board.older = []
	Feedback.play("page", self)
	persist()
	render()


## While a board is being played. Once it is over it counts.
func can_go_back() -> bool:
	return is_mine() and not data["back"].is_empty()


## The main button: Shoot, or what comes after a board.
func on_go() -> void:
	if phase == "over":
		sheets.open_board()
		return
	if not is_mine():
		return
	took_back = false
	x = Save.exact(x)
	angle = Save.exact(angle)
	power = Save.exact(power)
	var was := {"board": table.to_dict(), "x": x, "angle": angle, "power": power}
	data["back"] = (data["back"] + [was]).slice(-KEEP)
	var mark: int = data["back"].size() - 1
	var run := _run
	_forget()
	if instant:
		# The tracks belong to the stroke, also when the answer has already been played.
		var t = Table.from_dict(was["board"])
		t.sim.tracing = true
		t.strike(_to_board(x), angle, power)
		t.sim.finish()
		_remember(t.sim, mark)
	_stroke(_to_board(x), angle, power)
	if not instant:
		while phase == "roll" and run == _run and is_inside_tree():
			await get_tree().process_frame
		if run == _run and is_inside_tree() and mark < data["back"].size():
			_remember(table.sim, mark)


func _remember(sim, mark: int) -> void:
	var out: Array = []
	for i in Sim.COUNT:
		if i < sim.tracks.size() and sim.tracks[i].size() > 1:
			out.append([i, sim.tracks[i].duplicate()])
	data["back"][mark]["tracks"] = out


## A setting changed: it counts at once.
func settings_changed() -> void:
	persist()
	render()


## A match is over and the player goes on: the one pause where the system review request may appear.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, is_match_over())


# ── render ──────────────────────────────────────────────────────────────────
func render() -> void:
	if board == null or not is_inside_tree():
		return
	var mine := is_mine()
	_render_board()
	plates.plates = Words.plates(self)
	plates.accessibility_name = Words.spoken_plates(self)
	plates.queue_redraw()
	sentence.text = Words.sentence(self)
	strength.editable = mine
	strength.set_value_no_signal(power * 100.0)
	strength.queue_redraw()
	hint_btn.disabled = not mine
	hint_btn.on = said != ""
	back_btn.disabled = not can_go_back()
	left_btn.disabled = not mine
	right_btn.disabled = not mine
	for b in [hint_btn, back_btn, left_btn, right_btn]:
		b.queue_redraw()
	go_btn.text = Words.action(self)
	go_btn.accessibility_name = go_btn.text
	go_btn.disabled = not (mine or phase == "over")
	Screen.dress(self, go_btn, not go_btn.disabled)
	_fitted = 0  # dressing sets the text size again
	_fit_page()


func _render_board() -> void:
	board.table = table
	board.turned = is_two() and table.turn == 1
	board.active = is_mine()
	board.moving = phase == "roll"
	board.show_striker = is_mine() or phase == "think" and _placed >= 0.0
	if phase == "think" and _placed >= 0.0:
		board.x = _placed
	board.guide_kind = data["guide"]
	if is_mine():
		board.x = x
		board.angle = angle
		board.guide = Aim.path(_seen(), Vector2(x, Sim.BASE), Vector2(0, -1).rotated(angle))
	board.accessibility_name = Words.board(self)
	board.queue_redraw()


## The discs as the one who plays sees them.
func _seen() -> RefCounted:
	if not board.turned:
		return table.sim
	var s := Sim.new()
	s.copy_from(table.sim)
	for i in Sim.COUNT:
		s.pos[i] = board.seat(s.pos[i])
	return s


func _input(e: InputEvent) -> void:
	if e is InputEventKey:
		using_keys = true
	elif e is InputEventMouseButton or e is InputEventScreenTouch:
		using_keys = false


## Keys for the two things a finger does on the board.
func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or not is_mine() or sheet_layer.get_child_count() > 0:
		return
	match (e as InputEventKey).keycode:
		KEY_A:
			on_slide(x - 1.0)
		KEY_D:
			on_slide(x + 1.0)
		KEY_Q:
			on_turn(-1)
		KEY_E:
			on_turn(1)
		KEY_H:
			on_hint()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_APPLICATION_FOCUS_IN:
			nudges.scheduler.set_in_session(true)
			if is_node_ready() and data.get("look") == "auto" and pal != Palette.tokens("auto") and sheet_layer.get_child_count() == 0:
				rebuild()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			# Android's Back closes the sheet on top first, then saves and leaves.
			if is_node_ready() and not sheets.back():
				_keep()
				quit_app.call()
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and table != null:
				_keep()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(not table.over, Words.NAMES["nilu"], int(data["boards"]), ReviewBridge.local_day_ordinal() + 2)


func _keep() -> void:
	persist()


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_value: int) -> void:
	QaStage.reset(self, seed_value)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
