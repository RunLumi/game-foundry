extends RefCounted
## One Mexican Train game: your turn, the computers' turns, undo, hints, totals and the save.
## Rules live in train_rules.gd, the computers in train_ai.gd, the picture in train_board.gd.
## main.gd owns the page around it (title, status line, buttons, sheets).

const T = preload("res://scripts/train_rules.gd")
const AI = preload("res://scripts/train_ai.gd")
const TrainBoard = preload("res://scripts/train_board.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const I18n = preload("res://scripts/i18n.gd")

const NAMES := ["", "Ada", "Ben", "Cora"]
const COACH := ["Start your train: match the hub, %d.", "A flag means you may play there too.", "Nothing fits? Draw one tile, then pass."]
const UNDO_LIMIT := 30
const TICK := 0.75

var host = null
var board: TrainBoard = null
var st: Dictionary = {}
var totals: Array = []
var players := 3
var length := 5
var seed_no := 1
var sorted := false
var plan: Array = []
var sel := -1
var hint_tile := -1
var hint_train := -1
var hint_kind := ""
var why := ""
var note := ""
var warn := ""
var recent: Array = []
var coach := 0
var busy := false
var undo_stack: Array = []
var _run := 0
var _plan_for := ""
var _look: Dictionary = {}


func _init(h) -> void:
	host = h


func look() -> Dictionary:
	if _look.is_empty():
		_look = host.look.duplicate()
		_look["nine"] = true
	return _look


func player_name(i: int) -> String:
	return I18n.t("You") if i == 0 else NAMES[i]


func round_no() -> int:
	return int(st["round"])


func last_round() -> bool:
	return round_no() >= length


# ── persistence ─────────────────────────────────────────────────────────────
func to_dict() -> Dictionary:
	return {"state": st, "undo": undo_stack, "totals": totals, "players": players, "length": length,
		"seed": seed_no, "sorted": sorted, "coach": coach}


## Takes what is sound from a save; anything damaged starts a fresh game when it is opened.
func restore(v: Variant) -> void:
	if not v is Dictionary:
		return
	players = SaveFile.int_or(v.get("players"), 2, 4, 3)
	length = 10 if SaveFile.int_or(v.get("length"), 5, 10, 5) == 10 else 5
	seed_no = SaveFile.int_or(v.get("seed"), 1, 999999, 1)
	sorted = v.get("sorted") == true
	coach = SaveFile.int_or(v.get("coach"), 0, COACH.size(), 0)
	if not T.valid(v.get("state")):
		return
	var s := T.normalised(v["state"])
	var tot: Variant = v.get("totals")
	if not tot is Array or (tot as Array).size() != int(s["players"]) or int(s["round"]) > length:
		return
	st = s
	players = int(s["players"])
	totals = (tot as Array).map(func(x: Variant) -> int: return SaveFile.int_or(x, 0, 9999, 0))
	undo_stack = []
	var hist: Variant = v.get("undo")
	if hist is Array and st["turn"] == 0 and st["phase"] == "play":
		for h in (hist as Array).slice(-UNDO_LIMIT):
			if T.valid(h) and int(h["players"]) == players and int(h["round"]) == round_no():
				undo_stack.append(T.normalised(h))


# ── flow ────────────────────────────────────────────────────────────────────
## Shows the game: the round in progress, or a new game the first time.
func open() -> void:
	if st.is_empty():
		new_game()
		return
	_clear()
	host.persist()
	host.render()
	_continue()


## Stops the computers' clock while another game is on the screen.
func leave() -> void:
	_run += 1
	busy = false


func new_game() -> void:
	seed_no = seed_no % 999999 + 1 if not st.is_empty() else seed_no
	totals = range(players).map(func(_i: int) -> int: return 0)
	_start(1)


func next_round() -> void:
	if last_round():
		new_game()
	else:
		_start(round_no() + 1)


func _start(r: int) -> void:
	host.sheets.close_sheets()
	st = T.deal(seed_no, r, players)
	undo_stack.clear()
	recent = []
	note = ""
	why = ""
	_clear()
	host.persist()
	host.render()
	_continue()


func _clear() -> void:
	sel = -1
	hint_tile = -1
	hint_train = -1
	hint_kind = ""
	warn = ""


func my_turn() -> bool:
	return not busy and not st.is_empty() and st["phase"] == "play" and st["turn"] == 0


func playable() -> Array:
	var out: Array = []
	if my_turn():
		for p in T.legal_plays(st, 0):
			if not p["tile"] in out:
				out.append(p["tile"])
	return out


func can_draw_now() -> bool:
	return my_turn() and T.can_draw(st, 0)


func can_pass_now() -> bool:
	return my_turn() and T.can_pass(st, 0)


func can_undo() -> bool:
	return my_turn() and not undo_stack.is_empty()


func selected_trains() -> Array:
	return T.trains_for(st, 0, sel) if sel >= 0 and my_turn() else []


## Your tiles in the order they are shown: by number, or your longest train first.
func hand_order() -> Array:
	var hand: Array = (st["hands"][0] as Array).duplicate()
	hand.sort()
	plan = []
	if not sorted:
		return hand
	var k := JSON.stringify([hand, T.end_of(st, 0)])
	if k != _plan_for:
		_plan_for = k
		set_meta("plan", AI.longest(hand, T.end_of(st, 0)))
	plan = get_meta("plan")
	return plan + hand.filter(func(t: int) -> bool: return not t in plan)


func toggle_sort() -> void:
	sorted = not sorted
	Feedback.play("tap", host)
	host.persist()
	host.render()


func _refuse(message: String, t: int = -1) -> void:
	warn = message
	Feedback.play("error", host)
	host.render()
	if t >= 0:
		host.motion.shake(board.tile(t))


func tap_tile(t: int) -> void:
	if st["phase"] != "play" or not t in st["hands"][0]:
		return
	hint_tile = -1
	hint_train = -1
	hint_kind = ""
	if not my_turn():
		_refuse(I18n.t("Wait for your turn."), t)
		return
	var trains := T.trains_for(st, 0, t)
	if trains.is_empty():
		sel = -1
		_refuse(_why_not(), t)
		return
	if trains.size() == 1:
		_play(t, trains[0])
		return
	sel = -1 if sel == t else t
	warn = ""
	Feedback.play("tap", host)
	host.render()
	if sel >= 0:
		host.motion.pop(board.tile(t), 0.6)


func _why_not() -> String:
	if T.can_draw(st, 0):
		return I18n.t("Nothing fits. Draw a tile.")
	if T.can_pass(st, 0):
		return I18n.t("Nothing fits. Pass.")
	if int(st["must"]) >= 0:
		return I18n.t("Cover the double first: it needs a %d.") % T.end_of(st, st["must"])
	return I18n.t("That tile fits no train you may use.")


func tap_train(i: int) -> void:
	if i in selected_trains():
		_play(sel, i)


func _keep() -> void:
	undo_stack.append(T.copy(st))
	while undo_stack.size() > UNDO_LIMIT:
		undo_stack.pop_front()


func _play(t: int, train: int) -> void:
	_keep()
	var from := board.from_of(0, t)
	st = T.play(st, 0, t, train)
	recent = [t]
	_clear()
	note = ""
	coach = mini(coach + 1, COACH.size())
	Feedback.play("place", host)
	host.persist()
	host.render()
	board.fly(t, train, from)
	_continue()


func tap_boneyard() -> void:
	if not can_draw_now():
		if st["phase"] == "play":
			_refuse(I18n.t("Wait for your turn.") if not my_turn() else (I18n.t("Nothing fits. Pass.") if can_pass_now() else I18n.t("You have a tile to play.")))
		return
	_keep()
	var before: Array = st["hands"][0]
	st = T.draw(st, 0)
	for t in st["hands"][0]:
		if not t in before:
			board.spawn[t] = board.yard.position
	_clear()
	note = ""
	coach = COACH.size()
	Feedback.play("place", host)
	host.persist()
	host.render()


func pass_turn() -> void:
	if not can_pass_now():
		return
	_keep()
	st = T.pass_turn(st, 0)
	recent = []
	_clear()
	note = I18n.t("You passed: your train is open now.")
	Feedback.play("tap", host)
	host.persist()
	host.render()
	_continue()


func undo() -> void:
	if not can_undo():
		return
	st = undo_stack.pop_back()
	recent = []
	note = ""
	_clear()
	Feedback.play("tap", host)
	host.persist()
	host.render()


func on_key() -> void:
	if st["phase"] == "over":
		next_round()
	elif can_draw_now():
		tap_boneyard()
	elif can_pass_now():
		pass_turn()


func hint() -> void:
	if not my_turn():
		return
	var h := AI.hint(st, 0)
	_clear()
	hint_kind = h["kind"]
	hint_tile = h.get("tile", -1)
	hint_train = h.get("train", -1)
	why = h["why"]
	Feedback.play("tap", host)
	host.render()


# ── the computers ───────────────────────────────────────────────────────────
## Goes on after any step: ends the round, or lets the next computer take one step.
func _continue() -> void:
	_run += 1
	if st["phase"] == "over":
		busy = false
		_end_round()
		return
	busy = st["turn"] != 0
	if not busy:
		host.persist()
		host.render()
		return
	if host.instant or not host.is_inside_tree():
		while st["phase"] == "play" and st["turn"] != 0:
			_computer_step()
		_continue()
		return
	host.render()
	var wait := 0.25 if host.reduced_motion else TICK
	host.get_tree().create_timer(wait).timeout.connect(_tick.bind(_run))


func _tick(run: int) -> void:
	if run != _run or not is_instance_valid(host) or not host.is_inside_tree() or st["phase"] != "play" or st["turn"] == 0:
		return
	_computer_step()
	Feedback.play("place", host)
	host.render()
	_continue()


## One visible step of a computer: draw, pass, or lay one tile.
func _computer_step() -> void:
	warn = ""  # "Wait for your turn." has been read by now
	var who: int = st["turn"]
	if T.can_draw(st, who):
		st = T.draw(st, who)
		note = I18n.t("%s drew a tile.") % NAMES[who]
	elif T.can_pass(st, who):
		st = T.pass_turn(st, who)
		note = I18n.t("%s passed: that train is open now.") % NAMES[who]
	else:
		var p := AI.choose(st, who, host.opp_level)
		var from := board.from_of(who, -1)
		st = T.play(st, who, p["tile"], p["train"])
		recent = recent + [p["tile"]]
		note = I18n.t("%s played %s.") % [NAMES[who], T.name_of(p["tile"])]
		if not host.instant:
			host.render()
			board.fly(p["tile"], p["train"], from)


func _end_round() -> void:
	undo_stack.clear()
	if not st["result"].get("counted", false):
		st["result"]["counted"] = true
		totals = T.add_totals(totals, st["result"])
		host.count_round(int(st["result"]["winner"]) == 0, last_round(), 0 in T.leaders(totals))
	host.persist()
	host.render()
	host.sheets.show_train_end.call_deferred()


# ── what the page shows ─────────────────────────────────────────────────────
func subtitle() -> String:
	return I18n.t("Round %d of %d · hub %d") % [round_no(), length, st["hub"]]


func status_text() -> String:
	if st["phase"] == "over":
		return I18n.t("Round over.")
	if busy:
		return note if note != "" else I18n.t("Computer is thinking.")
	if warn != "":
		return warn
	if sel >= 0:
		return I18n.t("Tap a lit train.")
	if can_draw_now():
		return I18n.t("No match. Draw a tile.")
	if can_pass_now():
		return I18n.t("No tile fits. Pass.")
	if int(st["must"]) >= 0:
		return I18n.t("Cover the double: play a %d.") % T.end_of(st, st["must"])
	if hint_tile >= 0:
		return I18n.t("Try the lit tile.")
	if coach < COACH.size():
		var line := I18n.t(COACH[coach])
		return line % st["hub"] if "%d" in line else line
	if note != "":
		return note
	return I18n.t("Your turn: play a raised tile.")
