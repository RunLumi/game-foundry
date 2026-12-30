extends Control
## Backgammon Table: flow, state and persistence. Rules live in rules.gd, the computer in
## ai.gd, the board in board.gd, the drawn pieces in pieces.gd, sheets in sheets.gd.
## Identity: walnut board, bone and ebony checkers, teal and rust points. See ../DESIGN.md.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const DieFace = preload("res://scripts/kit/die_face.gd")
const Board = preload("res://scripts/board.gd")
const Sheets = preload("res://scripts/sheets.gd")
const I18n = preload("res://scripts/i18n.gd")
const Judge = preload("res://scripts/judge.gd")
const QA = preload("res://scripts/qa.gd")
const Record = preload("res://scripts/record.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Save = preload("res://scripts/save.gd")
const Screen = preload("res://scripts/screen.gd")
const Thinker = preload("res://scripts/thinker.gd")

## Raise with every store release (the build number): the system review request is made at most
## once per release.
const RELEASE := 2
const REST_S := 2.0  # the pause after a finished game before the review request may show

const WALNUT := Color("#4A2E1F")
const WALNUT_DEEP := Color("#2B1A11")
const BAR_WOOD := Color("#5A3826")
const TRAY_WOOD := Color("#3D2619")
const ON_WALNUT := Color("#F3E9D6")
const BONE := Color("#EADFC8")
const BONE_EDGE := Color("#8E7B5C")
const EBONY := Color("#1D1109")
const RING := Color("#E9DCC3")
const TEAL := Color("#2F7F86")
const RUST := Color("#C25A32")
const GOLD := Color("#E3B04B")
const GOLD_EDGE := Color("#7C5A14")
const INK := Color("#2A1A12")
const SLOT_EDGE := Color("#C9A98E")

const SAVE := "user://backgammon_v1.json"
const COACH := [
	"Tap one of your checkers.",
	"Tap a lit point to move it.",
	"Use both dice. Head for home.",
]
const AI_FIRST_DELAY := 0.9
const AI_STEP_DELAY := 0.55
const COMMIT_DELAY := 0.9
const PASS_DELAY := 1.4
const MAX_WIDTH := 560.0

var game_no := 1
var scores: Array = [0, 0]
var st: Dictionary = {}
var sel_from := -1
var die_sel := 0
var hint_from := -1
var hint_dest := -1
var why_text := ""
var note := ""
var coach_step := 0
var undo_stack: Array = []
var busy := false
var reduced_motion := false
var level := Save.NEW_LEVEL
var auto_move := true
var gammon_double := false
var instant := false
var games_played := 0
var games_won := 0
var pending: Variant = null
var lang := ""                   # "" follows the device
var rec: Dictionary = {}         # what decided this game (record.gd); {} when unknown
var practice := ""               # "" counts; "swap" = the computer's dice; "back" = from an earlier turn
var first_won := false           # how the game ended whose dice are played again
var rolled: Array = Record.no_dice()  # every counted throw: [yours, the computer's]
var review := ReviewBridge.new()
var dest: Dictionary = {}
var movable: Dictionary = {}
var legal_cache: Array = []
var auto_block := false
var token := 0
var ai_plan: Array = []
var ai_hits := 0
var last_rolls := -1
var cpu_base: Dictionary = {}    # the state the computer's turn started from
var thinker := Thinker.new()     # looks at every way to play the current roll
var last_cpu_steps: Array = []   # the computer's last turn in board pips; not saved
const TRAIL_BAR := -1            # trail origin for a checker the computer entered from its bar

var f_title: Font
var f_num: Font
var f_ui: Font
var f_ui_bold: Font
var look: Dictionary = {}
var look_you: Dictionary = {}
var look_cpu: Dictionary = {}
var motion := Motion.new()
var board: Board
var screen: Screen
var sheets: Sheets
var scroll: ScrollContainer
var margin: MarginContainer
var page: VBoxContainer
var fx_layer: Control
var sheet_layer: Control
var title_sub: Label = null
var status: Label
var help_btn: Button
var menu_btn: Button
var undo_btn: Button
var hint_btn: Button
var dice_box: Control
var dice: Array = []
var _legal_key := ""


func _ready() -> void:
	motion.owner = self
	instant = DisplayServer.get_name() == "headless"
	Judge.load_weights()
	_load()
	review.load_state()
	# Every string is translated explicitly (I18n.t), so the scene must not do it again.
	I18n.apply(lang)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fonts()
	motion.reduced_motion = reduced_motion
	board = Board.new(self)
	sheets = Sheets.new(self)
	screen = Screen.new(self)
	screen.build()
	Display.watch(self)
	get_viewport().size_changed.connect(_layout)
	if pending is Dictionary and _restore(pending):
		pass
	else:
		start_game(game_no)
		pending = null
		_layout()
		return
	pending = null
	_layout()
	_resume_flow()


func _exit_tree() -> void:
	thinker.drop()


## Android's Back: a sheet closes first; with none open the game saves and leaves.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	else:
		persist()
		get_tree().quit()


func _fonts() -> void:
	f_title = Look.font("res://fonts/Alegreya-Variable.ttf", 700)
	f_num = Look.font("res://fonts/Alegreya-Variable.ttf", 700, {}, {"lnum": 1, "tnum": 1})
	f_ui = Look.font("res://fonts/AtkinsonHyperlegible-Regular.ttf", 400)
	f_ui_bold = Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)
	font_fallbacks()
	look = {
		"bone": BONE, "bone_edge": BONE_EDGE, "ebony": EBONY, "ring": RING, "teal": TEAL, "rust": RUST,
		"gold": GOLD, "ink": INK, "bar": BAR_WOOD, "deep": WALNUT_DEEP, "tray": TRAY_WOOD, "tray_edge": Color(GOLD, 0.5), "on_deep": ON_WALNUT,
		"focus": Color("#FFF3C9"), "font": f_num, "help_ink": INK,
	}
	look_you = {"face": BONE, "pip": EBONY, "edge": BONE_EDGE, "held_ring": GOLD, "radius": 9}
	look_cpu = {"face": EBONY, "pip": BONE, "edge": RING, "held_ring": GOLD, "radius": 9}


