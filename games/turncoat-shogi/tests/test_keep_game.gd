extends SceneTree
## "Play Mabel" appears on the knot screen after three First fittings are solved. It opens a
## small-table game against Mabel; with a game in progress it says "Keep playing" and returns to that
## game with its moves. Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const Problems = preload("res://scripts/problems.gd")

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
	expect(not app.play_row.visible, "Play Mabel is not offered before three fittings are solved")
	var chapter_zero: Array = []
	for i in Problems.count():
		if Problems.chapter_of(i) == 0:
			chapter_zero.append(i)
	for k in 3:
		_solve_by_hint(int(chapter_zero[k]))
	expect(app.first_steps_done() == 3, "three First fittings are solved")
	app.pos_play.open(int(chapter_zero[3]))
	expect(app.play_row.visible and app.play_btn.text == "Play Mabel", "after three fittings the knot screen offers Play Mabel")
	app.play_mabel()
	expect(app.data["mode"] == "game" and int(app.st["n"]) == 5 and app.data["level"] == "gentle", "Play Mabel opens a small-table game against Mabel")
	var legal: Array = R.legal_moves(app.st)
	var m := -1
	for c in legal:
		if R.turn_choice(app.st, R.from_of(c), R.to_of(c)) == "no" and R.from_of(c) < 81:
			m = c
			break
	app.tap_point(R.from_of(m))
	app.tap_point(R.to_of(m))
	expect(app.st["log"].size() == 2, "the game has moves after one move and Mabel's reply")
	var before: Array = app.data["log"].duplicate()
	app.pos_play.open(int(chapter_zero[4]))
	expect(app.play_btn.text == "Keep playing" and app.play_row.visible, "with a game in progress the button says Keep playing")
	app.play_mabel()
	expect(app.data["mode"] == "game" and app.st["log"] == before and before.size() == 2, "Keep playing returns to the game with its moves")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _solve_by_hint(i: int) -> void:
	app.pos_play.open(i)
	var moves := 0
	while Problems.status(i, app.st) == "play" and moves < 6:
		app.on_mid()
		var m: int = app.hint_m
		if m < 0:
			break
		var from := R.from_of(m)
		if from >= R.DROP_BASE:
			app.pick_pocket(from - R.DROP_BASE)
		else:
			app.tap_point(from)
		app.tap_point(R.to_of(m))
		if not app.pending_turn.is_empty():
			app.choose_turn(R.turns(m))
		moves += 1
	expect(Problems.status(i, app.st) == "solved", "knot %d is solved by its hints" % i)
