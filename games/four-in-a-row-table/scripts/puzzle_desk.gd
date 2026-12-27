extends RefCounted
## The puzzle table: which puzzle is open, which are solved, and the ordinary game that waits on
## the shelf meanwhile. The rules of a puzzle are in puzzles.gd; the scene (host) shows it.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Puzzles = preload("res://scripts/puzzles.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Disc = preload("res://scripts/disc.gd")
const I18n = preload("res://scripts/i18n.gd")

var host = null
var n := 1
var solved := {}            # puzzle numbers solved
var paused: Array = []      # the open puzzle's moves while the table game is out
var shelf: Dictionary = {}  # the table game put aside while puzzles are open


func _init(h) -> void:
	host = h


func left() -> int:
	return Puzzles.left(n, host.st)


## The hint: a column that keeps the win, and why.
func advice() -> Dictionary:
	var col := Puzzles.best(host.st, left())
	var r := Puzzles.reason(host.st, col, left())
	return {"col": col, "why": I18n.t(AI.REASONS[r["key"]]) % r["args"]}


func put_table_aside(table_mode: String) -> void:
	shelf = {"number": host.st["number"], "moves": host.st["moves"], "undo": host.marks.duplicate(),
		"mode": "two" if table_mode == "two" else "cpu"}
	host.mode = "puzzle"


## Opens puzzle n; the one in progress goes on where it was (Undo leads back to its start).
## The table game waits on the shelf and comes back with leave().
func open(which: int) -> void:
	host.sheets.close_sheets()
	if host.mode == "puzzle":
		paused = host.st["moves"]
	var goes_on: Variant = paused if which == n and not solved.has(n) else null
	if host.mode != "puzzle":
		host._stop_thinking()
		put_table_aside(host.mode)
	show(which, goes_on)
	host.persist()
	host.board.sync(host.st, false)
	host.board.show_line(false)
	host.render()
	if host._computer_turn():
		host._ai_turn()


func show(which: int, played: Variant) -> void:
	host._stop_thinking()
	n = clampi(which, 1, Puzzles.count())
	host.st = Puzzles.start(n)
	host.marks.clear()
	var base: int = (host.st["moves"] as Array).size()
	if played is Array:
		var g := R.restore({"number": host.st["number"], "moves": played})
		if not g.is_empty() and g["moves"].size() > base and R.key(R.rewind(g, base)) == R.key(host.st) \
				and Puzzles.left(n, g) >= (0 if g["over"] else 1):
			host.st = g
			for i in range(base, g["moves"].size(), 2):
				host.marks.append(i)
	host._clear_marks()
	host.preview_col = 3
	host.why_text = ""
	host.note = ""
	host.said = ""


## Puts the table game back, just as it was left.
func leave() -> void:
	if host.mode != "puzzle":
		return
	host._stop_thinking()
	paused = host.st["moves"]
	host.mode = shelf["mode"]
	if not host._restore_table(shelf, shelf["undo"]):
		host.start_game(host.number)
	shelf = {}
	host._clear_marks()
	host.why_text = ""
	host.note = ""
	host.said = ""
	host.persist()
	host.board.sync(host.st, false)
	host.board.show_line(false)
	host.render()
	if host._computer_turn():
		host._ai_turn()


func next_unsolved() -> int:
	for i in Puzzles.count():
		var k := (n - 1 + i) % Puzzles.count() + 1
		if not solved.has(k):
			return k
	return n % Puzzles.count() + 1


func next() -> void:
	open(next_unsolved())


## A move that lets the win slip is not played: the status names the column that stops it.
func allows(col: int) -> bool:
	var v := Puzzles.judge(host.st, col, Puzzles.left(n, host.st))
	if v["ok"]:
		return true
	var words := I18n.t("Not there.")
	if v["reply"] >= 0:
		words = I18n.t("No: they win in %s." if v["loses"] else "Not there: stopped in %s.") % R.phrase(v["reply"])
		var after := R.drop(host.st, col)
		host.board.set_ghosts([[R.landing_row(host.st["grid"], col), col, 1],
			[R.landing_row(after["grid"], v["reply"]), v["reply"], 2]])
	host._refuse(words, col)
	return false


func finish() -> void:
	solved[n] = true
	host.coach_step = host.COACH.size()
	host.busy = false
	host.persist()
	host.board.show_line(true)
	host.render()
	Feedback.play("solve", host)
	if not host.reduced_motion and host.is_inside_tree():
		host.motion.celebrate(host.fx_layer, host.board.root.get_global_rect().get_center(), [Disc.face_of(1), Disc.GOLD, Disc.face_of(2)])
	host._round_over()
