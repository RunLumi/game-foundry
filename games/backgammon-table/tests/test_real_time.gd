extends SceneTree
## The game at its real speed, with timers and the worker thread (all other tests skip both): turns
## go back and forth, a language change in the middle of the computer's turn loses nothing, and a
## game closed in the middle of that turn goes on after reopening.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Record = preload("res://scripts/record.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		push_error("FAIL: real time watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://backgammon_v1.json", "user://backgammon_v1.json.tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _open() -> Node:
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	g.instant = false
	return g


## Waits until `ready` holds, at most `seconds`. False when it never did.
func _until(ready: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not ready.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func _your_turn(g: Node) -> bool:
	return await _until(func() -> bool: return g.st["phase"] == "over" or (g.my_turn() and not g.legal_cache.is_empty()), 20.0)


func _play_turn(g: Node) -> void:
	var rolls := int(g.st["rolls"])
	while g.my_turn() and int(g.st["rolls"]) == rolls and not g.legal_cache.is_empty():
		var h := AI.hint(g.st)
		g.tap_point(int(h["from"]))
		if g.sel_from >= 0:
			g.tap_point(int(h["to"]))
		await process_frame


func _moving(g: Node) -> bool:
	return g.busy and g.st["turn"] == 1 and not g.last_cpu_steps.is_empty()


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var g := _open()
	await process_frame
	g.start_game(2)
	for i in 3:
		expect(await _your_turn(g), "turn %d comes" % i)
		await _play_turn(g)
	expect(await _until(func() -> bool: return _moving(g), 20.0), "the computer is in the middle of its turn")
	var number: int = g.game_no
	g.set_language("de")
	g.relocalize()
	expect(await _your_turn(g), "after a language change the computer finishes and you are next")
	expect(g.game_no == number and R.valid(g.st) and g.status.text != "", "the same game goes on")
	await _play_turn(g)
	expect(await _until(func() -> bool: return _moving(g), 20.0), "the computer moves again")
	g.persist()
	var rolls := int(g.st["rolls"])
	g.queue_free()
	await process_frame
	await process_frame
	g = _open()
	expect(int(g.st["rolls"]) == rolls and g.st["turn"] == 1 or g.my_turn() or g.st["turn"] == 0, "it reopens at the same throw")
	expect(await _your_turn(g), "and the computer finishes its turn")
	expect(g.last_cpu_steps.size() >= 1 and not g.rec.is_empty(), "with its moves marked and the record kept")
	var parts: float = 0.5 + g.rec["dice"] + g.rec["mine"] + g.rec["theirs"]
	expect(absf(parts - float(g.rec["p"])) < 0.0001, "the record still adds up")
	g.set_language("")
	g.queue_free()
	await process_frame
	_clean()
	print("test_real_time: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
