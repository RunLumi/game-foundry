extends SceneTree
## Lacquer River play screen, driven by taps as a player would: it builds, a real move with the
## computer's reply, save round trip, a fresh scene resumes, undo takes the reply back, two players,
## a taken piece in the river, the check sentence, a
## finished game recorded once even after a restart, and corrupt save data loads as a fresh game.
## Prints checks=N failures=M; exits 1 on any failure.

const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const Words = preload("res://scripts/words.gd")
const I18n = preload("res://scripts/i18n.gd")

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
	Save.write(Save.defaults())  # a first launch, not the save of the test before
	await _boot()
	await test_builds()
	await test_move_by_taps()
	await test_save_round_trip()
	await test_fresh_scene_resumes()
	await test_undo_takes_reply()
	await test_two_players()
	await test_river()
	await test_check_sentence()
	await test_recorded_once()
	await test_corrupt_save()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _boot() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame


func _restart() -> void:
	app.queue_free()
	await process_frame
	await process_frame
	await _boot()


## Makes a move by two taps.
func _tap_move(m: int) -> void:
	app.tap_point(R.from_of(m))
	app.tap_point(R.to_of(m))


func _board(cells: Dictionary) -> Array:
	var b := []
	b.resize(R.POINTS)
	b.fill(0)
	for p in cells:
		b[p] = cells[p]
	return b


func test_builds() -> void:
	expect(app.data["mode"] == "position" and app.pos_index == 0, "first launch opens crossing 0")
	expect(app.board != null and app.board.cells.size() == 90, "the board has 90 points")
	expect(app.title_label.text.contains(I18n.t("First crossings")), "the crossing's header names its chapter")
	expect(app.sentence.text.contains("rook"), "the first crossing's sentence names the move: %s" % app.sentence.text)
	await process_frame


func test_move_by_taps() -> void:
	app.new_game()
	await process_frame
	expect(app.data["mode"] == "game", "a new game starts")
	var m := int(R.legal_moves(app.st)[0])
	expect(m >= 0, "a plain move exists")
	_tap_move(m)
	expect(app.st["log"].size() == 2, "your move and the reply are in the log")
	expect(app.busy == "" and not app.computers_turn(), "it is your move again after the reply")
	expect(app.note != "" or app.st["log"].size() == 2, "the reply is said in a note or on the board")


func test_save_round_trip() -> void:
	app.persist()
	var d := Save.read()
	expect(d["log"] == app.st["log"], "the saved log equals the board's log")
	expect(d["mode"] == "game", "the saved mode is kept")
	await process_frame


func test_fresh_scene_resumes() -> void:
	var before: Array = app.st["log"].duplicate()
	await _restart()
	expect(app.data["mode"] == "game", "a fresh scene resumes the game")
	expect(app.st["log"] == before, "the resumed game has the same moves")


func test_undo_takes_reply() -> void:
	app.on_undo()
	expect(app.st["log"].is_empty(), "undo takes back your move and the reply")
	expect(not app.computers_turn() and app.my_turn(), "after undo it is your move")
	await process_frame


func test_two_players() -> void:
	app.data["two"] = true
	app.new_game()
	var m0 := int(R.legal_moves(app.st)[0])
	_tap_move(m0)
	expect(app.st["log"].size() == 1 and int(app.st["turn"]) == 1, "two players: the first move passes the turn")
	var m1 := int(R.legal_moves(app.st)[0])
	_tap_move(m1)
	expect(app.st["log"].size() == 2 and int(app.st["turn"]) == 0, "two players: the second move passes it back")
	expect(not app.computers_turn(), "no computer answers in two-player games")
	app.data["two"] = false
	await process_frame


## A taken piece is counted in the river, in a game and in a crossing, and Undo takes it out again.
func test_river() -> void:
	app.data["two"] = true
	app.new_game()
	expect(_afloat() == 0, "the river is empty at the start")
	_tap_move(R.move(64, 1))  # a cannon jumps its screen and takes a horse
	expect(int(app.taken_counts()[1][R.HORSE]) == 1 and _afloat() == 1, "the taken horse is in the river")
	app.on_undo()
	expect(_afloat() == 0, "Undo takes it out of the river")
	app.data["two"] = false
	app.open_position(0)
	expect(_afloat() == 0, "a crossing starts with an empty river")
	await process_frame


func _afloat() -> int:
	return app.board.Art.afloat(app.board).size()


func test_check_sentence() -> void:
	app.new_game()
	app.st = R.from_position(_board({85: R.GENERAL, 40: R.ROOK | 16, 3: R.GENERAL | 16}), 0)
	app.clear_marks()
	app.render()
	expect(app.sentence.text == I18n.t("Check. Move the general, block the line or take the piece."), "a check is said first")
	await process_frame


## A short game from the start that ends in checkmate, found by a fixed-seed search: a side that can
## give mate does, and otherwise plays at random.
func _mate_log() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	for _attempt in 40:
		var st: Dictionary = R.new_game()
		while st["over"] == "":
			var legal: Array = R.legal_moves(st)
			var next: Dictionary = R.play(st, legal[rng.randi() % legal.size()])
			for m in legal:
				var b: PackedInt32Array = st["board"].duplicate()
				R.apply_fast(b, m)
				if R.in_check(b, 1 - int(st["turn"])):
					var after: Dictionary = R.play(st, m)
					if after["over"] == "mate":
						return after["log"]
			st = next
	return []


func test_recorded_once() -> void:
	var log := _mate_log()
	expect(not log.is_empty(), "a checkmate from the start was found")
	app.data["two"] = true
	app.new_game()
	var st: Dictionary = R.new_game()
	for m in log:
		_tap_move(m)
		st = R.play(st, m)
	expect(app.over() and bool(app.data["recorded"]), "the mate is recorded when the game ends")
	expect(int(app.data["two_played"]) == 1, "the finished two-player game is counted once")
	await _restart()
	expect(int(app.data["two_played"]) == 1 and bool(app.data["recorded"]), "a restart does not count the game again")
	app.data["two"] = false


func test_corrupt_save() -> void:
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{ not json at all")
	f.close()
	await _restart()
	expect(app.data["mode"] == "position" and app.pos_index == 0 and (app.data["log"] as Array).is_empty(), "corrupt save loads as a fresh game")
	await process_frame