## Fallbacks for the current language (and, for the language list, every language's own name).
## A language this device cannot draw is shown in English rather than as blanks.
func font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_ui, f_ui_bold], with_names):
		TranslationServer.set_locale("en")
		I18n.attach_fallbacks([f_ui, f_ui_bold], with_names)
	var chain: Array[Font] = [Look.font("res://fonts/AtkinsonHyperlegible-Bold.ttf", 700)]
	chain.append_array(f_ui_bold.fallbacks)
	f_title.fallbacks = chain


## Saves and applies a language ("" follows the device). Call relocalize() to redraw.
func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_fonts()
	persist()


## Rebuilds the screen in the current language. The game itself is untouched.
func relocalize() -> void:
	# The kit binds viewport signals to controls; drop those bound to what is freed here.
	var resized: Signal = get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		if cb.get_bound_arguments().any(func(a: Variant) -> bool: return a is Node and is_instance_valid(a) and is_ancestor_of(a)):
			resized.disconnect(cb)
	for c in get_children():
		if c.name != "FeedbackAudio":
			remove_child(c)
			c.queue_free()
	note = ""
	why_text = ""
	dice = []
	last_rolls = int(st["rolls"])
	board = Board.new(self)
	sheets = Sheets.new(self)
	screen = Screen.new(self)
	screen.build()
	Display.apply(self)
	_layout()


# ── persistence (file format: save.gd) ──────────────────────────────────────
func _load() -> void:
	var s := read_data()
	var clean := Save.parse(s)
	for k in clean:
		set(k, clean[k])
	coach_step = Save.coach(s, COACH.size())
	lang = I18n.saved(s.get("lang"))
	pending = s.get("game")


func snapshot() -> Dictionary:
	return {"state": st, "undo": undo_stack, "rec": rec, "practice": practice, "first_won": first_won}


func _restore(g: Dictionary) -> bool:
	if not R.valid(g.get("state")):
		return false
	st = R.normalised(g["state"])
	game_no = int(st["number"]) if int(st["number"]) >= 1 else game_no
	undo_stack.clear()
	var hist: Variant = g.get("undo", [])
	if hist is Array:
		for h in hist:
			if R.valid(h):
				undo_stack.append(R.normalised(h))
	if st["turn"] != 0 or st["phase"] != "move":
		undo_stack.clear()
	rec = Record.parse(g.get("rec"))
	practice = str(g.get("practice", "")) if str(g.get("practice", "")) in ["swap", "back"] else ""
	first_won = g.get("first_won") == true
	_clear_marks()
	note = ""
	why_text = ""
	return true


