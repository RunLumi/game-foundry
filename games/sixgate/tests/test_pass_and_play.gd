extends SceneTree
## Two people share the phone. A double tap on the die right after the turn passed from one
## person to the other must not roll the next person's die. A computer handing on, the same
## person rolling again, a new game, undo and the first roll are not held up. A game that a
## computer opened counts as in play, so replacing it asks first.
const R = preload("res://scripts/rules.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Save = preload("res://scripts/save.gd")
const MAIN := "res://scenes/main.tscn"
var checks := 0
var failures := 0
var now := 1000  # ms: the fake clock the handover guard reads


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("pass and play watchdog")
		quit(1))
	call_deferred("_run")


func _wipe() -> void:
	for p in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _run() -> void:
	_wipe()
	root.size = Vector2i(390, 844)
	var s: Node = load(MAIN).instantiate()
	root.add_child(s)
	await _settle(4)
	s.set("clock", func() -> int: return now)  # the guard reads this, so the test owns the time
	_double_tap_right_after_handover(s)
	_tap_after_the_window_rolls(s)
	_computer_between_people(s)
	_same_person_after_a_six(s)
	_new_game_and_undo_clear_the_guard(s)
	await _computer_opened_game_is_in_play(s)
	s.queue_free()
	await _settle(2)
	_wipe()
	print("pass_and_play checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Real taps, not instant: the board's moves are then shown and the guard is in force.
func _real_taps(s: Node) -> void:
	s.instant = false
	s.data["speed"] = "instant"  # no hop: a move's state is applied at once


## Plays the person's turn (roll, then the last choice, so a second token comes out) until the turn passes on.
func _pass_turn(s: Node) -> void:
	var side: int = s.st["turn"]
	for _i in 300:
		if s.st["turn"] != side or R.is_over(s.st):
			return
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st).back())
		else:
			return


func _double_tap_right_after_handover(s: Node) -> void:
	QaStage.reset(s, 71, ["person", "person", "off", "off"], false)
	_real_taps(s)
	now = 1000
	_pass_turn(s)
	expect(s.st["turn"] == 1 and s.is_person(1) and s.st["die"] == 0, "the turn passed to the other person")
	var before: Dictionary = s.st.duplicate(true)
	var status: String = s.status.text
	now += 100
	s.roll_die()  # the second tap of a double tap, a tenth of a second later
	expect(s.st == before, "a tap 0.1 s after the handover changes nothing")
	expect(s.warn == "" and s.status.text == status, "and shows no warning or new status line")


func _tap_after_the_window_rolls(s: Node) -> void:
	var rolls: int = s.st["rolls"]
	now += 700  # 0.8 s after the handover
	s.roll_die()
	expect(s.st["rolls"] == rolls + 1, "a tap 0.8 s after the handover rolls the other person's die")


## A computer between two people: a fast one has played before the second tap of a double tap.
## With one person at the table a computer's turn never holds that person up.
func _computer_between_people(s: Node) -> void:
	QaStage.reset(s, 72, ["person", "steady", "person", "off"], false)  # instant: the computer plays on
	now = 2000
	_pass_turn(s)
	expect(s.st["turn"] == 2 and s.is_person(2), "the computer played on to the other person")
	_real_taps(s)
	var rolls: int = s.st["rolls"]
	now += 300
	s.roll_die()
	expect(s.st["rolls"] == rolls, "a double tap is ignored although a computer played in between")
	now += 400
	s.roll_die()
	expect(s.st["rolls"] == rolls + 1, "0.7 s after the turn came the other person rolls")
	QaStage.reset(s, 72, ["person", "steady", "off", "off"], false)
	for _i in 40:  # until the computer has had a turn
		if s.st["counts"][1] != [0, 0, 0, 0, 0, 0] and s.can_roll():
			break
		if s.can_roll():
			s.roll_die()
		else:
			s.choose(R.choices(s.st)[0])
	expect(s.st["turn"] == 0 and s.can_roll(), "alone against the computer: your turn again")
	_real_taps(s)
	rolls = s.st["rolls"]
	s.roll_die()
	expect(s.st["rolls"] == rolls + 1, "and you roll at once")


## A six keeps the turn with the same person: a second tap in that moment is not a handover.
func _same_person_after_a_six(s: Node) -> void:
	for seed_no in range(80, 400):
		QaStage.reset(s, seed_no, ["person", "person", "off", "off"], false)
		s.roll_die()
		if s.st["last"].get("die", 0) != 6 or not s.can_choose():
			continue
		s.choose(R.choices(s.st).back())
		if s.st["turn"] == 0 and s.can_roll():
			_real_taps(s)
			now = 3000
			var rolls: int = s.st["rolls"]
			s.roll_die()
			expect(s.st["rolls"] == rolls + 1, "after a six the same person rolls again at once")
		else:
			expect(false, "set-up: a six keeps the turn with the same person")
		return
	expect(false, "set-up: a first roll of six for the first person")


## A new game and an undo both clear the guard: the next roll is not held up.
func _new_game_and_undo_clear_the_guard(s: Node) -> void:
	QaStage.reset(s, 73, ["person", "person", "off", "off"], false)
	_real_taps(s)
	now = 4000
	_pass_turn(s)
	s.new_game()
	var rolls: int = s.st["rolls"]
	s.roll_die()
	expect(s.st["rolls"] == rolls + 1, "the first roll of a new game is not held up")
	for seed_no in range(90, 400):
		QaStage.reset(s, seed_no, ["person", "person", "off", "off"], false)
		_real_taps(s)
		for _k in 12:
			# Each pass is a second later than the last, so only the handover itself is in the window.
			now += 1000
			var mover: int = s.st["turn"]
			_pass_turn(s)
			if R.is_over(s.st):
				break
			if not s.can_undo():
				continue
			s.undo()
			expect(s.st["turn"] == mover and s.can_choose(), "undo gives the turn back to the person who moved, with the same die to play")
			var logged: int = s.st["log"].size()
			s.choose(R.choices(s.st).back())
			expect(s.st["log"].size() == logged + 1, "and that person can play at once after undo")
			if s.st["turn"] != mover and s.can_roll():
				var made: int = s.st["rolls"]
				now += 100
				s.roll_die()
				expect(s.st["rolls"] == made, "the move made again hands the phone on, so a double tap is ignored")
			else:
				expect(false, "set-up: the move made again passes the turn")
			return
	expect(false, "set-up: a move that can be taken back")


## A computer opened the game: it is in play, so replacing it asks first.
func _computer_opened_game_is_in_play(s: Node) -> void:
	QaStage.reset(s, 74, ["person", "steady", "off", "off"], false)
	s.data["game_no"] = 1
	s.new_game()  # game 2 starts with the computer; it plays on to the person
	expect(s.st["first"] == 1 and s.is_person(s.st["turn"]), "the computer opened the game and the person is up")
	expect(s.in_play(), "a game a computer has rolled in is in play")
	var log: Array = s.st["log"].duplicate()
	s.set_up({"blocks": true}, false, "BlocksToggle", true)
	await _settle()
	expect(s.sheet_layer.find_child("RestartSheet", true, false) != null and s.st["log"] == log, "a computer-opened game asks before it is replaced")
	var keep := s.sheet_layer.find_child("RestartNo", true, false) as Button
	if keep != null:
		keep.pressed.emit()
	await _settle()
	expect(s.st["log"] == log, "Keep playing keeps the computer-opened game")
	QaStage.reset(s, 75, ["person", "steady", "off", "off"], false)
	expect(not s.in_play(), "a fresh game nobody has rolled in is not in play")
