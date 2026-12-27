extends SceneTree
## Game length on the real scene: a change at 0-0 applies at once; a game already past the new
## length (or at it, or over) keeps its length and the change waits for the next game; a hand in
## progress resumes unchanged; a damaged 1.0.1 save that reached its end is counted once.
const SAVE := "user://euchre_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: length watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## A fresh scene, or one that resumes the saved game. `seed_value` deals the first hand.
func _start(seed_value: int) -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	scene.next_seed = seed_value
	root.add_child(scene)
	await process_frame
	await process_frame
	return scene


func _drop(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _run() -> void:
	root.size = Vector2i(414, 896)

	# At 0-0 the change applies at once.
	_clean()
	var s: Node = await _start(101)
	expect(s.scores == [0, 0] and s.target == 10, "a new game is to 10")
	s.set_length(5)
	expect(s.target == 5 and s.next_target == 0 and s.chosen_length() == 5, "at 0-0 the length changes at once")
	await _drop(s)

	# A game in progress keeps its length; the change waits, and survives a reload.
	_clean()
	s = await _start(102)
	s.scores = [7, 3]
	var hands_before: Array = s.hands.duplicate(true)
	var phase_before: String = s.phase
	s.set_length(5)
	expect(s.target == 10 and s.next_target == 5 and s.chosen_length() == 5, "at 7-3 the change waits for the next game")
	expect(s.phase == phase_before and s.hands == hands_before, "the hand is unchanged by the length change")
	s.persist()
	await _drop(s)
	s = await _start(999)
	expect(s.hands[0] == hands_before[0] and s.phase == phase_before, "a reload resumes the same hand cards")
	expect(s.next_target == 5 and s.target == 10, "a reload keeps the waiting length (next %d, target %d)" % [s.next_target, s.target])
	s.set_length(10)
	expect(s.next_target == 0 and s.target == 10, "choosing the current length clears the waiting one")

	# A game that is over: the change waits, the game ends, and the next game takes the length.
	s.scores = [10, 7]
	s.phase = "hand_end"
	s.set_length(5)
	expect(s.target == 10 and s.next_target == 5, "a finished game is not cut short")
	s.next_hand()
	expect(s.phase == "finished", "the over game ends")
	s.new_game()
	expect(s.target == 5 and s.next_target == 0, "after the game ends the next one is to 5 (target %d)" % s.target)
	await _drop(s)

	# Exactly at the new length: the game keeps its length.
	_clean()
	s = await _start(103)
	s.scores = [5, 2]
	s.set_length(5)
	expect(s.target == 10 and s.next_target == 5, "at 5-2 with a new length of 5 the change waits")
	await _drop(s)

	# Below the new length: it applies at once.
	_clean()
	s = await _start(104)
	s.scores = [4, 2]
	s.set_length(5)
	expect(s.target == 5 and s.next_target == 0, "at 4-2 the new length of 5 applies at once")
	await _drop(s)

	# A game already over (to 5) takes a longer length only for the next game.
	_clean()
	s = await _start(105)
	s.target = 5
	s.scores = [5, 2]
	s.phase = "hand_end"
	s.set_length(10)
	expect(s.target == 5 and s.next_target == 10, "an over game of 5 keeps 5 when 10 is chosen")
	s.next_hand()
	expect(s.phase == "finished" and s.games_played == 1 and s.games_won == 1, "the over game finishes and is counted")
	await _drop(s)

	# A damaged 1.0.1 save: 6-2 to 5, no hand, not yet recorded. It ends once, and counts once.
	_clean()
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": {"scores": [6, 2], "target": 5, "game_recorded": false,
		"games_played": 0, "games_won": 0}}))
	f.close()
	s = await _start(106)
	expect(s.phase == "finished", "an old save at its end ends the game (phase %s)" % s.phase)
	expect(s.games_played == 1 and s.games_won == 1, "the old game is counted (%d played, %d won)" % [s.games_played, s.games_won])
	await _drop(s)
	s = await _start(107)
	expect(s.phase == "finished" and s.games_played == 1 and s.games_won == 1, "loading the same save again does not count it twice (%d played)" % s.games_played)
	await _drop(s)

	_clean()
	print("game length checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