func persist() -> void:
	save_data({"game_no": game_no, "scores": scores, "coach": coach_step, "reduced_motion": reduced_motion,
		"level": level, "levels": AI.LEVELS.size(), "auto_move": auto_move, "gammon_double": gammon_double,
		"games_played": games_played, "games_won": games_won, "rolled": rolled, "lang": lang, "game": snapshot()})


func save_data(v: Dictionary) -> bool:
	return Save.write(SAVE, v)


func read_data() -> Dictionary:
	return Save.read(SAVE)


func _layout() -> void:
	screen.fit()
	render()


func _clear_marks() -> void:
	sel_from = -1
	die_sel = 0
	hint_from = -1
	hint_dest = -1


func _later(seconds: float, cb: Callable) -> void:
	if instant or not is_inside_tree():
		cb.call()
	else:
		get_tree().create_timer(seconds).timeout.connect(cb)


# ── the analysis of a roll (thinker.gd) ─────────────────────────────────────
## The state right after the current roll.
func turn_base() -> Dictionary:
	return undo_stack[0] if st["turn"] == 0 and not undo_stack.is_empty() else st


## Adds the turn that ends now to the record of this game.
func _record_turn(side: int, base: Dictionary) -> void:
	if rec.is_empty() or base.is_empty():
		return
	var top: Dictionary = thinker.ranked(base)[0]
	var b: Array = st["b"]
	rec = Record.add(rec, side, float(top["v"]), Judge.value(b[side], b[1 - side]), base, top["steps"])


# ── flow ────────────────────────────────────────────────────────────────────
func start_game(n: int, swapped: bool = false) -> void:
	sheets.close_sheets()
	game_no = clampi(n, 1, 999999)
	token += 1
	st = R.new_game(game_no, swapped)
	undo_stack.clear()
	_clear_marks()
	last_cpu_steps = []
	why_text = ""
	note = ""
	busy = false
	auto_block = false
	rec = Record.fresh()
	practice = "swap" if swapped else ""
	persist()
	render()
	if swapped:
		note = I18n.t("You have the computer's dice now.")
	elif st["turn"] == 0 and not instant:
		note = I18n.t("You play first.")
	_resume_flow()


func new_game() -> void:
	start_game(game_no + 1)


## The finished game once more with the sides of the dice exchanged: every throw the computer
## had is yours now, in the same order, and yours are the computer's. It does not count.
func swap_sides() -> void:
	if st["phase"] != "over":
		return
	if practice == "":
		first_won = int(st["winner"]) == 0
	start_game(game_no, true)


## Back to the turn that cost you most, with the stronger move starred and the same dice to
## follow. The rest is practice and does not count.
func go_back() -> void:
	var w: Dictionary = rec.get("worst", {})
	if st["phase"] != "over" or w.is_empty():
		return
	sheets.close_sheets()
	token += 1
	st = R.copy(w["state"])
	undo_stack.clear()
	_clear_marks()
	last_cpu_steps = []
	busy = false
	auto_block = true
	practice = "back"
	rec = {}
	var h := AI.named(st, w["steps"][0])
	hint_from = int(h["from"])
	hint_dest = int(h["to"])
	why_text = str(h["why"])
	note = I18n.t("The star marks a stronger move.")
	_legal_key = ""
	thinker.start(st, not instant)
	persist()
	render()


func _resume_flow() -> void:
	match str(st["phase"]):
		"over":
			sheets.show_game_end.call_deferred()
		"roll":
			_begin_turn()
		_:
			thinker.start(turn_base(), not instant)
			if st["turn"] == 1:
				_ai_turn()
			else:
				_human_check()


func my_turn() -> bool:
	return not busy and st["turn"] == 0 and st["phase"] == "move"


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func _begin_turn() -> void:
	st = R.roll(st)
	if practice == "":
		rolled = Record.count_throw(rolled, int(st["turn"]), st["dice"])
	thinker.start(st, not instant)
	_clear_marks()
	persist()
	render()
	if st["turn"] == 1:
		_ai_turn()
	else:
		_human_check()


