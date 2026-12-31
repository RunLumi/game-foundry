extends SceneTree
## Close the app at any moment and the game is still there: before a roll, after a roll with
## the move still to choose, while a computer's turn waits, and after the end.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const MAIN := "res://scenes/main.tscn"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("save watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _open() -> Node:
	var s: Node = load(MAIN).instantiate()
	root.add_child(s)
	await _settle(4)
	return s


func _close(s: Node) -> void:
	s.queue_free()
	await _settle(2)


func _same(a: Dictionary, b: Dictionary) -> bool:
	return a["pos"] == b["pos"] and a["turn"] == b["turn"] and a["die"] == b["die"] and a["sixes"] == b["sixes"] \
		and a["rolls"] == b["rolls"] and a["counts"] == b["counts"] and a["seed"] == b["seed"] and a["log"] == b["log"]


func _run() -> void:
	_wipe()
	root.size = Vector2i(390, 844)
	var s: Node = await _open()
	var seed_first: int = s.st["seed"]
	await _close(s)
	s = await _open()
	expect(s.st["seed"] == seed_first and s.st["rolls"] == 0, "a game nobody has touched is the same game after a restart")

	# After a roll, with the move still to choose.
	QaStage.reset(s, 111, ["person", "steady", "sharp", "off"], false)
	for _i in 400:
		if s.can_choose() and R.choices(s.st).size() >= 2:
			break
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
	expect(s.can_choose() and s.st["die"] > 0, "set-up: a rolled die waits for your move")
	var mid: Dictionary = s.st
	await _close(s)
	s = await _open()
	expect(_same(s.st, mid), "mid-turn: the same die and the same board come back")
	expect(s.can_choose() and s.cards.size() == R.choices(mid).size() and s.die_btn.value == mid["die"], "mid-turn: the die shows its face and the choices are offered again")
	expect(s.data["seats"] == ["person", "steady", "sharp", "off"] and s.chips.size() == 3, "the table comes back with it")
	s.choose(R.choices(s.st)[0])
	expect(s.st["log"].size() > mid["log"].size(), "and the game goes on")

	# While a computer's step waits.
	QaStage.reset(s, 113, ["person", "steady", "off", "off"], false)
	s.auto_steps = false
	for _i in 400:
		if s.busy == "wait" and not s.is_person(s.st["turn"]) and s.st["die"] > 0:
			break
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
		else:
			s.step()
	expect(not s.is_person(s.st["turn"]) and s.st["die"] > 0, "set-up: a computer has rolled and not yet moved")
	var waiting: Dictionary = s.st
	await _close(s)
	s = await _open()
	expect(s.st["log"].slice(0, waiting["log"].size()) == waiting["log"] and s.st["log"].size() > waiting["log"].size(), "a computer's turn that was cut off is finished after the restart")
	expect(s.my_turn() or R.is_over(s.st), "and it is your turn again")

	# After the end: the result comes back and the game is not counted twice.
	s.qa_mode("lose")
	await _settle(4)
	var finished: int = s.data["finished"]
	var over: Dictionary = s.st
	expect(R.is_over(over) and s.data["counted"], "set-up: a finished, counted game")
	await _close(s)
	s = await _open()
	await _settle(3)
	expect(_same(s.st, over) and s.data["finished"] == finished, "a finished game comes back and is counted once")
	expect(s.sheet_layer.find_child("ResultSheet", true, false) != null, "with its result")
	(s.sheet_layer.find_child("PlayAgain", true, false) as Button).pressed.emit()
	await _settle()
	expect(not R.is_over(s.st) and s.st["seed"] != over["seed"], "Play again starts a fresh game with fresh dice")

	# A damaged file starts a clean game instead of stopping the app.
	await _close(s)
	var f := FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"state\": {\"seats\": [\"person\", \"steady\", \"off\", \"off\"], \"game\": {\"cfg\": {\"seed\": 3, \"active\": [true, true, false, false], \"n\": 4, \"blocks\": false, \"head\": true, \"first\": 0}, \"log\": [9, 9, 9, 2, 2]}}}")
	f.close()
	s = await _open()
	expect(not R.is_over(s.st) and s.st["rolls"] == 0 and s.can_roll(), "a save with an illegal step opens a fresh game")
	await _close(s)
	f = FileAccess.open(Save.PATH, FileAccess.WRITE)
	f.store_string("not json at all")
	f.close()
	s = await _open()
	expect(s.can_roll() and s.data["seats"] == Save.defaults()["seats"], "a file that is not a save opens the first game")
	await _close(s)
	_wipe()
	print("save resume checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
