extends SceneTree
## Saves written by version 1.0.0 load unchanged: a board in progress, and a board that was already
## cleared (loading must not count it again, and winning it again must not either).
const R = preload("res://scripts/rules.gd")
const SAVE := "user://ten_pair_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(100.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: old save watchdog")
		_clean()
		print("test_old_save: %d checks, %d failures" % [checks, failures + 1])
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## The file exactly as 1.0.0 wrote it.
func _write_v1(state: Dictionary) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _drop(scene: Node) -> void:
	root.remove_child(scene)
	scene.queue_free()
	await _settle(2)


func _play_move(s: Node, m: Array) -> void:
	if int(m[0]) < 0:
		s.add_rows()
	else:
		s.tap_tile(int(m[0]))
		s.tap_tile(int(m[1]))


func _run() -> void:
	_clean()
	# 1. A board in progress.
	var full: Array = R.solve(R.deal(7)["cells"], R.WITNESS_ADDS, "top")["moves"]
	expect(bool(R.solve(R.deal(7)["cells"], R.WITNESS_ADDS, "top")["ok"]), "board 7 is clearable")
	var part: Array = full.slice(0, 4)
	_write_v1({"board_no": 7, "coach": 3, "reduced_motion": true, "boards_cleared": 12, "moves": part})
	var s := _fresh()
	await _settle(4)
	expect(s.board_no == 7, "the board number is kept")
	expect(s.st["cells"] == R.replay(7, part)["cells"], "the same cells as the saved moves")
	expect(s.can_undo(), "undo is available")
	expect(s.boards_cleared == 12, "the count stays 12 (%d)" % s.boards_cleared)
	expect(s.reduced_motion, "reduced motion stays on")
	expect(s.lang == "", "no language was saved")
	expect(s.daily_day == -1, "no daily board")
	expect(s.coach_step == 3, "the coach step is kept")
	s.undo()
	expect(s.st["cells"] == R.replay(7, part.slice(0, 3))["cells"] and s.boards_cleared == 12, "undo on a 1.0.0 save works and keeps the count")
	await _drop(s)

	# 2. A board that was already cleared when 1.0.0 saved it.
	_write_v1({"board_no": 7, "coach": 3, "reduced_motion": true, "boards_cleared": 12, "moves": full})
	var w := _fresh()
	await _settle(4)
	expect(R.won(w.st), "the cleared board loads cleared")
	expect(w.boards_cleared == 12, "loading a cleared 1.0.0 board does not add to the count (%d)" % w.boards_cleared)
	var last: Array = full.back()
	w.undo()
	expect(not R.won(w.st), "undo reopens the board")
	_play_move(w, last)
	expect(R.won(w.st), "winning again clears the board")
	expect(w.boards_cleared == 12, "winning it again does not add to the count (%d)" % w.boards_cleared)
	await _drop(w)
	_clean()
	print("test_old_save: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
