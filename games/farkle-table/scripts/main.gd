extends Control
## Farkle Table. Two places: the table (a match against computers and people here) and the score pad for
## real dice. This file owns the state and the flow; screen.gd draws it, sheets.gd the sheets.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Match = preload("res://scripts/match.gd")
const Pad = preload("res://scripts/pad.gd")
const Records = preload("res://scripts/records.gd")
const Screen = preload("res://scripts/screen.gd")
const Sheets = preload("res://scripts/sheets.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
## The build number, raised with every store release: the system review request is made at most once
## for each release.
const RELEASE := 10
const REST_S := 2.5     # a finished match rests this long before the review request may show
const STEP_S := 0.62    # one step of a computer's turn
const COACH_STEPS := 3

var game := Match.new()
var pad := Pad.new()
var on_pad := false
var mask := 0
var hint_mask := 0
var note := ""
var lost_dice: Array = []    # the roll that farkled, shown until the next one
var show_roll := false       # the next render lets the dice roll
var house: Dictionary = R.preset("table")
var chosen: Array = [1]      # who sits opposite in the next match: computers 0 to 3, or PERSON
var records := Records.new()
var coach := 0
var reduced_motion := false
var lang := ""
var review := ReviewBridge.new()
var motion := Motion.new()
var screen: Screen
var sheets: Sheets
var f_display: Font
var f_text: Font
var f_bold: Font
var fx_layer: Control
var sheet_layer: Control
var clock: Timer
var passed_at := -1000         # when a turn last ended: a double tap must not hit the next key


func _ready() -> void:
	motion.owner = self
	_load()
	review.load_state()
	# Every string is translated explicitly (I18n.t), so the scene must not do it again.
	I18n.apply(lang)
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_fonts()
	motion.reduced_motion = reduced_motion
	clock = Timer.new()
	clock.one_shot = true
	clock.timeout.connect(_computer_step)
	_construct()
	render()
	Display.watch(self)
	get_viewport().size_changed.connect(render)
	_arm()


func _process(_delta: float) -> void:
	sheets.follow_keyboard()


## Android's Back: a sheet closes first, the pad leads back to the table, then the game leaves.
func _notification(what: int) -> void:
	if sheets == null:
		return
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		persist()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if sheets.is_open():
			sheets.back()
		elif on_pad:
			show_pad(false)
		else:
			persist()
			get_tree().quit()


func _fonts() -> void:
	f_display = Look.font(P.FONT_DISPLAY, 700, {}, {"lnum": 1, "tnum": 1})
	f_text = Look.font(P.FONT_UI, 500)
	f_bold = Look.font(P.FONT_UI, 650)
	font_fallbacks()


## Fallbacks for the current language (and, for the language list, every language's own name). A
## language this device cannot draw is shown in English rather than as blanks.
func font_fallbacks(with_names: bool = false) -> void:
	if not I18n.attach_fallbacks([f_text, f_bold, f_display], with_names):
		TranslationServer.set_locale("en")
		I18n.attach_fallbacks([f_text, f_bold, f_display], with_names)


func _construct() -> void:
	screen = Screen.new(self)
	screen.build()
	fx_layer = _layer()
	sheet_layer = _layer()
	sheets = Sheets.new(self)
	if clock.get_parent() == null:
		add_child(clock)


func _layer() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c


func set_language(code: String) -> void:
	lang = code
	I18n.apply(code)
	_fonts()
	persist()


## Rebuilds the screen in the current language; the match and the pad are untouched.
func relocalize() -> void:
	# The kit binds viewport signals to controls; drop those bound to what is freed here.
	var resized: Signal = get_viewport().size_changed
	for conn in resized.get_connections():
		var cb: Callable = conn["callable"]
		if cb.get_bound_arguments().any(func(a: Variant) -> bool: return is_instance_valid(a) and a is Node and is_ancestor_of(a)):
			resized.disconnect(cb)
	for c in get_children():
		if c != clock and c.name != "FeedbackAudio":
			remove_child(c)
			c.queue_free()
	note = ""
	_construct()
	Display.apply(self)
	render()


# ── saving ──────────────────────────────────────────────────────────────────
func snapshot() -> Dictionary:
	return {"match": game.to_dict(), "pad": pad.to_dict() if not pad.seats.is_empty() else {}, "on_pad": on_pad, "mask": mask,
		"house": house, "chosen": chosen, "records": records.to_dict(), "coach": coach, "reduced_motion": reduced_motion, "lang": lang}


func persist() -> void:
	Records.write(snapshot())


func _load() -> void:
	_adopt(Records.read())


func _adopt(s: Dictionary) -> void:
	house = R.clean(s.get("house"))
	reduced_motion = s.get("reduced_motion") == true
	lang = I18n.saved(s.get("lang"))
	coach = Match.whole(s.get("coach"), 0, COACH_STEPS)
	records = Records.new()
	records.from_dict(s.get("records"))
	chosen = [1]
	if s.get("chosen") is Array and s["chosen"].size() in [1, 2, 3]:
		chosen = s["chosen"].map(func(x: Variant) -> int: return Match.whole(x, Match.PERSON, Match.VERA, 1))
	game = Match.new()
	if not game.from_dict(s.get("match")):
		game.start(house, [Match.PERSON] + chosen)
	pad = Pad.new()
	pad.from_dict(s.get("pad"))
	on_pad = s.get("on_pad") == true and not pad.seats.is_empty()
	mask = Match.whole(s.get("mask"), 0, 63) if is_live() else 0
	if mask >= 1 << game.dice.size():
		mask = 0
	hint_mask = 0
	lost_dice = []
	note = ""


## Takes over a backup text; false, with nothing changed, when it is none.
func restore(text: String) -> bool:
	var s := Records.from_backup(text)
	if s.is_empty():
		return false
	clock.stop()
	var tongue := lang
	_adopt(s)
	motion.reduced_motion = reduced_motion
	if lang != tongue:
		set_language(lang)
		relocalize()
	persist()
	render()
	_arm()
	return true


# ── who and what ────────────────────────────────────────────────────────────
## The player's dice are on the table and can be tapped.
func is_live() -> bool:
	return not game.over() and not game.is_computer() and not game.dice.is_empty()


func people_here() -> int:
	return game.brains.count(Match.PERSON)


func name_of(i: int) -> String:
	if game.is_computer(i):
		return P.NAMES[game.brains[i]]
	if people_here() == 1:
		return I18n.t("You")
	return I18n.t("Player %d") % (game.brains.slice(0, i + 1).count(Match.PERSON))


func names() -> Array:
	return range(game.seats.size()).map(name_of)


func started() -> bool:
	return not game.over() and (not game.log.is_empty() or game.roll_no > 0
		or game.seats.any(func(s: Dictionary) -> bool: return s["turns"] > 0 or s["score"] > 0))


# ── a match ─────────────────────────────────────────────────────────────────
func new_match() -> void:
	clock.stop()
	game = Match.new()
	game.start(house, [Match.PERSON] + chosen)
	_cleared()


## The finished match once more; the player has the dice of `chair`.
func swap_dice(chair: int) -> void:
	clock.stop()
	game.start_swapped(chair)
	_cleared()


func _cleared() -> void:
	on_pad = false
	mask = 0
	hint_mask = 0
	lost_dice = []
	note = ""
	sheets.close_all()
	persist()
	render()
	_arm()


func main_key() -> void:
	if on_pad:
		pad_bank()
	elif game.over():
		sheets.open_result()
	elif game.is_computer():
		skip_computers()
	elif game.dice.is_empty():
		roll()
	else:
		keep(false)


func side_key() -> void:
	if on_pad:
		pad_farkle()
	elif is_live():
		keep(true)
	elif game.can_bank(game.points) and not game.is_computer():
		_end_turn(false)


func roll() -> void:
	if game.over() or game.is_computer() or not game.dice.is_empty():
		return
	_teach(0)
	_throw()


func _throw() -> void:
	mask = 0
	hint_mask = 0
	note = ""
	lost_dice = []
	var n := game.left
	var fine := game.roll()
	if not game.replay:
		records.count_roll(not game.is_computer(), game.dice, game.house, not fine)
	show_roll = true
	if fine:
		persist()
		render()
	else:
		_farkled(n)


func _farkled(n: int) -> void:
	lost_dice = game.dice.duplicate()
	var said := {"n": n, "times": roundi(R.bust_probability(n, game.house) * 100.0), "points": P.fmt(game.points)}
	var words := ""
	if n == 1:
		words = I18n.t("No score. One die misses {times} times in 100. {points} lost.") if game.points > 0 else I18n.t("No score. One die misses {times} times in 100.")
	else:
		words = I18n.t("No score. {n} dice miss {times} times in 100. {points} lost.") if game.points > 0 else I18n.t("No score. {n} dice miss {times} times in 100.")
	_end_turn(true, words.format(said))
	motion.shake(screen.felt, 5.0)


func pick(i: int) -> void:
	if not is_live() or i >= game.dice.size():
		return
	mask ^= 1 << i
	hint_mask = 0
	note = ""
	if R.score(R.subset(game.dice, mask), game.house) > 0:
		_teach(1)
	persist()
	render()


func keep(then_bank: bool) -> void:
	if not is_live():
		return
	var faces := R.subset(game.dice, mask)
	if game.keep(mask, then_bank) == 0:
		return
	_teach(2)
	mask = 0
	hint_mask = 0
	if then_bank:
		_end_turn(false)
		return
	_throw()
	if game.left == 6 and not game.dice.is_empty() and faces.size() > 0:
		note = I18n.t("All six scored. Six new dice.")
		screen.readout.text = note
		motion.sweep(screen.visible_dice())


func show_hint() -> void:
	if on_pad or not is_live():
		return
	if hint_mask != 0:
		# A second press takes the dice the hint is pointing at.
		mask = hint_mask
		hint_mask = 0
		persist()
		render()
		return
	var top: Dictionary = game.odds().choices(game.dice, game.points)[0]
	mask = 0
	hint_mask = top["mask"]
	note = Words.hint(game, top)
	render()


func _end_turn(farkled: bool, said: String = "") -> void:
	var who := game.seat
	var before: int = game.seats[who]["score"]
	var mine := who == 0
	var gain := 0 if farkled else game.points
	var entry: Array = game.farkle() if farkled else game.bank()
	passed_at = Time.get_ticks_msec()
	mask = 0
	hint_mask = 0
	if mine and not game.replay and gain > records.best_turn:
		records.best_turn = gain
	note = said
	if not farkled:
		note = I18n.t("{name}: {points} banked.").format({"name": name_of(who), "points": P.fmt(gain)})
	if entry[2] > 0:
		note = I18n.t("Third farkle in a row: {points} lost.").format({"points": P.fmt(entry[2])})
	if game.over():
		_finished()
	elif game.is_final():
		note = I18n.t("{name} reached {points}. One last turn for the others.").format({"name": name_of(game.final_from), "points": P.fmt(game.seats[game.final_from]["score"])}) \
			if who == game.final_from else note
	persist()
	render()
	screen.count_up(who, before, game.seats[who]["score"])
	_arm()


func _finished() -> void:
	var won := game.winner == 0
	if not game.replay:
		records.games += 1
		if people_here() == 1:
			if won:
				for b in game.brains.slice(1):
					records.wins[b] += 1
				if records.fewest_turns == 0 or game.seats[0]["turns"] < records.fewest_turns:
					records.fewest_turns = game.seats[0]["turns"]
			var other := 0
			for s in game.seats.slice(1):
				other = maxi(other, s["score"])
			records.history.push_front([won, game.seats[0]["score"], other, game.seats[0]["turns"]])
			records.history = records.history.slice(0, 5)
	note = I18n.t("You win.") if won and people_here() == 1 else I18n.t("%s wins.") % name_of(game.winner)
	review.record_completion(review.completions() + 1)
	_ceremony.call_deferred()


func _ceremony() -> void:
	if not game.over() or not is_inside_tree():
		return
	motion.celebrate(fx_layer, screen.sheet.get_global_rect().get_center(), [P.BRASS, P.IVORY, P.RED, P.FELT.lightened(0.3)])
	await get_tree().create_timer(0.05 if reduced_motion else 1.0).timeout
	if not is_instance_valid(self) or not game.over() or on_pad or sheets.is_open():
		return
	sheets.open_result()
	await get_tree().create_timer(REST_S).timeout
	if is_instance_valid(self):
		review.maybe_request_review(RELEASE, game.over() and sheets.page == "result")


func _teach(step: int) -> void:
	if coach == step:
		coach += 1


# ── computers ───────────────────────────────────────────────────────────────
func _arm() -> void:
	if not game.over() and game.is_computer() and not on_pad and clock.is_stopped():
		clock.start(0.05 if reduced_motion else (1.5 if not lost_dice.is_empty() else 0.9))


## One visible step: roll, or set aside and go on or bank.
func _computer_step() -> void:
	if game.over() or not game.is_computer() or on_pad:
		return
	if sheets.is_open():
		clock.start(0.3)
		return
	_computer_move()
	if not game.over() and game.is_computer() and clock.is_stopped():
		clock.start(0.05 if reduced_motion else STEP_S)


func _computer_move() -> void:
	if game.dice.is_empty():
		_throw()
		return
	var d := game.decide()
	var gained := game.keep(d["mask"], d["bank"])
	if d["bank"]:
		_end_turn(false)
	else:
		note = I18n.t("{name} keeps {points}.").format({"name": name_of(game.seat), "points": P.fmt(gained)})
		persist()
		render()


## All computers finish their turns at once.
func skip_computers() -> void:
	clock.stop()
	for guard in 2000:
		if game.over() or not game.is_computer():
			break
		_computer_move()
		clock.stop()
	show_roll = false
	render()


# ── the score pad ───────────────────────────────────────────────────────────
func show_pad(yes: bool) -> void:
	note = ""
	if yes and pad.seats.is_empty():
		sheets.open_people()
		return
	on_pad = yes
	if yes:
		clock.stop()
	persist()
	render()
	_arm()


func start_pad(people: Array) -> void:
	pad = Pad.new()
	pad.start(house, people)
	note = ""
	on_pad = true
	clock.stop()
	sheets.close_all()
	persist()
	render()


func pad_add(face: int) -> void:
	pad.add(face)
	_pad_changed()


func pad_type(points: int) -> void:
	pad.type_points(points)
	_pad_changed()


func pad_roll_on() -> void:
	pad.roll_on()
	_pad_changed()


func pad_undo() -> void:
	if pad.take_back():
		_pad_changed()


func pad_bank() -> void:
	if pad.over():
		sheets.open_people()
		return
	var who := pad.seat
	var before: int = pad.seats[who]["score"]
	if pad.bank():
		_pad_changed()
		screen.count_up(who, before, pad.seats[who]["score"])


func pad_farkle() -> void:
	pad.farkle()
	_pad_changed()


func _pad_changed() -> void:
	note = ""
	persist()
	render()


# ── settings ────────────────────────────────────────────────────────────────
func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	persist()


func replay_tips() -> void:
	coach = 0
	sheets.close_all()
	show_pad(false)


func render() -> void:
	if screen != null:
		screen.render()


## Height the page needs, for the tests: what does not fit has to be scrolled.
func page_height() -> float:
	return screen.box.get_combined_minimum_size().y


## Screenshot and test states (tools/qa_shot.gd, tests); see qa.gd.
func qa_mode(mode: String) -> void:
	load("res://scripts/qa.gd").show(self, mode)
