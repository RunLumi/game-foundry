extends SceneTree
## Play this deal again (practice) on the real scene: the same four hands and the same passing
## direction; a practice hand changes no score, hand number or record; the next hand is a real
## deal; undo and relaunch keep practice; replay does nothing during play; practice of the hand
## that ended the game leaves the game counted once.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: practice watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://hearts_v1.json", "user://hearts_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _sorted(a: Array) -> Array:
	var out := a.duplicate()
	out.sort()
	return out


## One step: your pass or card (the computer's choice), a collected trick, or the computer's turn.
func _step(scene: Node) -> void:
	if scene.phase == "pass":
		scene.hint()
		scene.confirm_pass()
	elif scene.phase == "play" and scene.turn == 0:
		scene.hint()
		scene.play_human(scene.hint_card)
	elif scene.phase == "trick":
		scene.collect()
	else:
		scene._pump()


func _play_hand(scene: Node) -> void:
	var guard := 0
	while scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		_step(scene)
	expect(guard < 300, "a hand finishes")


## Plays until `done` says so, or the hand ends.
func _play_until(scene: Node, done: Callable) -> void:
	var guard := 0
	while not done.call() and scene.phase != "hand_end" and scene.phase != "finished" and guard < 300:
		guard += 1
		_step(scene)


func _record(scene: Node) -> Dictionary:
	return {"scores": scene.scores.duplicate(), "hand_no": scene.hand_no, "games": scene.games_played,
		"won": scene.games_won, "moons": scene.moons, "clean": scene.clean_hands}


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame

	# Replay does nothing while a hand is being played.
	scene.next_seed = 300
	scene.new_game()
	var during_hands: Array = scene.hands.duplicate(true)
	var during_phase: String = scene.phase
	scene.replay_deal()
	expect(not scene.practice and scene.phase == during_phase and scene.hands == during_hands, "replay does nothing during play")

	# Finish a real hand, then play the same deal again.
	_play_hand(scene)
	expect(scene.phase == "hand_end" and not scene.practice, "the first hand ends as a real hand")
	var before := _record(scene)
	var orig_log_hands: Array = scene.hand_log["hands"].duplicate(true)
	var orig_dir: int = scene.hand_log["dir"]
	var orig_passed: Array = scene.hand_log["passed"].duplicate(true)
	scene.replay_deal()
	expect(scene.practice, "replay starts a practice hand")
	expect(scene.hand_log["hands"] == orig_log_hands, "the practice deal has the same four hands")
	expect(scene.pass_dir == orig_dir and scene.hand_log["dir"] == orig_dir, "the practice deal has the same passing direction")
	var same := true
	for s in 4:
		same = same and _sorted(scene.hands[s]) == _sorted(orig_log_hands[s])
	expect(same, "the practice hands match the first deal, seat by seat")
	expect(scene.phase == "pass", "a practice hand starts with the passing")

	# You may pass three other cards: the three lowest this time.
	scene.pass_pick = []
	var lowest: Array = scene.hands[0].duplicate()
	lowest.sort_custom(func(a: int, b: int) -> bool: return R.rank(a) < R.rank(b))
	for c in lowest.slice(0, 3):
		scene.toggle_pass(c)
	scene.confirm_pass()
	expect(scene.hand_log["passed"][0] == lowest.slice(0, 3) or _sorted(scene.hand_log["passed"][0]) == _sorted(lowest.slice(0, 3)),
		"the practice pass is the three cards chosen this time")
	expect(scene.hand_log["passed"][0] != orig_passed[0] or orig_passed[0].is_empty() or _sorted(orig_passed[0]) != _sorted(lowest.slice(0, 3)),
		"the practice pass can differ from the first")

	# Undo works in practice.
	_play_until(scene, func() -> bool: return scene.phase == "play" and scene.turn == 0)
	expect(scene.phase == "play" and scene.turn == 0 and scene.practice, "your turn to play in practice")
	if scene.phase == "play" and scene.turn == 0:
		var hand_before: Array = scene.hands[0].duplicate()
		scene.play_human(R.legal(scene.hands[0], scene.trick, scene.broken, scene.first_trick())[0])
		expect(scene.can_undo(), "undo is available in practice")
		scene.undo()
		expect(scene.hands[0] == hand_before and scene.turn == 0, "undo gives the card back in practice")

	# A relaunch in the middle of practice resumes it as practice.
	_play_until(scene, func() -> bool: return scene.phase == "play" and scene.turn == 0 and scene.seen.size() >= 4)
	var saved_phase: String = scene.phase
	var saved_hand: Array = scene.hands[0].duplicate()
	var saved_trick: Array = scene.trick.duplicate()
	var saved_log: Dictionary = scene.hand_log.duplicate(true)
	scene.persist()
	scene.queue_free()
	await process_frame
	scene = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame
	expect(scene.practice, "a relaunch resumes practice")
	expect(scene.phase == saved_phase and scene.hands[0] == saved_hand and scene.trick == saved_trick, "a relaunch resumes the same practice hand")
	expect(scene.hand_log == saved_log, "a relaunch keeps the practice log")

	# Finishing practice changes nothing.
	_play_hand(scene)
	expect(scene.phase == "hand_end" and scene.practice, "the practice hand ends")
	expect(_record(scene) == before, "practice changes no score, hand number or record")

	# The next hand is a real deal.
	scene.next_hand()
	expect(not scene.practice and scene.phase != "hand_end", "the next hand is a real deal")
	expect(scene.hand_log["hands"] != orig_log_hands, "the next deal is not the practice deal")
	expect(scene.hand_no == before["hand_no"], "the next hand carries on from the hand that was played (no number is used by practice)")
	expect(_record(scene)["scores"] == before["scores"], "the score is unchanged by the next deal")

	# Practice on the hand that ended the game: the game is counted once and ends.
	_clean()
	scene.target = 5
	scene.next_seed = 400
	scene.new_game()
	var seed_no := 401
	var guard := 0
	while guard < 80:
		guard += 1
		_play_hand(scene)
		if R.winner(scene.scores, scene.target) >= 0:
			break
		scene.next_seed = seed_no
		seed_no += 1
		scene.next_hand()
	expect(R.winner(scene.scores, scene.target) >= 0 and scene.phase == "hand_end", "a hand ends the short game (%d hands)" % guard)
	var won := _record(scene)
	expect(won["games"] == 1, "the won game is counted once before practice")
	expect(won["won"] == (1 if R.winner(scene.scores, scene.target) == 0 else 0), "the game's win is counted for seat 0 only")
	scene.replay_deal()
	expect(scene.practice, "practice is offered after the winning hand")
	_play_hand(scene)
	expect(_record(scene) == won, "practice of the winning hand changes no record")
	scene.next_hand()
	expect(scene.phase == "finished", "after the practice of the winning hand the game is finished")
	expect(_record(scene) == won, "the game is still counted once")

	scene.sheets.close_sheets()
	scene.queue_free()
	await process_frame
	_clean()
	print("practice checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
