extends SceneTree
## Knots, played as a player would: the first knot of every chapter is solved with the hint (its move
## is played by two taps, and the turning chooser answered), and a wrong check is answered on the
## board with the sentence that says why, then Undo takes both back.
## Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")
const Words = preload("res://scripts/words.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + message)


func _initialize() -> void:
	run()


func run() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	for c in Problems.CHAPTERS.size():
		await _solve_first_of_chapter(c)
	await _wrong_check_undone()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The index of the first knot of chapter c.
func _first(c: int) -> int:
	for i in Problems.count():
		if Problems.chapter_of(i) == c:
			return i
	return -1


## Plays the hint's move by two taps, answering the turning chooser if it opens.
func _play_hint() -> bool:
	app.on_mid()
	var m: int = app.hint_m
	if m < 0:
		return false
	var from := R.from_of(m)
	if from >= R.DROP_BASE:
		app.pick_pocket(from - R.DROP_BASE)
	else:
		app.tap_point(from)
	app.tap_point(R.to_of(m))
	if not app.pending_turn.is_empty():
		app.choose_turn(R.turns(m))
	return true


func _solve_first_of_chapter(c: int) -> void:
	var i := _first(c)
	expect(i >= 0, "chapter %d has a knot" % c)
	if i < 0:
		return
	app.pos_play.open(i)
	await process_frame
	var moves := 0
	while Problems.status(i, app.st) == "play" and moves < 6:
		expect(_play_hint(), "chapter %d knot %d: the hint gives a move" % [c, i])
		moves += 1
		await process_frame
	expect(Problems.status(i, app.st) == "solved", "chapter %d knot %d is solved by its hints" % [c, i])
	expect(app.position_solved and i in app.data["solved"], "the solved knot is saved")
	expect(app.last_btn.text == "Next" and not app.last_btn.disabled, "a solved knot makes Next the button to press")


## A checking move that is not the answer: the reply is played, one sentence says why, and Undo takes both back.
func _wrong_check_undone() -> void:
	for i in Problems.count():
		app.pos_play.open(i)
		var st: Dictionary = app.st
		var wrong := -1
		for m in R.legal_moves(st):
			var nxt: Dictionary = R.play(st, m)
			if nxt != st and R.in_check(nxt["board"], int(nxt["n"]), int(nxt["turn"])) and not Problems.works(i, st, m):
				wrong = m
				break
		if wrong < 0:
			continue
		var from := R.from_of(wrong)
		if from >= R.DROP_BASE:
			app.pick_pocket(from - R.DROP_BASE)
		else:
			app.tap_point(from)
		app.tap_point(R.to_of(wrong))
		if not app.pending_turn.is_empty():
			app.choose_turn(R.turns(wrong))
		expect(app.st["log"].size() == 2, "a wrong check is played and its reply is on the board")
		var why := [Words.why_failed("step"), Words.why_failed("take"), Words.why_failed("block")]
		expect(app.note in why, "the reply says how the check is defeated")
		app.on_undo()
		expect(app.st["log"].is_empty(), "Undo takes the wrong check and its reply back")
		return
	expect(false, "some knot has a checking move that does not work")
