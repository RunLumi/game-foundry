extends SceneTree
## After a loss on the real scene: the card offers the last level turn, "Play on from there" goes
## back with the better move shown, and what follows is practice that never counts. Two losses in
## a row offer an easier neighbour. The thread gives the same answer as no thread, and an answer
## that comes too late is dropped.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const LookBack = preload("res://scripts/look_back.gd")
const Thinker = preload("res://scripts/thinker.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(500.0).timeout.connect(quit.bind(1))  # watchdog
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _texts(scene: Node) -> String:
	var out := ""
	for n in scene.sheet_layer.find_children("*", "", true, false):
		if n is Label or n is Button:
			out += str(n.get("text")) + "\n"
	return out


## Plays a game that you lose: you like Pearl, the computer like Walt.
func _lose(scene, rng: RandomNumberGenerator) -> void:
	for tries in 20:
		scene.new_game()
		scene.qa_hold = true
		while not scene.over:
			var level := 3 if scene.to_move == R.DARK else 1
			var m: Dictionary = AI.choose(scene.board, scene.to_move, true, level, rng, scene.history)["move"]
			scene._play(m, scene.to_move == R.DARK)
		if scene.result == "loss":
			return


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle()
	scene.qa_reset(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_lose(scene, rng)
	await _settle()
	expect(scene.over and scene.result == "loss", "the game is lost")
	var losses: Array = scene.losses.duplicate()
	var finished: int = scene.finished
	expect(Save.at(losses, 0) >= 1, "the loss is counted once, against June")
	expect(not scene.found.is_empty(), "the look back found a turn")
	expect(_texts(scene).contains("you were still level."), "the card says so")
	var go: Button = scene.sheet_layer.find_child("GoBackButton", true, false)
	expect(go != null, "the card has Play on from there")
	var want: Dictionary = scene.found
	var there: Array = scene.history[want["at"]]["board"]
	go.pressed.emit()
	await _settle()
	expect(scene.board == there and scene.to_move == R.DARK and not scene.over, "back at that turn")
	expect(scene.history.size() == int(want["at"]) + 1, "the later moves are gone")
	expect(scene.hint_path == want["move"]["path"], "the better move is on the board")
	expect(scene.practice and scene.you_plaque.title.text.contains("Practice"), "the game is marked as practice")
	expect(scene.sheets.page == "", "the card is closed")
	var stats: Array = scene.history.back().get("stats", [0, 0, 0, 0])
	expect([scene.moves_made, scene.kings_made, scene.taken_by_you, scene.taken_by_them] == stats, "the counts are those of that turn")

	# Restart in the middle of practice: still practice.
	scene.persist()
	scene.queue_free()
	await _settle()
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle()
	expect(scene.practice and scene.board == there, "practice survives a restart")

	# Finish it, whoever wins: nothing is counted.
	var records := str([scene.wins, scene.losses, scene.draws, scene.fewest, scene.best_kings])
	scene.qa_hold = true
	while not scene.over:
		var m: Dictionary = AI.choose(scene.board, scene.to_move, true, 2 if scene.to_move == R.DARK else 3, rng, scene.history)["move"]
		scene._play(m, scene.to_move == R.DARK)
	await _settle()
	expect(str([scene.wins, scene.losses, scene.draws, scene.fewest, scene.best_kings]) == records, "practice changes no record")
	expect(_texts(scene).contains("not counted"), "the card says that it is not counted")
	scene.new_game()
	expect(not scene.practice, "a new game counts again")

	# Two losses in a row offer Pearl; the button starts that game.
	scene.lost_run = 0
	_lose(scene, rng)
	while scene.lost_run < 2:
		_lose(scene, rng)
	await _settle()
	expect(_texts(scene).contains("Play Pearl next"), "two losses in a row offer an easier neighbour")
	scene.play_next(3)
	expect(scene.opponent == 3 and not scene.over, "Pearl plays the next game")
	expect(scene.finished > finished, "finished games are counted for the review request")

	# A thread gives the same answer; the answer of a dropped job is not delivered.
	var history: Array = R.start_history()
	var board := R.start()
	var side := R.DARK
	for k in 30:
		var m: Dictionary = AI.choose(board, side, true, 3 if side == R.DARK else 1, rng, history)["move"]
		if m.is_empty():
			break
		history = R.record(history, board, m)
		board = R.apply(board, m)
		side = -side
	var t := Thinker.new()
	root.add_child(t)
	var got: Array = []
	var job := LookBack.find.bind(history, R.DARK, true)
	t.run(job, func(a: Dictionary) -> void: got.append(a))
	expect(t.busy() and got.is_empty(), "the thread works while the board goes on")
	while t.busy():
		await process_frame
	expect(got == [LookBack.find(history, R.DARK, true)], "the thread's answer is the same")
	got.clear()
	t.run(job, func(_a: Dictionary) -> void: got.append("old"))
	t.run(func() -> int: return 7, func(a: int) -> void: got.append(a))
	while t.busy() or got.is_empty():
		await process_frame
	expect(got == [7], "a newer job replaces the older one (%s)" % str(got))
	t.run(job, func(_a: Dictionary) -> void: got.append("late"))
	t.drop()
	while t.busy():
		await process_frame
	expect(got == [7], "a dropped job says nothing")
	t.run(job, func(_a: Dictionary) -> void: got.append("late"))
	t.free()
	expect(got == [7], "leaving the scene waits for the thread")

	# The real scene with threads on: the neighbour answers, and a new game in between is safe.
	scene.qa_reset(2)
	scene.thinker.threaded = true
	scene.next_opponent = 4
	scene.new_game()
	scene._select_move(R.legal_moves(scene.board, R.DARK, true)[0])
	expect(scene.ai_wait, "Otis is thinking")
	while scene.ai_wait:
		await process_frame
	expect(scene.history.size() == 3 and scene.to_move == R.DARK, "Otis answers from the thread")
	scene._select_move(R.legal_moves(scene.board, R.DARK, true)[0])
	await process_frame
	scene.new_game()
	for k in 200:
		await process_frame
	expect(scene.history.size() == 1 and scene.board == R.start(), "a new game drops the answer of the old one")

	# Turning required jumps on while the computer thinks: it must take the jump.
	scene.set_jumps_required(false)
	scene.opponent = 4
	scene._stage({17: 1, 13: -1, 14: -1, 5: -1, 1: -1, 31: 1, 28: 1, 25: 1}, R.LIGHT)
	scene._schedule_ai()
	while not scene.thinker.busy():
		await process_frame
	var before: Array = scene.board
	scene.set_jumps_required(true)
	var legal: Array = R.legal_moves(before, R.LIGHT, true).map(func(m: Dictionary) -> Array: return R.apply(before, m))
	while scene.ai_wait:
		await process_frame
	expect(legal.has(scene.board), "after the rule changed, the answer follows the new rule")
	# A hint asked for before the change is not shown, and an arrow on the board goes.
	scene.set_jumps_required(false)
	scene._stage({21: 1, 17: -1, 31: 1, 1: -1}, R.DARK)
	scene.hint()
	scene.set_jumps_required(true)
	while scene.thinker.busy():
		await process_frame
	expect(scene.hint_path.is_empty(), "no hint survives a changed rule")
	# A late hint leaves the piece you have picked.
	scene._stage({21: 1, 30: 1, 1: -1}, R.DARK)
	scene.hint()
	scene.tap_square(21)
	while scene.thinker.busy():
		await process_frame
	expect(scene.selected == 21 and scene.hint_path.size() >= 2, "a late hint keeps your selection")
	scene.thinker.threaded = false

	# The game ends behind an open menu: the menu stays, the result follows when it closes.
	scene.set_jumps_required(true)
	scene.opponent = 0
	scene._stage({22: 1, 18: -1, 1: -1}, R.LIGHT)
	scene.open_menu(false)
	scene._ai_reply()
	expect(scene.over and scene.sheets.page == "menu", "the menu stays open when the game ends")
	scene.sheets.close_all()
	expect(scene.sheets.page == "result", "then the result is shown")
	scene.sheets.close_all()
	expect(scene.sheets.page == "" and scene.hint_btn.text == "Why?" and not scene.hint_btn.disabled, "a closed result can be opened again")
	scene.hint_btn.pressed.emit()
	expect(scene.sheets.page == "result", "by the key that was Hint")
	var counted := str([scene.wins, scene.losses, scene.draws])
	scene.persist()
	scene.queue_free()
	await _settle()
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle()
	expect(scene.sheets.page == "result" and str([scene.wins, scene.losses, scene.draws]) == counted, "a finished game shows its result after a restart, and counts once")
	scene.open_menu(false)
	scene.new_game_confirmed()

	# Undo to the start of a saved game whose oldest entry is the computer's turn.
	var first := R.entry(R.start(), R.LIGHT, false)
	first["stats"] = [100, 0, 0, 0]
	var second: Dictionary = R.record([first], R.start(), R.legal_moves(R.start(), R.LIGHT, true)[0])[1]
	second["stats"] = [100, 0, 0, 0]
	var third: Dictionary = R.record([second], second["board"], R.legal_moves(second["board"], R.DARK, true)[0])[1]
	third["stats"] = [101, 0, 0, 0]
	var fourth: Dictionary = R.record([third], third["board"], R.legal_moves(third["board"], R.LIGHT, true)[0])[1]
	fourth["stats"] = [101, 0, 0, 0]
	scene.history = [first, second, third, fourth]
	scene._take_position()
	scene.undo()
	scene.undo()
	await _settle(6)
	expect(scene.to_move == R.DARK and not scene.ai_wait and scene.history.size() == 2, "undo never leaves you waiting for a computer that does not move")
	expect(LookBack._turn([first, second], 1, R.DARK) == 101, "the turn number survives a trimmed history")
	scene.queue_free()
	await _settle()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("test_go_back checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
