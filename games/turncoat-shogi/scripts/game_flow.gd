extends RefCounted
## Playing a game: taps (select, targets, move, put down), pocket picks and drops, the turning
## chooser, undo, hints and the computer's turns. Knots are checked in position_play.gd; the
## board and pockets draw what main.gd shows. host is main.gd.

const R = preload("res://scripts/rules.gd")
const Computer = preload("res://scripts/computer.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

const PLAYBACK_S := 0.4  # how long the computer's move stays on the board before the next tap

var host = null
var computer = null  # Computer: the thread that thinks


func _init(h) -> void:
	host = h
	computer = Computer.new(h)


## The number of log entries Undo keeps: back to the last position where it is your move. -1 when
## there is nothing of yours to take back. Two players take back one move at a time.
static func keep_for(start: Dictionary, log: Array, two: bool, me: int) -> int:
	for k in range(log.size() - 1, -1, -1):
		if two or (int(start["turn"]) + k) % 2 == me:  # the sides move in turn
			return k
	return -1


func undo_keeps() -> int:
	return keep_for(R.new_game(_n(), int(host.data["head"])), host.st["log"], bool(host.data["two"]), host.me)


func _n() -> int:
	return 5 if bool(host.data["small"]) else 9


func _at(p: int) -> int:
	var n: int = host.st["n"]
	return int(host.st["board"][p]) if p >= 0 and p < n * n else 0


## A piece of the side to move: the only pieces a tap can lift.
func _mine(v: int) -> bool:
	return v != 0 and ((v >> 4) & 1) == int(host.st["turn"])


## A tap on a square: put down, move to a target, lift one of the mover's pieces, or say why not.
func tap(p: int) -> void:
	if host.sel >= 0 and p == host.sel:
		put_down()
		return
	if host.sel >= 0 and p in host.targets:
		move_or_ask(host.sel, p)
		return
	var v := _at(p)
	if _mine(v):
		select(p)
		return
	if host.sel >= 0:
		host.refuse(Words.refusal(R.why_not(host.st, host.sel, p)))
	else:
		host.refuse(Words.refusal("empty" if v == 0 else "theirs"))


## A pocket piece picked: its drop squares are shown, or tapping it again puts it back.
func pick(t: int) -> void:
	if host.sel == R.DROP_BASE + t:
		put_down()
		return
	host.sel = R.DROP_BASE + t
	host.targets = R.targets(host.st, host.sel)
	host.pending_turn = {}
	host.clear_words()
	if host.targets.is_empty():
		host.warn = Words.refusal("pocket")
	else:
		Feedback.play("tap", host)
	host.render()


func select(p: int) -> void:
	host.sel = p
	host.targets = R.targets(host.st, p)
	host.pending_turn = {}
	host.clear_words()
	if host.targets.is_empty():
		host.warn = Words.refusal("nowhere")
	else:
		Feedback.play("tap", host)
	host.render()


func put_down() -> void:
	host.sel = -1
	host.targets = []
	host.pending_turn = {}
	host.clear_words()
	host.render()


## A move to a target. Where turning over is a choice, the chooser opens first.
func move_or_ask(from: int, to: int) -> void:
	var choice := R.turn_choice(host.st, from, to)
	if choice == "may":
		host.pending_turn = {"from": from, "to": to}
		host.render()
		return
	commit(from, to, choice == "must")


## Plays a move (checked by the rules, and by the knot in a position). `from` 81+type is a drop.
func commit(from: int, to: int, turn_over: bool) -> void:
	if host.in_position():
		host.pos_play.commit(from, to, turn_over)
		return
	var m := move_of(from, to, turn_over)
	var st: Dictionary = host.st
	var next: Dictionary = R.play(st, m)
	if next == st:
		host.refuse(Words.refusal(R.why_not(st, from, to)))
		return
	host.show_move(m, st, next)
	host.after_change()


## The move number of a move or a drop.
static func move_of(from: int, to: int, turn_over: bool) -> int:
	if from >= R.DROP_BASE:
		return R.drop(from - R.DROP_BASE, to)
	return R.move(from, to, turn_over)


## The chooser's answer: turn the piece over, or keep it as it is.
func choose_turn(turn_over: bool) -> void:
	var pt: Dictionary = host.pending_turn
	if pt.is_empty():
		return
	host.pending_turn = {}
	commit(int(pt["from"]), int(pt["to"]), turn_over)


## Takes back to the last position where it is your move. The computer's reply goes with your move.
func undo() -> void:
	if not host.can_undo():
		return
	var keep := undo_keeps()
	var log: Array = (host.st["log"] as Array).slice(0, keep)
	host.new_epoch()
	var rebuilt: Dictionary = R.replay(_n(), int(host.data["head"]), log) if not log.is_empty() else {}
	if rebuilt.is_empty():
		rebuilt = R.new_game(_n(), int(host.data["head"]))
	host.st = rebuilt
	host.data["log"] = log.duplicate()
	host.clear_marks()
	host.persist()
	host.render()
	if host.computers_turn():
		start_computer()


func hint() -> void:
	if not host.my_turn():
		return
	host.clear_marks()
	host.busy = "hint"
	host.render()
	computer.start_hint(host.epoch, host.st.duplicate(true), hinted)


## The hint has been worked out, off the main thread. It shows the move on the board first.
func hinted(mine: int, h: Dictionary) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	host.busy = ""
	if int(h.get("m", -1)) < 0:
		host.note = I18n.t("There is no move to suggest.")
	else:
		host.hint_m = int(h["m"])
		host.hint_h = h
		host.hint_why = Words.hint_why(str(h.get("kind", "")), not host.checkers.is_empty())
	host.render()


## The computer's turn: chosen on a thread, shown when it arrives.
func start_computer() -> void:
	host.busy = "think"
	host.render()
	var rng := Computer.rng_for(int(host.data["game_no"]), host.st["log"])
	computer.start(host.epoch, host.st.duplicate(true), str(host.data["level"]), rng)


## The thread's answer. Dropped if the game was replaced meanwhile.
func answered(mine: int, m: int) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	var st: Dictionary = host.st
	var next: Dictionary = R.play(st, m) if host.computers_turn() else st
	if next == st:
		host.busy = ""
		host.render()
		return
	var to := R.to_of(m)
	var took := int(st["board"][to])
	var took_kind := Words.kind(_base(took)) if took != 0 else ""
	host.show_move(m, st, next)
	host.note = Words.computer_note(host.opponent(), took_kind, R.turns(m))
	host.busy = "show"
	host.persist()
	if host.over():
		host.ending.finish_game()
	host.render()
	if host.instant:
		played(mine)
	else:
		host.get_tree().create_timer(PLAYBACK_S).timeout.connect(played.bind(mine))


## The base type of a piece value (a turned piece is its unturned type).
static func _base(v: int) -> int:
	var raw := v & 15
	return raw - 8 if raw >= 9 else raw


## The move has been shown: the next tap is taken.
func played(mine: int) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	host.busy = ""
	host.render()
