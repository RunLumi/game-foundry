extends SceneTree
## The four games keep their places: each one's table, scores and round stay as they were left,
## through changes in any order, a restart, a new game in one of them, a 1.0.2 save, unknown
## modes and a change of game while the computer is thinking.
const R = preload("res://scripts/rules.gd")
const T = preload("res://scripts/train_rules.gd")
const AI = preload("res://scripts/ai.gd")
const SAVE := "user://dominoes_v1.json"
const GAMES := ["draw", "block", "fives", "train"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("games keep watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## What the game on screen looks like: its table key, its scores and its round.
func _snap(scene: Node) -> Dictionary:
	if scene.is_train():
		return {"key": T.key(scene.train.st), "scores": scene.train.totals.duplicate(), "round": scene.train.round_no()}
	return {"key": R.key(scene.st), "scores": scene.scores.duplicate(), "round": int(scene.st["number"])}


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a["key"] == b["key"] and a["scores"] == b["scores"] and a["round"] == b["round"]


## Plays a few turns in the game on screen, so it has a history of its own.
func _play(scene: Node, n: int) -> void:
	scene.qa_play_moves(n)


func _write(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Strips what version 1.0.2 did not have: arms, spinner and points.
func _legacy(st: Dictionary) -> Dictionary:
	var out := st.duplicate(true)
	for k in ["arms", "spin", "pts"]:
		out.erase(k)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(4)
	var snaps := {}

	# Several games, several orders. Each game leaves at the point it was left.
	var order := ["draw", "block", "fives", "train", "draw", "fives", "block", "train", "block", "draw", "train", "fives"]
	for m in order:
		if scene.mode != m:
			if scene.mode in GAMES:
				snaps[scene.mode] = _snap(scene)
			scene.set_mode(m)
			await _settle(1)
		expect(scene.mode == m, "switching to %s changes the game" % m)
		if snaps.has(m):
			expect(_same(_snap(scene), snaps[m]), "%s comes back as it was left" % m)
		else:
			_play(scene, 3)
	# Leave the last one on screen with its own history, and record all four.
	for m in GAMES:
		if scene.mode != m:
			scene.set_mode(m)
			await _settle(1)
		if scene.mode == "train" and scene.train.st.is_empty():
			scene.set_mode("train")
		_play(scene, 2)
		snaps[m] = _snap(scene)
	expect(snaps.size() == 4, "all four games have a table")

	# A new game in one game does not touch the others.
	scene.set_mode("draw")
	await _settle(1)
	var before_new := _snap(scene)
	scene.new_game()
	await _settle(2)
	snaps["draw"] = _snap(scene)
	expect(not _same(_snap(scene), before_new), "New game starts a new round in draw")
	for m in ["block", "fives", "train"]:
		scene.set_mode(m)
		await _settle(1)
		expect(_same(_snap(scene), snaps[m]), "New game in draw does not touch %s" % m)
	scene.set_mode("fives")
	await _settle(1)
	scene.new_game()
	await _settle(2)
	scene.set_mode("train")
	await _settle(1)
	var train_after := _snap(scene)
	expect(_same(train_after, snaps["train"]), "the train game is still as it was left after New game in fives")
	for m in ["draw", "block"]:
		scene.set_mode(m)
		await _settle(1)
		expect(_same(_snap(scene), snaps[m]), "New game in fives does not touch %s" % m)
	scene.set_mode("fives")
	await _settle(1)
	snaps["fives"] = _snap(scene)
	scene.set_mode("draw")
	await _settle(1)
	snaps["draw"] = _snap(scene)

	# Free the scene, load a new one: every game is where it was left.
	scene.persist()
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(4)
	for m in GAMES:
		if scene.mode != m:
			scene.set_mode(m)
			await _settle(1)
		expect(_same(_snap(scene), snaps[m]), "after a restart %s is as it was left" % m)

	# A save written by version 1.0.2: draw, with one turn of undo.
	_clean()
	scene.queue_free()
	await _settle(2)
	var s0: Dictionary = R.deal(5, "draw")
	expect(int(s0["turn"]) == 0, "the 1.0.2 game is at your lead")
	var lead: int = s0["hands"][0][0]
	var ends: Array = R.places(s0, lead)
	expect(not ends.is_empty(), "the 1.0.2 lead has an end to play on")
	var s1: Dictionary = R.play(s0, 0, lead, ends[0])
	var s2: Dictionary = s1
	if s1["phase"] == "play":
		var reply: Dictionary = AI.choose(s1, 1)
		if reply.is_empty():
			s2 = R.pass_turn(s1, 1)
		else:
			s2 = R.play(s1, 1, reply["tile"], reply["end"])
	var legacy_now := _legacy(s2)
	var legacy_undo := _legacy(s0)
	var text := JSON.stringify({"version": 1, "state": {"round_no": 5, "scores": [12, 7], "coach": 3, "reduced_motion": false,
		"mode": "draw", "games_played": 0, "games_won": 0, "rounds_played": 0, "rounds_won": 0, "opp_level": "relaxed", "lang": "",
		"game": {"state": legacy_now, "undo": [legacy_undo]}}})
	_write(text)
	scene = _fresh()
	await _settle(4)
	expect(scene.mode == "draw" and scene.round_no == 5, "a 1.0.2 save loads the same round")
	expect(scene.scores == [12, 7], "a 1.0.2 save loads the same scores")
	expect(R.key(scene.st) == R.key(R.normalised(s2)), "a 1.0.2 save loads the same table")
	expect(scene.can_undo(), "a 1.0.2 save keeps its undo")
	scene.undo()
	expect(R.key(scene.st) == R.key(R.normalised(s0)), "undo in a 1.0.2 save goes back to the state before your play")

	# Unknown modes are ignored, in the save and on the menu.
	_clean()
	scene.queue_free()
	await _settle(2)
	var bad := JSON.stringify({"version": 1, "state": {"round_no": 2, "scores": [4, 1], "coach": 3, "mode": "sideways",
		"games_played": 0, "games_won": 0, "rounds_played": 0, "rounds_won": 0, "opp_level": "relaxed", "lang": "",
		"game": {"state": R.deal(2, "draw"), "undo": []}, "parked": {"sideways": {"state": R.deal(3, "draw"), "scores": [1, 1]}}}})
	_write(bad)
	scene = _fresh()
	await _settle(4)
	expect(scene.mode == "draw" and not scene.is_train(), "an unknown mode in the save opens draw")
	expect(not scene.parked.has("sideways"), "an unknown parked game is dropped")
	var k_draw := R.key(scene.st)
	scene.set_mode("sideways")
	expect(scene.mode == "draw" and R.key(scene.st) == k_draw, "set_mode with an unknown mode is ignored")

	# A change of game while the computer is thinking: no move in the wrong game, nothing stuck.
	scene.instant = false
	scene.new_game()
	await _settle(1)
	scene.start_round(2)  # round 2: the computer leads, so it is thinking now
	await _settle(1)
	expect(scene.busy and scene.st["turn"] == 1, "the computer is thinking in draw")
	var draw_key := R.key(scene.st)
	scene.set_mode("train")
	await _settle(1)
	expect(not scene.busy, "changing game stops the computer's clock")
	await create_timer(1.3).timeout
	await _settle(2)
	expect(R.key(scene.st) == draw_key, "the computer does not play in the draw game after you leave it")
	expect(scene.is_train() and not scene.busy, "the train game is shown and nothing is stuck")
	scene.set_mode("block")
	await _settle(1)
	var block_key := R.key(scene.st)
	await create_timer(1.3).timeout
	await _settle(2)
	expect(R.key(scene.st) == block_key and not scene.busy, "block waits for you: nothing played in the wrong game")
	scene.set_mode("draw")
	await _settle(1)
	expect(scene.busy or scene.st["turn"] == 0 or scene.st["phase"] == "over", "coming back to draw resumes its computer turn")
	await create_timer(1.6).timeout
	await _settle(2)
	expect(not scene.busy and (scene.st["turn"] == 0 or scene.st["phase"] == "over"), "the draw computer finishes its turn and nothing is stuck")
	expect((scene.st["chain"] as Array).size() >= 1 or scene.st["phase"] == "over", "the draw computer played its turn")

	# A train computer thinking while you leave: nothing is played in the train game afterwards.
	scene.set_mode("train")
	await _settle(1)
	scene.train._start(2)
	await _settle(1)
	expect(scene.train.busy, "the train computer is thinking")
	var train_key := T.key(scene.train.st)
	scene.set_mode("fives")
	await _settle(1)
	await create_timer(1.3).timeout
	await _settle(2)
	expect(T.key(scene.train.st) == train_key and not scene.train.busy, "leaving the train game freezes it")
	scene.instant = true
	_clean()
	scene.queue_free()
	await _settle(2)
	print("test_games_keep: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
