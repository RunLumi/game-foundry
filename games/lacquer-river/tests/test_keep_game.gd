extends SceneTree
## "Play Pearl" appears on the crossing screen after three First crossings are solved. It opens a
## game against Pearl; with a game in progress it says "Keep playing" and returns to that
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
	expect(not app.play_row.visible, "Play Pearl is not offered before three crossings are solved")
	var chapter_zero: Array = []
	for i in Problems.count():
		if Problems.chapter_of(i) == 0:
			chapter_zero.append(i)
	for k in 3:
		_solve_by_hint(int(chapter_zero[k]))
	expect(app.first_steps_done() == 3, "three First crossings are solved")
	app.pos_play.open(int(chapter_zero[3]))
	expect(app.play_row.visible and app.play_btn.text == "Play Pearl", "after three crossings the crossing screen offers Play Pearl")
	app.play_pearl()
	expect(app.data["mode"] == "game" and app.data["level"] == "gentle", "Play Pearl opens a game against Pearl")
	var legal: Array = R.legal_moves(app.st)
	var m: int = legal[0]
	app.tap_point(R.from_of(m))
	app.tap_point(R.to_of(m))
	expect(app.st["log"].size() == 2, "the game has moves after one move and Pearl's reply")
	var before: Array = app.data["log"].duplicate()
	app.pos_play.open(int(chapter_zero[4]))
	expect(app.play_btn.text == "Keep playing" and app.play_row.visible, "with a game in progress the button says Keep playing")
	app.play_pearl()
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
		app.tap_point(R.from_of(m))
		app.tap_point(R.to_of(m))
		moves += 1
	expect(Problems.status(i, app.st) == "solved", "crossing %d is solved by its hints" % i)
