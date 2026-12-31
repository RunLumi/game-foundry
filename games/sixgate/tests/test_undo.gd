extends SceneTree
## Undo takes back your last move and nothing else: the die stays the same, no die to come
## can be seen and tried again, and the dice record is not counted twice.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("undo watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Plays (first choice) until you have at least `n` choices.
func _to_choice(s: Node, n: int = 2) -> bool:
	for _i in 3000:
		if R.is_over(s.st):
			return false
		if s.can_choose() and R.choices(s.st).size() >= n:
			return true
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
		elif not s.step():
			return false
	return false


## Takes moves back and makes them again, checking each time. Returns the new count.
func _try_moves(s: Node, done: int) -> int:
	while done < 25 and _to_choice(s):
		done += 1
		var before: Dictionary = s.st
		var options := R.choices(s.st)
		s.choose(options[0])
		expect(s.can_undo(), "a chosen move can be taken back")
		s.render()
		expect(not s.undo_btn.disabled, "and the Undo button is on")
		s.undo()
		expect(s.st["die"] == before["die"] and s.st["pos"] == before["pos"] and s.st["turn"] == before["turn"], "undo: same die, same board, same turn")
		expect(s.st["rolls"] == before["rolls"] and s.st["counts"] == before["counts"] and s.st["sixes"] == before["sixes"], "undo: no die was rolled and the record is unchanged")
		expect(s.st["log"] == before["log"] and s.can_choose() and not s.can_undo(), "undo: the game is exactly where it was")
		expect(not s.pending.is_valid() and s.busy == "", "undo: no computer step is left waiting")
		# The other choice, then the first again: the next die is the same either way.
		s.choose(options[1])
		var next_a: Dictionary = R.roll(s.st)["last"] if s.st["die"] == 0 and not R.is_over(s.st) else {}
		s.undo()
		s.choose(options[0])
		var next_b: Dictionary = R.roll(s.st)["last"] if s.st["die"] == 0 and not R.is_over(s.st) else {}
		if not next_a.is_empty() and not next_b.is_empty():
			expect(next_a["die"] == next_b["die"] and next_a["die"] == R.die_at(s.st["seed"], s.st["rolls"]), "the die to come does not depend on the move")
		# Once the next die is rolled, the move stands.
		if not R.is_over(s.st):
			if s.can_roll():
				s.roll_die()
			else:
				while s.busy == "show" and s.step():
					pass
				s.step()
			expect(not s.can_undo(), "after the next roll the move stands")
			s.render()
			expect(s.undo_btn.disabled, "and the Undo button is off")
			var kept: Array = s.st["log"].duplicate()
			s.undo()
			expect(s.st["log"] == kept, "pressing Undo then does nothing")
	return done


func _run() -> void:
	_wipe()
	root.size = Vector2i(390, 844)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await _settle(4)

	# Against computers, stepping their turns by hand.
	QaStage.reset(s, 91, ["person", "sharp", "steady", "off"], false)
	s.auto_steps = false
	expect(not s.can_undo() and s.undo_btn.disabled, "nothing to undo at the start")
	var done := 0
	for game in 6:
		if done >= 25:
			break
		QaStage.reset(s, 91 + game, ["person", "sharp", "steady", "off"], false)
		s.auto_steps = false
		done = _try_moves(s, done)
	expect(done >= 20, "enough moves were tried (%d)" % done)

	# Undo during the wait before a computer rolls drops that roll.
	QaStage.reset(s, 93, ["person", "easy", "off", "off"], false)
	s.auto_steps = false
	var found := false
	for _i in 60:
		if not _to_choice(s):
			break
		var d: int = s.st["die"]
		if d == 6:
			s.choose(R.choices(s.st)[0])
			continue
		var rolls: int = s.st["rolls"]
		s.choose(R.choices(s.st)[0])
		expect(s.busy == "wait" and s.pending.is_valid() and not s.is_person(s.st["turn"]), "the computer waits its beat before rolling")
		s.undo()
		expect(not s.step() and s.st["rolls"] == rolls and s.st["die"] == d and s.st["turn"] == 0, "after undo the computer does not roll")
		found = true
		break
	expect(found, "the wait before a computer's roll was tried")

	# Two people on one phone: the mover may undo until the other rolls.
	QaStage.reset(s, 95, ["person", "off", "person", "off"], false)
	s.auto_steps = true
	expect(_to_choice(s), "two people: a choice comes up")
	var mover: int = s.st["turn"]
	var die: int = s.st["die"]
	s.choose(R.choices(s.st)[1])
	if die != 6:
		expect(s.st["turn"] != mover and s.can_undo(), "the move can be taken back while the other has not rolled")
	s.undo()
	expect(s.st["turn"] == mover and s.st["die"] == die, "and the same die is waiting")
	s.choose(R.choices(s.st)[0])
	s.roll_die()
	expect(not s.can_undo(), "not after the next roll")

	# A saved game restored mid-undo-window keeps the rule: the move can still be taken back.
	QaStage.reset(s, 97, ["person", "off", "person", "off"], false)
	expect(_to_choice(s), "a choice to save after")
	var at: Dictionary = s.st
	s.choose(R.choices(s.st)[0])
	var again := Save.game_of(Save.clean(JSON.parse_string(JSON.stringify(s.data))))
	expect(R.can_take_back(again) and R.take_back(again)["die"] == at["die"] and R.take_back(again)["pos"] == at["pos"], "a restored game takes the move back to the same die")

	s.queue_free()
	await _settle(2)
	_wipe()
	print("undo checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
