extends SceneTree
## Play this deal again (practice) on the real scene: the same four hands, kitty and dealer; a
## practice hand changes no score, ledger, hand number or record; the next hand is a real deal one
## seat on; undo, relaunch and the game's end work in practice; replay does nothing during play.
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
	for p in ["user://euchre_v1.json", "user://euchre_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _sorted(a: Array) -> Array:
	var out := a.duplicate()
	out.sort()
	return out


## One step of the hand: a call, a discard, a card, a trick, or the computer's turn.
func _step(scene: Node) -> void:
	if scene.turn == 0 and scene.phase in ["call1", "call2"]:
		scene.hint()
		if scene.hint_call is String and scene.hint_call == "order":
			scene.order_up()
		elif scene.hint_call is int:
			scene.name_suit(scene.hint_call)
		elif scene.stuck():
			scene.name_suit((R.suit(scene.up) + 1) % 4)
		else:
			scene.pass_call()
	elif scene.phase == "discard":
		scene.hint()
		scene.tap_card(scene.hint_card)
		scene.tap_card(scene.hint_card)
	elif scene.phase == "play" and scene.turn == 0:
		scene.hint()
		scene.tap_card(scene.hint_card)
		scene.tap_card(scene.hint_card)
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
	return {"scores": scene.scores.duplicate(), "ledger": scene.ledger.duplicate(true), "hand_no": scene.hand_no,
		"games": scene.games_played, "euchres": scene.euchres, "marches": scene.marches, "won": scene.games_won}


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
	var orig_hands: Array = scene.hand_log["hands"].duplicate(true)
	var orig_kitty: Array = scene.hand_log["kitty"].duplicate()
	var orig_dealer: int = scene.hand_log["dealer"]
	scene.replay_deal()
	expect(scene.practice, "replay starts a practice hand")
	expect(scene.dealer == orig_dealer, "the practice deal has the same dealer")
	expect(scene.kitty == orig_kitty, "the practice deal has the same kitty")
	var same := true
	for s in 4:
		same = same and _sorted(scene.hands[s]) == _sorted(orig_hands[s])
	expect(same, "the practice deal has the same four hands")

	# Undo works in practice.
	_play_until(scene, func() -> bool: return scene.phase == "play" and scene.turn == 0)
	expect(scene.phase == "play" and scene.turn == 0 and scene.practice, "your turn to play in practice")
	if scene.phase == "play" and scene.turn == 0:
		var hand_before: Array = scene.hands[0].duplicate()
		scene.play_human(R.legal(scene.hands[0], scene.trick, scene.trump)[0])
		expect(scene.can_undo(), "undo is available in practice")
		scene.undo()
		expect(scene.hands[0] == hand_before and scene.turn == 0, "undo gives the card back in practice")

	# A relaunch in the middle of practice resumes it as practice.
	_play_until(scene, func() -> bool: return scene.phase == "play" and scene.tricks_played() >= 1)
	var saved_phase: String = scene.phase
	var saved_hand: Array = scene.hands[0].duplicate()
	var saved_trick: Array = scene.trick.duplicate()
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

	# Finishing practice changes nothing.
	_play_hand(scene)
	expect(scene.phase == "hand_end" and scene.practice, "the practice hand ends")
	expect(_record(scene) == before, "practice changes no score, ledger, hand number or record")

	# The next hand is a real deal, one seat on from the practice dealer.
	scene.next_hand()
	expect(not scene.practice and scene.phase != "hand_end", "the next hand is a real deal")
	expect(scene.dealer == R.next_seat(orig_dealer), "the next deal is one seat on from the practice dealer")
	expect(_record(scene)["scores"] == before["scores"], "the score is unchanged by the next deal")

	# Practice on the hand that won the game: the game is counted once and ends.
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
	expect(R.winner(scene.scores, scene.target) >= 0 and scene.phase == "hand_end", "a hand wins the short game (%d hands)" % guard)
	var won := _record(scene)
	expect(won["games"] == 1 and won["won"] == 1, "the won game is counted once before practice")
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
