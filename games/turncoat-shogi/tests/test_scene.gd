extends SceneTree
## Turncoat Shogi play screen, driven by taps as a player would: it builds, a real move with the
## computer's reply, save round trip, a fresh scene resumes, undo takes the reply back, two players,
## a drop from the pocket, the turning chooser both ways and cancelled, the check sentence, a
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
	await test_drop_from_pocket()
	await test_turning_chooser()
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


## A legal move that does not need the turning chooser, from the side to move.
func _plain_move(st: Dictionary) -> int:
	for m in R.legal_moves(st):
		var from := R.from_of(m)
		if from < 81 and not R.turns(m) and R.turn_choice(st, from, R.to_of(m)) == "no":
			return m
	return -1


## Makes a move by two taps, and the pending turn is answered if the chooser opens.
func _tap_move(m: int) -> void:
	var from := R.from_of(m)
	if from >= R.DROP_BASE:
		app.pick_pocket(from - R.DROP_BASE)
	else:
		app.tap_point(from)
	app.tap_point(R.to_of(m))
	if not app.pending_turn.is_empty():
		app.choose_turn(R.turns(m))


func _board(cells: Dictionary) -> Array:
	var b := []
	b.resize(25)
	b.fill(0)
	for p in cells:
		b[p] = cells[p]
	return b


func _hands(pairs: Dictionary) -> Array:
	var h := []
	h.resize(8)
	h.fill(0)
	for t in pairs:
		h[t] = pairs[t]
	return h


func test_builds() -> void:
	expect(app.data["mode"] == "position" and app.pos_index == 0, "first launch opens knot 0")
	expect(app.board != null and app.board.cells.size() == 25, "the 5x5 board has 25 squares")
	expect(app.title_label.text.contains(I18n.t("First fittings")), "the knot's header names its chapter")
	expect(app.sentence.text.contains("gold"), "the first knot's sentence names the move: %s" % app.sentence.text)
	await process_frame


func test_move_by_taps() -> void:
	app.new_game()
	await process_frame
	expect(app.data["mode"] == "game" and int(app.st["n"]) == 5, "a new game is a small-table game")
	var m := _plain_move(app.st)
	expect(m >= 0, "a plain move exists")
	_tap_move(m)
	expect(app.st["log"].size() == 2, "your move and the reply are in the log")
	expect(app.busy == "" and not app.computers_turn(), "it is your move again after the reply")
	expect(app.note != "" or app.st["log"].size() == 2, "the reply is said in a note or on the board")


func test_save_round_trip() -> void:
	app.persist()
	var d := Save.read()
	expect(d["log"] == app.st["log"], "the saved log equals the board's log")
	expect(d["mode"] == "game" and d["small"] == true, "the saved mode and table are kept")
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
	var m0 := _plain_move(app.st)
	_tap_move(m0)
	expect(app.st["log"].size() == 1 and int(app.st["turn"]) == 1, "two players: the first move passes the turn")
	var m1 := _plain_move(app.st)
	_tap_move(m1)
	expect(app.st["log"].size() == 2 and int(app.st["turn"]) == 0, "two players: the second move passes it back")
	expect(not app.computers_turn(), "no computer answers in two-player games")
	app.data["two"] = false
	await process_frame


func test_drop_from_pocket() -> void:
	app.data["two"] = true
	app.new_game()
	app.st = R.from_position(5, _board({22: R.KING, 2: R.KING | 16}), _hands({R.GOLD: 1}), _hands({}), 0)
	app.clear_marks()
	app.render()
	app.pick_pocket(R.GOLD)
	expect(app.sel == R.DROP_BASE + R.GOLD and not app.targets.is_empty(), "a pocket piece shows its drop squares")
	var to: int = app.targets[0]
	app.tap_point(to)
	expect(int(app.st["board"][to]) & 15 == R.GOLD, "the gold is dropped on the square")
	expect(int(app.st["hands"][0][R.GOLD]) == 0, "the pocket gives up the gold")
	app.data["two"] = false
	await process_frame


func test_turning_chooser() -> void:
	app.data["two"] = true
	app.new_game()
	var start := _board({22: R.KING, 2: R.KING | 16, 6: R.SILVER})
	app.st = R.from_position(5, start, _hands({}), _hands({}), 0)
	app.clear_marks()
	app.render()
	app.tap_point(6)
	app.tap_point(0)
	expect(not app.pending_turn.is_empty(), "the silver's move into the last row asks to turn over")
	expect(app.chooser.visible and not app.sentence_row.visible, "the chooser takes the sentence's place")
	app.choose_turn(true)
	expect(int(app.st["board"][0]) & 15 == R.SILVER + 8, "turn over: the silver shows its lining")
	app.st = R.from_position(5, start, _hands({}), _hands({}), 0)
	app.clear_marks()
	app.render()
	app.tap_point(6)
	app.tap_point(0)
	app.choose_turn(false)
	expect(int(app.st["board"][0]) & 15 == R.SILVER, "keep: the silver stays as it is")
	app.st = R.from_position(5, start, _hands({}), _hands({}), 0)
	app.clear_marks()
	app.render()
	app.tap_point(6)
	app.tap_point(0)
	app.tap_point(12)
	expect(app.pending_turn.is_empty() and int(app.st["board"][6]) & 15 == R.SILVER, "tapping elsewhere cancels the chooser")
	app.data["two"] = false
	await process_frame


func test_check_sentence() -> void:
	app.new_game()
	app.st = R.from_position(5, _board({22: R.KING, 2: R.ROOK | 16, 0: R.KING | 16}), _hands({}), _hands({}), 0)
	app.clear_marks()
	app.render()
	expect(app.sentence.text == I18n.t("Check. Move the king, block the line or take the piece."), "a check is said first")
	await process_frame


## A short game from the start that ends in checkmate, found by a fixed-seed search of random play.
func _mate_log() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	for _attempt in 400:
		var st: Dictionary = R.new_game(5, 0)
		var log: Array = []
		while st["over"] == "" and log.size() < 200:
			var legal: Array = R.legal_moves(st)
			if legal.is_empty():
				break
			var m: int = legal[rng.randi() % legal.size()]
			log.append(m)
			st = R.play(st, m)
		if st["over"] == "mate":
			return log
	return []


func test_recorded_once() -> void:
	var log := _mate_log()
	expect(not log.is_empty(), "a checkmate from the start was found")
	app.data["two"] = true
	app.new_game()
	var st: Dictionary = R.new_game(5, 0)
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
