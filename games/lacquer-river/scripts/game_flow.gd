extends RefCounted
## Playing a game: taps (select, targets, move, put down), undo, hints and the computer's turns. Crossings are checked in
## position_play.gd; the board draws what main.gd shows. host is main.gd.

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
	return keep_for(R.new_game(int(host.data["head"])), host.st["log"], bool(host.data["two"]), host.me)


func _at(p: int) -> int:
	return int(host.st["board"][p]) if p >= 0 and p < R.POINTS else 0


## A piece of the side to move: the only pieces a tap can lift.
func _mine(v: int) -> bool:
	return v != 0 and R.side_of(v) == int(host.st["turn"])


## A tap on a point: put down, move to a target, lift one of the mover's pieces, or say why not.
func tap(p: int) -> void:
	if host.sel >= 0 and p == host.sel:
		put_down()
		return
	if host.sel >= 0 and p in host.targets:
		commit(host.sel, p)
		return
	var v := _at(p)
	if _mine(v):
		select(p)
		return
	if host.sel >= 0:
		host.refuse(Words.refusal(R.why_not(host.st, host.sel, p)))
	else:
		host.refuse(Words.refusal("empty" if v == 0 else "theirs"))


func select(p: int) -> void:
	host.sel = p
	host.targets = R.targets(host.st, p)
	_keep_hint(p)
	if host.targets.is_empty():
		host.warn = Words.refusal("nowhere")
	else:
		Feedback.play("tap", host)
	host.render()


## Lifting the piece the hint points at keeps the hint on the board, so its target is not lost.
func _keep_hint(p: int) -> void:
	var m: int = host.hint_m
	var h: Dictionary = host.hint_h
	var why: String = host.hint_why
	host.clear_words()
	if m >= 0 and R.from_of(m) == p:
		host.hint_m = m
		host.hint_h = h
		host.hint_why = why


func put_down() -> void:
	host.sel = -1
	host.targets = []
	host.clear_words()
	host.render()


## Plays a move, checked by the rules, and by the crossing when one is open.
func commit(from: int, to: int) -> void:
	if host.in_position():
		host.pos_play.commit(from, to)
		return
	var m := R.move(from, to)
	var st: Dictionary = host.st
	var next: Dictionary = R.play(st, m)
	if next == st:
		host.refuse(Words.refusal(R.why_not(st, from, to)))
		return
	host.show_move(m, st, next)
	host.after_change()


## Takes back to the last position where it is your move. The computer's reply goes with your move.
func undo() -> void:
	if not host.can_undo():
		return
	var keep := undo_keeps()
	var log: Array = (host.st["log"] as Array).slice(0, keep)
	host.new_epoch()
	var rebuilt: Dictionary = R.replay(int(host.data["head"]), log) if not log.is_empty() else {}
	if rebuilt.is_empty():
		rebuilt = R.new_game(int(host.data["head"]))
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
	var took_kind := Words.kind(R.type_of(took)) if took != 0 else ""
	host.show_move(m, st, next)
	host.note = Words.computer_note(host.opponent(), took_kind)
	host.busy = "show"
	host.persist()
	if host.over():
		host.ending.finish_game()
	host.render()
	if host.instant:
		played(mine)
	else:
		host.get_tree().create_timer(PLAYBACK_S).timeout.connect(played.bind(mine))


## The move has been shown: the next tap is taken.
func played(mine: int) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	host.busy = ""
	host.render()
