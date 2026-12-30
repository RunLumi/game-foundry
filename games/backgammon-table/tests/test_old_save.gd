extends SceneTree
## Saves written by 1.0.0 open in this version: the game goes on, score and settings stay, the
## level becomes the closest of the four, and nothing is claimed about turns nobody recorded.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const SAVE := "user://backgammon_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _open(state: Dictionary) -> Node:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	for i in 4:
		await process_frame
	return g


func _run() -> void:
	var st := R.new_game(12)
	for i in 6:
		for s in R.plays(st)[0]["steps"]:
			st = R.apply_step(st, s)
		st = R.roll(R.end_turn(st))
	while st["turn"] != 0 or R.legal(st).size() < 2:
		for s in R.plays(st)[0]["steps"]:
			st = R.apply_step(st, s)
		st = R.roll(R.end_turn(st))
	for old in 3:
		var g: Node = await _open({"game_no": 12, "scores": [4, 7], "coach": 3, "reduced_motion": true, "level": old,
			"auto_move": false, "gammon_double": true, "games_played": 11, "games_won": 4, "game": {"state": st, "undo": []}})
		expect(R.key(g.st) == R.key(st) and g.game_no == 12, "the game goes on")
		expect(g.scores == [4, 7] and g.games_played == 11 and g.games_won == 4, "score and games stay")
		expect(g.reduced_motion and not g.auto_move and g.gammon_double and g.lang == "", "settings stay")
		expect(g.level == Save.FROM_1_0[old], "level %d of 1.0.0 becomes %d" % [old, g.level])
		expect(g.rec.is_empty() and g.practice == "", "no breakdown is made up for a game begun before")
		g.qa_play_game()
		for i in 3:
			await process_frame
		expect(g.st["phase"] == "over" and g.games_played == 12, "it can be finished and counts")
		expect(g.sheets.page == "result" and g.sheet_layer.find_child("WhatDecided", true, false) == null, "its result shows no breakdown")
		g.new_game()
		expect(not g.rec.is_empty(), "the next game has one")
		g.persist()
		g.queue_free()
		await process_frame
		var again: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(again)
		await process_frame
		expect(again.level == Save.FROM_1_0[old], "the new level is kept")
		again.queue_free()
		await process_frame
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("test_old_save checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