## After a roll or a step of yours: pass, move for you, or wait for a tap.
func _human_check() -> void:
	if st["phase"] != "move" or st["turn"] != 0:
		return
	_legal_key = ""
	_refresh_legal()
	if legal_cache.is_empty():
		var had_dice: bool = not (st["left"] as Array).is_empty()
		note = I18n.t("No legal move. Turn passes.") if had_dice else ""
		render()
		token += 1
		var t := token
		_later(PASS_DELAY if had_dice else COMMIT_DELAY, func() -> void:
			if t == token:
				_commit())
		return
	if auto_move and not auto_block and legal_cache.size() == 1:
		token += 1
		var t2 := token
		_later(0.55, func() -> void:
			if t2 == token and my_turn() and legal_cache.size() == 1:
				note = I18n.t("Only one move, played for you.")
				_do_step(legal_cache[0], false))
	elif int((st["b"][0] as Array)[R.BAR]) > 0 and sel_from < 0:
		sel_from = R.BAR
		coach_step = maxi(coach_step, 1)
	render()


## Ends the turn that is in progress and rolls for the other side.
func _commit(msg: String = "") -> void:
	if st["phase"] != "move":
		return
	_record_turn(int(st["turn"]), turn_base() if st["turn"] == 0 else cpu_base)
	st = R.end_turn(st)
	undo_stack.clear()
	_clear_marks()
	auto_block = false
	coach_step = COACH.size()
	note = msg
	_begin_turn()


func _push_undo() -> void:
	undo_stack.append(R.copy(st))


func undo() -> void:
	if not can_undo():
		return
	token += 1
	st = undo_stack.pop_back()
	_clear_marks()
	note = ""
	auto_block = true
	Feedback.play("tap", self)
	persist()
	_legal_key = ""
	render()
	_human_check()


func _refuse(message: String, cell_pip: int = -1) -> void:
	note = message
	Feedback.play("error", self)
	if cell_pip >= 0 and board != null:
		var c := board.cell_for(cell_pip)
		if c != null:
			motion.shake(c)
	render()


func _my_count(pip: int) -> int:
	return int((st["b"][0] as Array)[pip])


func _steps_from(pip: int) -> Array:
	var out: Array = []
	for s in legal_cache:
		if s["from"] == pip and (die_sel == 0 or s["die"] == die_sel):
			out.append(s)
	return out


func tap_die(i: int) -> void:
	if not my_turn() or i >= (st["left"] as Array).size():
		return
	last_cpu_steps = []
	var v: int = st["left"][i]
	hint_from = -1
	hint_dest = -1
	if die_sel == v:
		die_sel = 0
	else:
		var ok := false
		for s in legal_cache:
			ok = ok or s["die"] == v
		if not ok:
			_refuse(I18n.t("That die cannot be played."))
			return
		die_sel = v
		if sel_from >= 0 and _steps_from(sel_from).is_empty():
			sel_from = -1
	note = ""
	Feedback.play("tap", self)
	render()


func tap_point(pip: int) -> void:
	if busy or st["phase"] != "move":
		return
	if st["turn"] != 0:
		return
	last_cpu_steps = []
	hint_from = -1
	hint_dest = -1
	if sel_from >= 0 and dest.has(pip):
		_do_step(_pick_step(sel_from, pip), true)
		return
	if pip >= 1 and _my_count(pip) > 0:
		if sel_from == pip:
			sel_from = -1
		elif not _steps_from(pip).is_empty():
			sel_from = pip
			coach_step = maxi(coach_step, 1)
			Feedback.play("tap", self)
			note = ""
		else:
			var why := I18n.t("That checker cannot move.")
			if _my_count(R.BAR) > 0 and pip != R.BAR:
				why = I18n.t("Enter from the bar first.")
			elif die_sel > 0:
				why = I18n.t("That checker cannot use this die.")
			_refuse(why, pip)
			return
		render()
		if sel_from >= 0 and board.cell_for(sel_from) != null:
			motion.pop(board.cell_for(sel_from), 0.5)
		return
	if sel_from >= 0:
		_refuse(I18n.t("Not a legal move."), pip)


func _pick_step(from: int, to: int) -> Dictionary:
	var best: Dictionary = {}
	for s in legal_cache:
		if s["from"] == from and s["to"] == to and (die_sel == 0 or s["die"] == die_sel):
			if best.is_empty() or s["die"] < best["die"]:
				best = s
	return best


func _do_step(s: Dictionary, manual: bool) -> void:
	if s.is_empty() or not R.is_legal(st, s):
		return
	_push_undo()
	var start: Vector2 = board.from_point(int(s["from"]))
	st = R.apply_step(st, s)
	_clear_marks()
	if manual:
		auto_block = false
		note = ""
	coach_step = maxi(coach_step, 2)
	Feedback.play("chime" if s["hit"] else "place", self)
	persist()
	_legal_key = ""
	render()
	_fly(start, s, 0)
	if st["phase"] == "over":
		_end_game()
	else:
		_human_check()


