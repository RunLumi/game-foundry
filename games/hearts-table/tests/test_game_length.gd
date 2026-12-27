extends SceneTree
## The Short game switch never cuts a game short: a game past 50 points plays on to 100, with its
## hand and its record, and the shorter length waits for the next game. In 1.0.1 the switch ended
## such a game at once and did not record it.

const R = preload("res://scripts/rules.gd")
const SAVE := "user://hearts_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(60.0).timeout.connect(func() -> void:
		push_error("FAIL: game length watchdog")
		quit(1))
	call_deferred("_run")


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 3:
		await process_frame
	return scene


func _close(scene: Node) -> void:
	scene.queue_free()
	await process_frame


func _run() -> void:
	var s: Node = await _open()
	expect(FileAccess.file_exists(SAVE) == FileAccess.file_exists(s.SAVE), "the save path is the game's own")
	s.new_game()
	s.set_length(50)
	expect(s.target == 50 and s.next_target == 0, "at 0 points the change applies at once")
	s.set_length(100)
	expect(s.target == 100 and s.chosen_length() == 100, "and back")
	s.scores = [12, 60, 20, 14]
	var hand: Array = s.hands[0].duplicate()
	s.set_length(50)
	expect(s.target == 100 and s.next_target == 50 and s.chosen_length() == 50, "a game past 50 keeps its length")
	expect(s.hands[0] == hand and s.phase != "finished", "and its hand")
	s.sheets.open_menu()
	expect((s.sheet_layer.find_child("ShortGameToggle", true, false) as BaseButton).button_pressed, "the switch shows the choice")
	s.persist()
	await _close(s)
	s = await _open()
	expect(s.hands[0] == hand and s.next_target == 50 and s.target == 100, "a relaunch keeps hand and choice")
	s.set_length(100)
	expect(s.next_target == 0, "the choice can be taken back")
	s.set_length(50)
	s.new_game()
	expect(s.target == 50 and s.next_target == 0, "the next game has the new length")
	s.scores = [10, 52, 20, 22]
	s.set_length(100)
	expect(s.target == 50 and s.next_target == 100, "a game that is over is not reopened")
	# A game that 1.0.1 ended without a record.
	var before: int = s.games_played
	s.scores = [12, 60, 20, 14]
	s.game_recorded = false
	s.next_hand()
	expect(s.phase == "finished" and s.games_played == before + 1 and s.games_won >= 1, "an unrecorded end is recorded")
	s.next_hand()
	expect(s.games_played == before + 1, "once")
	s.persist()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(s.SAVE))
	await _close(s)
	print("game length checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
