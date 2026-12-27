extends SceneTree
## A long play session on the Codewords scene with undo, and the save of version 1.0.1 read by the
## current game. Writes a local save and removes it at the end.

const R = preload("res://scripts/rules.gd")
const SaveFile = preload("res://scripts/save_file.gd")
const MAIN := "res://scenes/main.tscn"
const UNDO_DEPTH := 200  # main.gd UNDO_DEPTH: the history keeps the newest 200 steps
const MAX_LOGGED := 20

var failures := 0
var logged := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		if logged < MAX_LOGGED:
			logged += 1
			push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: journey watchdog")
		quit(1))
	call_deferred("run")


func _delete_save() -> void:
	if FileAccess.file_exists(SaveFile.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SaveFile.PATH))


func run() -> void:
	# Start from a clean save so level 0 opens blank and the run is deterministic.
	_delete_save()
	await _undo_stress()
	await _old_save_compat()
	_delete_save()
	print("journey checks failures=%d" % failures)
	quit(0 if failures == 0 else 1)


func _undo_stress() -> void:
	var scene = load(MAIN).instantiate()
	scene.instant = true
	root.add_child(scene)
	await process_frame
	scene.level(0)
	var p = R.LEVELS[0]
	var codes: Array = []
	for c in p["codes"]:
		if c > 0 and not c in p["givens"] and not c in codes:
			codes.append(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	var stack: Array = []  # boards before each step still in the history, oldest first
	for step in range(1000):
		# Bands: put 0.45, erase 0.15, undo 0.40.
		var roll := rng.randf()
		if roll < 0.60:
			scene.choose(codes[rng.randi() % codes.size()])
			var before: Array = scene.a.duplicate()
			if roll < 0.45:
				scene.put(char(65 + rng.randi() % 26))
			else:
				scene.put("")
			if scene.a != before:  # a change is one history step; refusals leave no step
				stack.append(before)
				if stack.size() > UNDO_DEPTH:
					stack.pop_front()
		else:
			if not stack.is_empty():
				var expected: Array = stack.pop_back()
				scene.undo()
				check(scene.a == expected, "step %d: undo did not restore the expected board" % step)
			else:
				var unchanged: Array = scene.a.duplicate()
				scene.undo()
				check(scene.a == unchanged, "step %d: undo with empty stack changed the board" % step)
		check(scene.history.size() == stack.size(), "step %d: history size %d differs from expected stack %d" % [step, scene.history.size(), stack.size()])
		check(R.valid(p, scene.a), "step %d: board is no longer valid" % step)
	scene.queue_free()
	await process_frame


func _old_save_compat() -> void:
	# A version 1.0.1 save, written by hand in the old format with exactly these keys.
	var p2 = R.LEVELS[2]
	var board: Array = R.blank(p2)
	for n in range(1, 27):
		if n in p2["codes"] and not n in p2["givens"] and p2["answer"][n] != "":
			board[n] = p2["answer"][n]
			break
	var old_state := {"level": 2, "a": board, "boards": {"0": R.LEVELS[0]["answer"]}, "solved": [0], "coach": 3, "reduced_motion": false}
	var f := FileAccess.open(SaveFile.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": old_state}))
	f.close()
	var scene = load(MAIN).instantiate()
	scene.instant = true
	root.add_child(scene)
	await process_frame
	check(scene.index == 2, "old save restores level index 2 (got %d)" % scene.index)
	check(scene.solved.has(0), "old save restores solved level 0")
	check(scene.boards.has("0"), "old save restores boards entry \"0\"")
	check(scene.a == board, "old save restores the saved board on level 2")
	scene.queue_free()
	await process_frame
