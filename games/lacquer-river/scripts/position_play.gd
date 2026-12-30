extends RefCounted
## Crossings, small endings on the full board: every move of yours must give check. A wrong check is played, then
## answered on the board by the reply that defeats it, and one sentence says how. Undo takes both
## back. The crossings and their answers are in problems.gd; host is main.gd.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const GameFlow = preload("res://scripts/game_flow.gd")

var host = null


func _init(h) -> void:
	host = h


## Opens crossing i and shows it, with its own saved log.
func open(i: int) -> void:
	host.new_epoch()
	host.data["mode"] = "position"
	host.data["pos"] = i
	host.data["pos_log"] = []
	host.pos_index = i
	host.position_solved = false
	host.st = Problems.start(i)
	host.clear_marks()
	host.persist()
	host.render()


## The state of crossing i, rebuilt from its log. Falls back to the start if the log fails.
static func state_of(i: int, log: Array) -> Dictionary:
	var st: Dictionary = Problems.replay(i, log) if not log.is_empty() else {}
	return st if not st.is_empty() else Problems.start(i)


## "play", "solved" or "failed": where the open crossing stands.
func state() -> String:
	return Problems.status(host.pos_index, host.st)


## The very first crossing shows its move from the start: there are two rooks, and one is the answer.
func coach() -> void:
	if host.in_position() and host.pos_index == 0 and host.hint_m < 0 and not 0 in host.data["solved"] and (host.st["log"] as Array).is_empty():
		host.hint_m = Problems.hint(0, host.st)


## A move of yours in crossing i: it must give check, and the crossing answers it.
func commit(from: int, to: int) -> void:
	var i: int = host.pos_index
	var st: Dictionary = host.st
	var status := Problems.status(i, st)
	if status != "play":
		host.refuse(I18n.t("Solved. Next, or look at the board.") if status == "solved" else I18n.t("This line is over. Undo takes it back."))
		return
	var m := R.move(from, to)
	var next: Dictionary = R.play(st, m)
	if next == st:
		host.refuse(Words.refusal(R.why_not(st, from, to)))
		return
	if not R.in_check(next["board"], int(next["turn"])):
		host.refuse(I18n.t("Here every move must give check."))
		return
	var works := Problems.works(i, st, m)
	host.show_move(m, st, next)
	if Problems.status(i, host.st) == "solved":
		_solved()
		return
	_reply(i, works)


## The reply is played on the board. A wrong check gets the sentence that says how it is defeated.
func _reply(i: int, works: bool) -> void:
	var before: Dictionary = host.st
	var reply := Problems.answer(i, before)
	var after: Dictionary = R.play(before, reply)
	if after == before:
		host.warn = I18n.t("No reply here. Undo takes it back.")
		host.persist()
		host.render()
		return
	var why := "" if works else str(Problems.why_failed(i, before, reply))
	host.show_move(reply, before, after)
	if Problems.status(i, host.st) == "solved":
		_solved()
		return
	if not works:
		host.note = Words.why_failed(why)
	host.persist()
	host.render()


func _solved() -> void:
	var i: int = host.pos_index
	var solved: Array = host.data["solved"]
	if not i in solved:
		solved.append(i)
		solved.sort()
	host.data["solved"] = solved
	host.position_solved = true
	host.clear_marks()
	host.note = I18n.t("Checkmate. Each cross shows a point he cannot reach.")
	host.persist()
	host.ending.draw(R.mate_reasons(host.st), Callable())
	host.render()
	Feedback.play("solve", host)
	host.celebrate()


## Takes back the last move of yours and the reply after it.
func undo() -> void:
	var i: int = host.pos_index
	var log: Array = host.st["log"]
	var keep := GameFlow.keep_for(Problems.start(i), log, false, 0)
	if keep < 0:
		return
	var kept: Array = log.slice(0, keep)
	host.new_epoch()
	host.position_solved = false
	host.st = state_of(i, kept)
	host.data["pos_log"] = kept
	host.clear_marks()
	host.persist()
	host.render()


## The move that works here, shown on the board; its explanation is in the hint sentence.
func hint() -> void:
	var i: int = host.pos_index
	if Problems.status(i, host.st) != "play":
		host.refuse(I18n.t("This line is over. Undo takes it back."))
		return
	var m: int = Problems.hint(i, host.st)
	if m < 0:
		return
	host.clear_marks()
	host.hint_m = m
	host.hint_h = {"m": m, "kind": "crossing"}
	host.hint_why = Words.hint_why("crossing")
	host.render()


## The first crossing after `from` that is not solved yet, going round, or -1 when all are done.
func next_unsolved(from: int = -1) -> int:
	var total: int = Problems.count()
	for k in total:
		var i := (from + 1 + k) % total
		if not i in host.data["solved"]:
			return i
	return -1


## Whether Undo has anything to take back in the open crossing.
func can_undo() -> bool:
	return GameFlow.keep_for(Problems.start(host.pos_index), host.st["log"], false, 0) >= 0
