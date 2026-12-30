extends RefCounted
## How a game or a crossing ends on the board: the game is recorded once, the mate lines are drawn over
## 1.2 s (a tap skips them), and the result sheet comes 0.6 s after. host is main.gd.

const R = preload("res://scripts/rules.gd")

const REASON_S := 1.2  # the mate lines are drawn over this long (at once when instant or reduced)
const RESULT_S := 0.6  # the result sheet comes this long after the lines

var host = null
var tween: Tween = null
var then := Callable()  # runs once the lines are drawn, or skipped
var shown := -1  # the epoch whose result has been shown, so that it does not come twice


func _init(h) -> void:
	host = h


## The game is over: counted once, the mate lines drawn, then the result sheet.
func finish_game() -> void:
	if bool(host.data["recorded"]):
		return
	host.data["recorded"] = true
	host.data["finished"] = int(host.data["finished"]) + 1
	if host.data["two"]:
		host.data["two_played"] = int(host.data["two_played"]) + 1
	else:
		_count(str(host.data["level"]), int(host.st["winner"]))
	host.review.record_completion(int(host.data["finished"]))
	host.clear_marks()
	host.persist()
	var lines: Array = R.mate_reasons(host.st) if str(host.st["over"]) == "mate" else []
	draw(lines, Callable(self, "_after_end").bind(host.epoch))
	host.render()


func _count(level: String, winner_side: int) -> void:
	var recs: Dictionary = (host.data["records"] as Dictionary).duplicate(true)
	var r: Dictionary = recs.get(level, {"played": 0, "won": 0, "drawn": 0}).duplicate()
	r["played"] = int(r["played"]) + 1
	if winner_side == -1:
		r["drawn"] = int(r["drawn"]) + 1
	elif winner_side == host.me:
		r["won"] = int(r["won"]) + 1
	recs[level] = r
	host.data["records"] = recs


## Draws the mate lines over the board, then runs `after`. Instant or reduced motion: at once.
func draw(lines: Array, after: Callable) -> void:
	kill()
	host.reasons = lines
	then = after
	if lines.is_empty() or host.instant or host.motion.reduced_motion:
		host.reasons_t = 1.0
		_drawn()
		return
	host.reasons_t = 0.0
	tween = host.create_tween()
	tween.tween_method(_draw_to, 0.0, 1.0, REASON_S)
	tween.finished.connect(_drawn)


func _draw_to(t: float) -> void:
	host.reasons_t = t
	host.board.queue_redraw()


func running() -> bool:
	return tween != null and tween.is_valid()


## A tap: the lines are drawn at once, and the result sheet still comes on its own time.
func skip() -> void:
	var cb := then
	kill()
	_draw_to(1.0)
	if cb.is_valid():
		cb.call()


func kill() -> void:
	if tween != null and tween.is_valid():
		tween.kill()
	tween = null
	then = Callable()


func _drawn() -> void:
	var cb := then
	then = Callable()
	if cb.is_valid():
		cb.call()


func _after_end(mine: int) -> void:
	if mine != host.epoch or not host.is_inside_tree():
		return
	if host.instant or host.motion.reduced_motion:
		_show(mine)
	else:
		host.get_tree().create_timer(RESULT_S).timeout.connect(_show.bind(mine))


func _show(mine: int) -> void:
	if mine != host.epoch or shown == mine or not host.is_inside_tree():
		return
	host.result_waiting = host.sheet_layer.get_child_count() > 0
	if not host.result_waiting:
		host.sheets.show_result()