func _fly(start: Vector2, s: Dictionary, side: int) -> void:
	if instant or reduced_motion or not is_inside_tree():
		return
	var to: int = int(s["to"])
	var c: Board.Cell = board.cell_for(to) if side == 0 else (board.off_cpu if to == 0 else board.cell_for(25 - to))
	board.fly(start, c, side, fx_layer, 0.22)
	if s["hit"] and c != null:
		motion.pop(c, 0.7)


func _end_game() -> void:
	var res: Dictionary = st["result"]
	var w: int = int(res["winner"])
	_record_turn(w, turn_base() if w == 0 else cpu_base)
	if practice == "":
		scores[w] = int(scores[w]) + R.points(str(res["kind"]), gammon_double)
		games_played += 1
		if w == 0:
			games_won += 1
		review.record_completion(maxi(games_played, review.completions() + 1))
		if not instant:
			get_tree().create_timer(REST_S).timeout.connect(at_rest)
	undo_stack.clear()
	busy = false
	token += 1
	persist()
	render()
	sheets.show_game_end.call_deferred()


## The one place for the system review request: a finished, saved game with its result still open.
func at_rest() -> void:
	review.maybe_request_review(RELEASE, st["phase"] == "over" and sheets.page == "result")


# ── the computer ────────────────────────────────────────────────────────────
func _ai_turn() -> void:
	busy = true
	ai_plan = []
	ai_hits = 0
	last_cpu_steps = []
	token += 1
	var t := token
	render()
	_later(AI_FIRST_DELAY, func() -> void:
		if t == token:
			_ai_begin())


func _ai_begin() -> void:
	if st["turn"] != 1 or st["phase"] != "move":
		busy = false
		render()
		return
	if thinker.busy():
		var wait := token
		_later(0.1, func() -> void:
			if wait == token:
				_ai_begin())
		return
	cpu_base = R.copy(st)
	ai_plan = AI.choose(st, level, thinker.ranked(st)).duplicate()
	if ai_plan.is_empty():
		note = I18n.t("Computer cannot move.")
		render()
		var t := token
		_later(PASS_DELAY, func() -> void:
			if t == token:
				busy = false
				_commit(I18n.t("Computer cannot move.")))
		return
	_ai_step()


func _ai_step() -> void:
	if st["turn"] != 1 or st["phase"] != "move":
		busy = false
		render()
		return
	if ai_plan.is_empty():
		busy = false
		_commit(I18n.t("Computer hit your checker.") if ai_hits > 0 else "")
		return
	var s: Dictionary = ai_plan.pop_front()
	if not R.is_legal(st, s):
		var steps := R.legal(st)
		if steps.is_empty():
			ai_plan = []
			_ai_step()
			return
		s = steps[0]
	var start := _ai_start(s)
	st = R.apply_step(st, s)
	last_cpu_steps.append(_cpu_trail_step(s))
	if s["hit"]:
		ai_hits += 1
	Feedback.play("chime" if s["hit"] else "place", self)
	render()
	_fly(start, s, 1)
	if st["phase"] == "over":
		_end_game()
		return
	token += 1
	var t := token
	_later(AI_STEP_DELAY, func() -> void:
		if t == token:
			_ai_step())


## Canvas position of the computer's checker before it moves (its point p is your point 25 - p).
func _ai_start(s: Dictionary) -> Vector2:
	var f: int = int(s["from"])
	if f == R.BAR:
		return board.bar_cpu.top_global()
	return board.from_point(25 - f)


## One computer step in board pips for the trail: from is 1..24 or TRAIL_BAR for its bar,
## to is 1..24 or 0 when borne off. Computer point p is your point 25 - p.
func _cpu_trail_step(s: Dictionary) -> Dictionary:
	var f: int = int(s["from"])
	var t: int = int(s["to"])
	return {"from": TRAIL_BAR if f == R.BAR else 25 - f, "to": 0 if t == 0 else 25 - t}


## The computer's last turn is marked only once it hands the table back to you.
func cpu_trail_shown() -> bool:
	return not last_cpu_steps.is_empty() and not busy and st["turn"] == 0 and st["phase"] == "move"


