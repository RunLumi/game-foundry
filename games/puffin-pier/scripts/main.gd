extends Control
## Puffin Pier: the game's state and flow. The rally is in sim.gd, the bird that plays against you in
## brain.gd, the thirty tables in pier.gd, drawing and fingers in table_view.gd, the screen in
## screen.gd, its size in fit.gd, every sentence in words.gd, sheets in sheets.gd. See ../DESIGN.md.
## Time only runs while a finger is on the table.

const Sim = preload("res://scripts/sim.gd")
const Brain = preload("res://scripts/brain.gd")
const Pier = preload("res://scripts/pier.gd")
const Palette = preload("res://scripts/palette.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Nudges = preload("res://scripts/nudges.gd")
const Screen = preload("res://scripts/screen.gd")
const Fit = preload("res://scripts/fit.gd")
const Sounds = preload("res://scripts/sounds.gd")
const Tape = preload("res://scripts/tape.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const I18n = preload("res://scripts/i18n.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")

const RELEASE := 1  # the store build number; raise with every store release (review request limit)
const PACES := {"calm": 120.0, "middle": 170.0, "brisk": 230.0}  # the puck's top speed
const EASE_IN := 0.45  # seconds until the table runs at full speed after a finger comes down
const GOAL_PAUSE := 1.3
const REPLAY_SPEED := 0.3

enum {PLAY, GOAL, REPLAY, OVER}

var data: Dictionary = {}  # saved settings, unfinished games and lamps, see save.gd
var sim := Sim.new()
var brain := Brain.new()
var tape := Tape.new()  # the last seconds of the rally
var phase := PLAY
var clock := 0.0  # seconds left of a goal's pause, or the frame of a replay
var ease_in := 0.0
var owed := 0.0  # time not yet played, less than one step
var said := ""  # what just happened; cleared by the next hit
var first_lamp := false  # this win lit a lamp
var losses := 0  # in a row at this table, since it was opened
var instant := false  # no waiting for animation (headless tests and captures)
var using_keys := false
var pal: Dictionary = {}
var f_title: Font
var f_ui: Font
var f_ui_bold: Font
var motion := Motion.new()
var review := ReviewBridge.new()
var nudges := Nudges.new()
var sounds: Sounds
var view
var crowd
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
var again_btn: Button  # the slow replay
var pier_btn: Button
var next_btn: Button
var sheets: Sheets
var quit_app: Callable  # replaced by tests, so no test really quits
var _was_live := false
var _line := 5  # goals to win this game, see to_win()
var _aim := {}  # side -> where its finger was at the last frame


func _ready() -> void:
	instant = DisplayServer.get_name() == "headless"
	motion.owner = self
	sounds = Sounds.new()
	sounds.name = "Sounds"
	add_child(sounds)
	review.load_state()
	Display.watch(self)
	get_viewport().size_changed.connect(_resized)
	get_tree().quit_on_go_back = false  # Back closes a sheet first, see _notification
	quit_app = get_tree().quit
	_adopt(Save.read())


func _process(delta: float) -> void:
	_fit_page()  # the window can settle to its real size after the page was built
	if view == null or sheet_layer == null:
		return
	if crowd.hop > 0.0:
		crowd.hop = maxf(0.0, crowd.hop - delta)
		crowd.queue_redraw()
	view.keys(delta)
	run(minf(delta, 0.05))


# ── data ────────────────────────────────────────────────────────────────────
## Takes over saved data (at launch, or from a restored backup) and shows its table.
func _adopt(d: Dictionary) -> void:
	data = d
	motion.reduced_motion = bool(data["reduced_motion"])
	_lay_table()
	rebuild()


func persist() -> void:
	var key := game_key()
	if is_over() or not started():
		(data["open"] as Dictionary).erase(key)
	else:
		data["open"][key] = sim.pack()
	data["reduced_motion"] = motion.reduced_motion
	Save.write(data)


## Replaces the saved data with a backup's, and shows its table.
func adopt_backup(text: String) -> bool:
	var d := Save.restore(text)
	if d.is_empty():
		return false
	Save.apply_display(text)
	_adopt(d)
	persist()
	return true


func two() -> bool:
	return data["two"]


## Goals this game is played to: the setting, or one more than the leader has when it was lowered since.
func to_win() -> int:
	return _line


func _draw_line() -> void:
	_line = maxi(int(data["to_win"]), maxi(sim.goals[0], sim.goals[1]) + 1)


func game_key() -> String:
	return ("two" if two() else "one") + str(data["table"])


## Over, also while its last goal is shown again.
func is_over() -> bool:
	return phase == OVER or (phase == REPLAY and tape.back_to == OVER)


## Has anything happened in this game?
func started() -> bool:
	return sim.ticks > 0 and (sim.served < 0 or sim.goals[0] + sim.goals[1] > 0)


func is_won(i: int) -> bool:
	return (data["won"] as Dictionary).has(str(i))


func won_in(stretch: int) -> int:
	var n := 0
	for k in Pier.PER_STRETCH:
		if is_won(stretch * Pier.PER_STRETCH + k):
			n += 1
	return n


# ── build ───────────────────────────────────────────────────────────────────
## Builds the whole screen again, for a new language or look. The game carries on.
func rebuild() -> void:
	I18n.apply(str(data["lang"]))
	pal = Palette.tokens(str(data["look"]))
	_drop_children()
	_fonts()
	sheets = Sheets.new(self)
	Screen.build(self)
	SafeArea.attach(scroll)
	Display.apply(self)
	_fit_page()
	_dress_table()
	render()


func _drop_children() -> void:
	var gone: Array[Node] = []
	for c in get_children():
		if c.name != "FeedbackAudio" and c != sounds:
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
	# A word must come from one font. Mulish has no Greek, so Greek text gets Commissioner.
	var plain := "res://fonts/Commissioner-Greek.ttf" if TranslationServer.get_locale().begins_with("el") else "res://fonts/Mulish-Variable.ttf"
	f_title = Look.font("res://fonts/DelaGothic-Pier.ttf", 400)
	f_ui = Look.font(plain, 600)
	f_ui_bold = Look.font(plain, 800)
	if not I18n.attach_fallbacks([f_ui, f_ui_bold, f_title]):
		push_warning("No readable font for %s; showing English" % TranslationServer.get_locale())
		TranslationServer.set_locale("en")


func _resized() -> void:
	_fit_page.call_deferred()
	render()


func _fit_page() -> void:
	if scroll != null and margin != null:
		Fit.apply(self)


# ── a game ──────────────────────────────────────────────────────────────────
## Opens a table where it was left, or fresh. The game on the screen is kept for later.
func open_table(i: int, for_two: bool = two(), fresh: bool = false) -> void:
	persist()
	data["table"] = clampi(i, 0, Pier.count() - 1)
	data["two"] = for_two
	if fresh:
		(data["open"] as Dictionary).erase(game_key())
	losses = 0
	_lay_table()
	persist()
	Feedback.play("page", self)
	_dress_table()
	render()


func _lay_table() -> void:
	var i := int(data["table"])
	sim = Sim.new()
	sim.setup(Pier.layout(i), PACES[data["pace"]])
	_apply_help()
	sim.unpack((data["open"] as Dictionary).get(game_key()), 6)
	_draw_line()
	brain.setup(1, Pier.skill(i), hash([i, sim.ticks, sim.goals]))
	tape.clear()
	phase = PLAY
	owed = 0.0
	ease_in = 0.0
	said = ""
	first_lamp = false
	if view != null:
		view.let_go()


func _apply_help() -> void:
	sim.help(0, int(data["help_near"]))
	sim.help(1, int(data["help_far"]) if two() else 0)


## The same table again, from nothing to nothing.
func again() -> void:
	(data["open"] as Dictionary).erase(game_key())
	_lay_table()
	(data["open"] as Dictionary).erase(game_key())
	persist()
	_dress_table()
	render()


## A setting of the game changed: it counts from now on, also in this game.
func settings_changed() -> void:
	sim.top_speed = PACES[data["pace"]]
	_apply_help()
	if not is_over():
		_draw_line()
	persist()
	_dress_table()
	render()


## Time passes, if somebody touches the table. Whole steps only; the rest is owed to the next call.
func run(delta: float) -> void:
	match phase:
		PLAY:
			if view.strong != Display.high_contrast:
				view.contrast(Display.high_contrast)
			var live: bool = view.live() and sheet_layer.get_child_count() == 0
			if live != _was_live:
				_was_live = live
				if not live:
					ease_in = 0.0
					persist()
				render()
			if live:
				ease_in = minf(1.0, ease_in + delta / EASE_IN)
				advance(delta * ease_in)
		GOAL:
			view.age(delta)
			clock -= delta
			view.flash = clampf(clock / GOAL_PAUSE, 0.0, 1.0)
			if clock <= 0.0:
				_resume()
		REPLAY:
			clock += delta * 60.0 * REPLAY_SPEED
			if clock >= tape.shown_size():
				end_replay()
			else:
				tape.show(view, clock)
		_:
			view.age(delta)
			return
	view.queue_redraw()


## Plays `seconds` of the rally.
func advance(seconds: float) -> void:
	owed += seconds
	var steps := int(owed / Sim.STEP)
	for s in 2:  # a finger just come down starts where it is
		if not view.at.has(s):
			_aim.erase(s)
		elif not _aim.has(s):
			_aim[s] = view.at[s]
	var done := 0
	while owed >= Sim.STEP and phase == PLAY:
		owed -= Sim.STEP
		done += 1
		for s in 2:  # the finger's way since the last frame, shared out over its steps: a hit is as hard as it was meant
			if view.at.has(s) and (s == 0 or two()):
				sim.target[s] = (_aim[s] as Vector2).lerp(view.at[s], minf(1.0, float(done) / maxi(1, steps)))
		if view.keys_held and not view.at.has(0):
			sim.target[0] = view.at_keys
		if not two():
			brain.think(sim)
		sim.step()
		view.age(Sim.STEP)  # sparks live in the game's own time: they wait with everything else
		if sim.ticks % 2 == 0:
			tape.record(sim)
		if not sim.events.is_empty():
			_hear(sim.events)
	if done > 0:
		for s in view.at:
			_aim[s] = view.at[s]
	_show_sim()


func _hear(events: Array) -> void:
	for e in events:
		var kind: String = e[0]
		if kind.begins_with("goal"):
			_goal(int(kind.right(1)))
			return
		if not motion.reduced_motion:
			view.spark(e[1], e[2], kind == "bell")
		if kind.begins_with("hit"):
			sounds.play("hit", e[2])
			if said != "" or view.path.size() > 0:
				said = ""
				view.path = PackedVector2Array()
				render()
		else:
			sounds.play(kind, float(e[2]) * (0.7 if kind == "rail" else 1.0))


## A goal counts at once; the pause after it is only for looking.
func _goal(side: int) -> void:
	tape.keep()
	view.path = tape.path()
	view.scorer = side
	sounds.play("horn", 0.7)
	if maxi(sim.goals[0], sim.goals[1]) >= to_win():
		_finish()
		return
	sim.serve(1 - side)
	said = Words.goal(self, side)
	persist()
	phase = GOAL
	clock = GOAL_PAUSE
	view.flash = 1.0
	if side == 0 or two():
		_hop()
	render()
	if instant:
		_resume()


func _resume() -> void:
	phase = PLAY
	view.flash = 0.0
	ease_in = 0.0
	_show_sim()


func _finish() -> void:
	phase = OVER
	view.flash = 0.0
	view.let_go()
	_was_live = false
	var i := int(data["table"])
	if not two():
		if sim.goals[0] > sim.goals[1]:
			first_lamp = not is_won(i)
			data["won"][str(i)] = maxi(int(data["won"].get(str(i), 0)), sim.goals[0] - sim.goals[1])
			losses = 0
		else:
			losses += 1
	data["finished"] = int(data["finished"]) + 1
	review.record_completion(int(data["finished"]))
	persist()
	_show_sim()
	_show_lamps()
	if two() or sim.goals[0] > sim.goals[1]:
		_hop()
		motion.celebrate(fx_layer, view.get_global_rect().get_center(), [pal["lamp_on"], pal["leaf"], pal["table"], pal["sea"]])
	else:
		Feedback.play("page", self)
	render()


func _hop() -> void:
	if not motion.reduced_motion and not instant:
		crowd.hop = 1.0


# ── buttons ─────────────────────────────────────────────────────────────────
## The last goal again, slowly. A second press ends it.
func on_replay() -> void:
	if phase == REPLAY:
		end_replay()
		return
	if tape.kept.is_empty() or phase == GOAL:
		return
	tape.back_to = phase
	phase = REPLAY
	clock = 0.0
	view.path = tape.path()
	view.streak = PackedVector2Array()
	view.waiting = false
	view.let_go()
	tape.show(view, 0.0)
	render()


func end_replay() -> void:
	if phase != REPLAY:
		return
	phase = tape.back_to
	_show_sim()
	render()


func on_next() -> void:
	at_rest()
	if two():
		again()
	elif is_won(int(data["table"])) and sim.goals[0] > sim.goals[1]:
		open_table(next_table(int(data["table"])))
	else:
		var before := losses
		again()
		losses = before


## The first table after `from` without a lamp, going round; the next one when all are lit.
func next_table(from: int) -> int:
	for k in range(1, Pier.count()):
		var i := (from + k) % Pier.count()
		if not is_won(i):
			return i
	return (from + 1) % Pier.count()


## A game is over and the player goes on: the one pause where the system review request may appear.
## The bridge decides; without the native plugin it does nothing.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, phase == OVER)


# ── render ──────────────────────────────────────────────────────────────────
## Gives the view what only changes with the table or the settings.
func _dress_table() -> void:
	view.layout = {"posts": sim.posts, "bars": sim.bars}
	view.goal_half = sim.goal_half
	view.radii = sim.mallet_r
	view.two = two()
	view.dress = [0, 2 if two() else Pier.stretch_of(int(data["table"])) + 1]
	view.to_win = to_win()
	view.path = PackedVector2Array()
	view.redraw_all()
	_show_sim()
	_show_lamps()


func _show_sim() -> void:
	view.puck = sim.puck
	view.mallets = sim.mallet.duplicate()
	view.speeds = [sim.mallet_vel[0].length(), sim.mallet_vel[1].length()]
	view.goals = sim.goals
	view.streak = tape.streak(sim.puck) if phase == PLAY and sim.vel.length() > 60.0 and not motion.reduced_motion else PackedVector2Array()
	view.queue_redraw()


func _show_lamps() -> void:
	var s := Pier.stretch_of(int(data["table"]))
	crowd.stretch = s
	crowd.here = int(data["table"]) % Pier.PER_STRETCH
	crowd.lit = range(Pier.PER_STRETCH).map(func(k: int) -> bool: return is_won(s * Pier.PER_STRETCH + k))
	crowd.queue_redraw()


func render() -> void:
	if view == null or not is_inside_tree():
		return
	title_label.text = Words.title(self)
	Fit.fit_title(self, get_viewport_rect().size.x)
	sentence.text = Words.sentence(self)
	sentence.accessibility_name = sentence.text
	view.waiting = phase == PLAY and not view.live()
	view.contrast(Display.high_contrast)
	view.enabled = (phase == PLAY or phase == GOAL) and sheet_layer.get_child_count() == 0
	view.accessibility_name = I18n.t("Table. Near side %d, far side %d.") % [sim.goals[0], sim.goals[1]]
	_label(again_btn, I18n.t("Stop") if phase == REPLAY else I18n.t("Replay"))
	again_btn.accessibility_name = again_btn.text if phase == REPLAY else I18n.t("The last goal again, slowly")
	again_btn.disabled = tape.kept.is_empty()
	_label(pier_btn, I18n.t("Pier"))
	var over := is_over()
	next_btn.visible = over
	_label(next_btn, I18n.t("Next table") if over and not two() and sim.goals[0] > sim.goals[1] else I18n.t("Play again"))
	Screen.set_primary(self, next_btn, true)
	view.queue_redraw()
	_fit_page()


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
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED:
			nudges.scheduler.set_in_session(false)
			if is_node_ready() and view != null:
				view.let_go()  # a call came in: everything waits
				run(0.0)
				persist()
				if what == NOTIFICATION_APPLICATION_PAUSED and Nudges.available():
					nudges.offer(started() and phase != OVER, Words.foe(int(data["table"])), won_in(Pier.stretch_of(int(data["table"]))), ReviewBridge.local_day_ordinal() + 2)


# ── QA hooks (tests, tools/qa_shot.gd, store capture): see qa_stage.gd ──────
func qa_reset(seed_no: int) -> void:
	QaStage.reset(self, seed_no)


func qa_play_moves(n: int) -> void:
	QaStage.play(self, n)


func qa_mode(mode: String) -> void:
	QaStage.enter(self, mode)