# ── hint ────────────────────────────────────────────────────────────────────
func hint() -> void:
	if not my_turn() or legal_cache.is_empty():
		return
	var h := AI.hint(st)
	if h.is_empty():
		return
	last_cpu_steps = []
	sel_from = -1
	die_sel = 0
	hint_from = int(h["from"])
	hint_dest = int(h["to"])
	why_text = str(h["why"])
	note = ""
	Feedback.play("tap", self)
	render()


# ── render ──────────────────────────────────────────────────────────────────
func _refresh_legal() -> void:
	var k := R.key(st) if (st["turn"] == 0 and st["phase"] == "move") else "other"
	if k != _legal_key:
		_legal_key = k
		legal_cache = R.legal(st) if k != "other" else []
	dest = {}
	movable = {}
	if not my_turn():
		return
	for s in legal_cache:
		if die_sel == 0 or s["die"] == die_sel:
			movable[s["from"]] = true
			if sel_from >= 0 and s["from"] == sel_from:
				dest[s["to"]] = true
	if sel_from >= 0 and not movable.has(sel_from):
		sel_from = -1


func result_line() -> String:
	var you: bool = int(st["result"]["winner"]) == 0
	match str(st["result"]["kind"]):
		"gammon":
			return I18n.t("You win a gammon.") if you else I18n.t("Computer wins a gammon.")
		"backgammon":
			return I18n.t("You win a backgammon.") if you else I18n.t("Computer wins a backgammon.")
	return I18n.t("You win the game.") if you else I18n.t("Computer wins the game.")


func status_text() -> String:
	if st["phase"] == "over":
		return result_line()
	if busy:
		return note if note != "" else I18n.t("Computer is moving.")
	if note != "":
		return note
	if st["turn"] != 0:
		return I18n.t("Computer to play.")
	if (st["left"] as Array).is_empty():
		return I18n.t("Turn done.")
	if coach_step < COACH.size() and hint_from < 0:
		return I18n.t(COACH[coach_step])
	if hint_from >= 0:
		return I18n.t("Try the starred checker.")
	if sel_from >= 0:
		return I18n.t("Tap a lit point.")
	if _my_count(R.BAR) > 0:
		return I18n.t("Enter from the bar.")
	return I18n.t("Your move. Tap a checker.")


func render() -> void:
	if not is_inside_tree() or board == null or board.root == null or status == null or st.is_empty():
		return
	_refresh_legal()
	status.text = status_text()
	undo_btn.disabled = not can_undo()
	hint_btn.disabled = not (my_turn() and not legal_cache.is_empty())
	for b in [undo_btn, hint_btn]:
		(b.get_child(0) as Control).queue_redraw()
	_render_dice()
	board.place_all()


func _render_dice() -> void:
	var left: Array = st["left"] if st["phase"] == "move" else []
	var mine: bool = st["turn"] == 0
	var fresh: bool = int(st["rolls"]) != last_rolls
	for i in 4:
		var d: DieFace = dice[i]
		if i < left.size():
			d.visible = true
			d.look = look_you if mine else look_cpu
			d.reduced_motion = reduced_motion or instant
			var old: Variant = d.get_meta("tumble") if d.has_meta("tumble") else null
			if old is Tween and (old as Tween).is_valid():
				(old as Tween).kill()
				d.offset_transform_scale = Vector2.ONE
				d._spin = 0.0
			d.set_value(int(left[i]))
			d.held = mine and die_sel == int(left[i])
			d.disabled = not my_turn()
			var said: String = I18n.t("Your die: %d") if mine else I18n.t("Computer's die: %d")
			d.accessibility_name = said % int(left[i]) + (", " + I18n.t("chosen") if d.held else "")
			d.tooltip_text = d.accessibility_name
			if fresh and not reduced_motion and not instant:
				d.set_meta("tumble", d.tumble(int(left[i]), 0.5, i * 0.06))
		else:
			d.visible = false
	if fresh:
		last_rolls = int(st["rolls"])


# ── QA hooks (scripts/qa.gd; used by tests, tools/qa_shot.gd and the store capture) ──
func qa_reset(seed_no: int) -> void:
	QA.new(self).reset(seed_no)


func qa_play_turns(n: int) -> void:
	QA.new(self).play_turns(n)


func qa_play_game(max_turns: int = 600) -> int:
	return QA.new(self).play_game(max_turns)


func qa_mode(mode: String) -> void:
	QA.new(self).mode(mode)
