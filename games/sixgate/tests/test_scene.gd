extends SceneTree
## The real scene, played through the same calls a tap makes: first screen and coach, the
## die that always answers, previews that match the rules, auto-move, hints, the computers'
## turns step by step, whole games, records, restart question, backup, pace and bad saves.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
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
	create_timer(240.0).timeout.connect(func() -> void:
		push_error("scene watchdog")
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


func _run() -> void:
	_wipe()
	root.size = Vector2i(390, 844)
	var s: Node = await _open()
	_first_screen(s)
	_coach(s)
	_die_answers(s)
	_previews(s)
	_auto_move(s)
	_hints(s)
	await _help_shows_record(s)
	_computers_step(s)
	_whole_games(s)
	await _restart_asks(s)
	await _backup(s)
	_pace_changes_nothing(s)
	await _close(s)
	_bad_saves()
	_wipe()
	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _first_screen(s: Node) -> void:
	expect(s.sheet_layer.get_child_count() == 0, "no sheet, splash or question before play")
	expect(not R.is_over(s.st) and s.st["rolls"] == 0, "a fresh game is on the board")
	expect(s.can_roll() and s.st["turn"] == 0, "you roll first in the first game")
	expect(s.status.text == "Tap the die to roll.", "the coach starts with the die: %s" % s.status.text)
	expect(s.die_btn.is_visible_in_tree() and not s.die_btn.disabled and s.die_btn.size.x >= 44 and s.die_btn.size.y >= 44, "the die is a button of at least 44 pt")
	expect(s.die_btn.accessibility_name == "Roll the die", "the die says what it does")
	expect(s.st["n"] == 2 and s.st["head"] and s.st["active"] == [true, true, true, true], "the first game is a quick one for four with a token out")
	expect(s.chips.size() == 4, "one chip for each side")


func _coach(s: Node) -> void:
	QaStage.reset(s, 11, ["person", "steady", "steady", "steady"], true)
	s.data["coach"] = 0
	s.data["auto"] = false
	s.render()
	expect(s.status.text == Palette.COACH["roll"], "step one: the die")
	s.roll_die()
	expect(int(s.data["coach"]) & 1 == 1, "rolling ticks step one")
	# Play until you have a real choice to make with the coach's second step still open.
	var guard := 0
	while not s.can_choose() and guard < 50:
		guard += 1
		if s.can_roll():
			s.roll_die()
	expect(s.can_choose() and s.status.text == Palette.COACH["move"], "step two: the halo and the badge (%s)" % s.status.text)
	s.choose(R.choices(s.st)[0])
	expect(int(s.data["coach"]) & 2 == 2, "moving a token ticks step two")
	# Step three shows on your roll while a token is still in the yard and nothing else is said.
	var seen := false
	guard = 0
	while guard < 400 and not R.is_over(s.st) and int(s.data["coach"]) & 4 == 0:
		guard += 1
		if s.can_roll():
			seen = seen or s.status.text == Palette.COACH["gate"]
			s.roll_die()
		elif s.can_choose():
			var enters := R.choices(s.st).filter(func(t: int) -> bool: return R.preview(s.st, t)["kind"] == "enter")
			s.choose(enters[0] if not enters.is_empty() else R.choices(s.st)[0])
	expect(seen, "step three: only a six opens your gate")
	expect(int(s.data["coach"]) == Palette.COACH_DONE, "bringing a token through the gate ticks step three")
	s.render()
	expect(not s.status.text in Palette.COACH.values(), "the coach is silent once all three are done")


func _die_answers(s: Node) -> void:
	QaStage.reset(s, 21, ["person", "steady", "off", "off"], false)
	s.auto_steps = false
	# Play until a computer is to roll and waits for its beat.
	var guard := 0
	while guard < 200 and not (s.busy == "wait" and not s.is_person(s.st["turn"])):
		guard += 1
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
		else:
			s.step()
	var rolls: int = s.st["rolls"]
	s.roll_die()
	expect(s.st["rolls"] == rolls and s.status.text == "Wait: Bay is playing.", "the die answers during a computer's turn: %s" % s.status.text)
	while not s.my_turn() and s.step():
		pass
	guard = 0
	while guard < 200 and not s.can_choose():
		guard += 1
		if s.can_roll():
			s.roll_die()
		while not s.my_turn() and s.step():
			pass
	rolls = s.st["rolls"]
	s.roll_die()
	expect(s.st["rolls"] == rolls and s.status.text == "Already rolled. Move a token with a halo.", "a second roll is refused with a reason: %s" % s.status.text)
	s.auto_steps = true
	while s.step():
		pass


func _previews(s: Node) -> void:
	s.qa_mode("choose")
	expect(s.can_choose(), "the staged game waits for your choice")
	var choices := R.choices(s.st)
	expect(s.cards.size() == choices.size() and s.board.previews.size() == choices.size(), "one card and one preview for each choice (%d)" % choices.size())
	for i in choices.size():
		var pv := R.preview(s.st, choices[i])
		expect(s.cards[i].token == choices[i] and s.cards[i].kind == pv["kind"], "card %d shows what the rules say: %s" % [i, pv["kind"]])
		expect(s.cards[i].size.x >= 43.5 and s.cards[i].size.y >= 43.5 and not s.cards[i].accessibility_name.is_empty(), "card %d is a named button of 44 pt" % i)
		var spot: Button = s.board.spots[s.st["turn"]][choices[i]]
		expect(not spot.disabled and spot.size.x >= 43.5 and spot.size.y >= 43.5, "the token itself is a 44 pt target")
		expect(spot.accessibility_name.contains(s.board.kind_words(pv["kind"])), "the token says what moving it does: %s" % spot.accessibility_name)
	for side in 4:
		for t in s.st["pos"][side].size():
			var b: Button = s.board.spots[side][t]
			expect(b.disabled == not (side == s.st["turn"] and t in R.legal(s.st)), "only tokens that may move can be tapped")
	# A tap on the token and a tap on its card do the same thing.
	var before: Dictionary = s.st
	s.board.spots[s.st["turn"]][choices[0]].pressed.emit()
	var by_token: Array = s.st["pos"].duplicate(true)
	s.qa_mode("choose")
	expect(s.st["pos"] == before["pos"], "the stage is the same game again")
	s.cards[0].pressed.emit()
	expect(s.st["pos"] == by_token, "card and token make the same move")
	s.qa_mode("capture")
	var kinds: Array = s.cards.map(func(c: Node) -> String: return c.kind)
	expect("capture" in kinds, "a capture on offer is shown as one: %s" % [kinds])
	var card: Node = s.cards[kinds.find("capture")]
	var victims: Array = R.preview(s.st, card.token)["captured"]
	card.pressed.emit()
	expect(s.st["pos"][victims[0][0]][victims[0][1]] == R.YARD, "taking it sends the token to its yard")
	expect(s.note == "You sent %s back to the yard." % s.side_name(victims[0][0]), "and the line says so: %s" % s.note)


func _auto_move(s: Node) -> void:
	for auto in [true, false]:
		QaStage.reset(s, 31, ["person", "steady", "off", "off"], false)
		s.data["auto"] = auto
		# With one token out and no six, the first roll has a single choice.
		var guard := 0
		while guard < 60 and not (s.can_roll() and R.die_at(s.st["seed"], s.st["rolls"]) != 6 and s.st["pos"][0].filter(func(p: int) -> bool: return p >= 0 and p < 50).size() == 1):
			guard += 1
			QaStage.reset(s, 31 + guard, ["person", "steady", "off", "off"], false)
			s.data["auto"] = auto
		var log_size: int = s.st["log"].size()
		s.roll_die()
		if auto:
			expect(s.st["log"].size() >= log_size + 2 and s.st["log"][log_size + 1] != R.ROLL, "one choice plays itself")
			expect(not s.can_undo(), "a move that played itself is not taken back")
		else:
			expect(s.can_choose() and s.st["log"].size() == log_size + 1 and s.cards.size() == 1, "with the option off the game waits for the tap")


func _hints(s: Node) -> void:
	s.qa_mode("choose")
	expect(s.hint_token == -1 and s.why_text == "", "no hint to begin with")
	expect(not s.hint_btn.disabled, "Hint is on when you have a move to choose")
	s.hint()
	var h := AI.hint(s.st)
	expect(s.hint_token == h["token"] and s.hint_token in R.legal(s.st), "the hint is a legal move")
	expect(s.why_text != "" and s.why_text.split(" ").size() <= 16, "its reason is one short sentence: %s" % s.why_text)
	expect(s.status.text == "Try the dashed ring. Tap ? for why.", "the status points to the mark and the reason")
	expect(s.cards.any(func(c: Node) -> bool: return c.hinted), "the card of the hinted move is marked")
	s.choose(s.hint_token)
	expect(s.hint_token == -1, "the hint goes when you move")
	s.qa_mode("roll")
	expect(s.hint_btn.disabled, "no hint before the die is rolled")


func _help_shows_record(s: Node) -> void:
	s.qa_mode("roll")
	s.sheets.open_help()
	await _settle()
	var rec: Control = s.sheets.help_sheet().find_child("DiceRecord", true, false)
	expect(rec != null and rec.is_visible_in_tree(), "the help sheet shows the dice record")
	var total := 0
	for side in 4:
		for f in 6:
			total += s.st["counts"][side][f]
	expect(total == s.st["rolls"] and total >= 40, "the record holds every roll of the game (%d)" % total)
	expect(rec.accessibility_name.contains("sixes %d" % s.st["counts"][0][5]) and rec.accessibility_name.begins_with("You:"), "and reads it out: %s" % rec.accessibility_name)
	s.sheets.close_and_return()


func _computers_step(s: Node) -> void:
	QaStage.reset(s, 41, ["person", "easy", "steady", "sharp"], false)
	s.auto_steps = false
	var bot_moves := 0
	var guard := 0
	while bot_moves < 60 and guard < 4000 and not R.is_over(s.st):
		guard += 1
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(R.choices(s.st)[0])
		else:
			var before: Dictionary = s.st
			var was: String = s.busy
			expect(was in ["wait", "show"] or R.is_over(s.st), "a computer's turn is a waiting step (%s)" % was)
			if not s.step():
				break
			if s.st["last"]["kind"] == "move" and s.st["log"].size() > before["log"].size() and not s.is_person(s.st["last"]["side"]):
				bot_moves += 1
				expect(not s.trails.is_empty() and s.trails[-1]["side"] == s.st["last"]["side"], "the computer's move is drawn as a trail")
	expect(bot_moves >= 60, "the computers played (%d moves)" % bot_moves)
	expect(s.trails.size() <= 6, "the trails stay few")
	s.auto_steps = true
	while s.step():
		pass
	# Your own roll clears them: the marks of your choices then have the board to themselves.
	var guard2 := 0
	while not s.can_roll() and guard2 < 50 and not R.is_over(s.st):
		guard2 += 1
		if s.can_choose():
			s.choose(R.choices(s.st)[0])
	if s.can_roll():
		s.roll_die()
		expect(s.trails.all(func(t: Dictionary) -> bool: return not s.is_person(t["side"])), "after your roll no trail of yours is drawn")


func _play_out(s: Node, level: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var guard := 0
	while not R.is_over(s.st) and guard < 40000:
		guard += 1
		if s.can_roll():
			s.roll_die()
		elif s.can_choose():
			s.choose(AI.choose(s.st, level, rng))
		elif not s.step():
			break


func _whole_games(s: Node) -> void:
	s.data["records"] = {"solo_played": 0, "solo_won": 0, "shared_played": 0}
	s.data["finished"] = 0
	var set_ups := [
		[["person", "steady", "steady", "steady"], true, false, true],
		[["person", "off", "sharp", "off"], false, false, false],
		[["person", "person", "off", "easy"], true, true, true],
		[["sharp", "person", "easy", "person"], false, true, true],
		[["off", "easy", "person", "off"], true, false, false],
	]
	var solo := 0
	var shared := 0
	var won := 0
	for i in set_ups.size():
		var u: Array = set_ups[i]
		QaStage.reset(s, 500 + i, u[0], u[1], u[2], u[3])
		s.data["auto"] = i % 2 == 0
		_play_out(s, "sharp")
		expect(R.is_over(s.st), "game %d ends" % i)
		expect(s.data["counted"], "game %d is counted" % i)
		var people: int = u[0].count("person")
		solo += 1 if people == 1 else 0
		shared += 1 if people > 1 else 0
		won += 1 if people == 1 and u[0][R.winner(s.st)] == "person" else 0
		expect(s.status.text == s.result_text() and s.status.text.split(" ").size() <= 4, "game %d: the status is the result: %s" % [i, s.status.text])
		expect(not s.can_undo() and s.hint_btn.disabled and s.cards.is_empty(), "game %d: nothing to undo, hint or move after the end" % i)
		s.roll_die()
		expect(s.sheet_layer.find_child("ResultSheet", true, false) != null, "game %d: the die opens the result after the end" % i)
		s.sheets.close_sheets()
	var r: Dictionary = s.data["records"]
	expect(r["solo_played"] == solo and r["shared_played"] == shared and r["solo_won"] == won, "the records count them: %s" % [r])
	expect(s.data["finished"] == set_ups.size(), "five finished games")
	expect(not s.review.maybe_request_review(1, true), "no review request without the native plugin and three days")
	# Who starts moves on by one seat each game.
	QaStage.reset(s, 1, ["person", "steady", "steady", "off"], true)
	var firsts: Array = [s.st["first"]]
	for _i in 3:
		s.new_game()
		firsts.append(s.st["first"])
	expect(firsts == [0, 1, 2, 0], "the start moves round the table: %s" % [firsts])


func _restart_asks(s: Node) -> void:
	QaStage.reset(s, 61, ["person", "steady", "off", "off"], false)
	s.set_up({"quick": true}, false, "QuickToggle", true)
	expect(s.st["n"] == 2 and s.sheet_layer.find_child("RestartSheet", true, false) == null, "before you have rolled, a change just starts again")
	s.roll_die()
	var log: Array = s.st["log"].duplicate()
	s.set_up({"blocks": true}, false, "BlocksToggle", true)
	await _settle()
	expect(s.sheet_layer.find_child("RestartSheet", true, false) != null and s.st["log"] == log and not s.data["blocks"], "a game in play asks first")
	(s.sheet_layer.find_child("RestartNo", true, false) as Button).pressed.emit()
	await _settle()
	expect(s.st["log"] == log and s.sheet_layer.find_child("MenuSheet", true, false) != null, "Keep playing keeps it and goes back to the menu")
	s.set_up({"blocks": true}, false, "BlocksToggle", true)
	await _settle()
	(s.sheet_layer.find_child("RestartYes", true, false) as Button).pressed.emit()
	await _settle()
	expect(s.data["blocks"] and s.st["blocks"] and s.st["rolls"] <= 3 and s.sheet_layer.get_child_count() == 0, "Start a new game starts it with the change")
	# Players: a table needs two sides and a person.
	s.sheets.open_players()
	await _settle()
	(s.sheet_layer.find_child("Seat0_off", true, false) as Button).pressed.emit()
	await _settle()
	expect((s.sheet_layer.find_child("PlayersStart", true, false) as Button).disabled, "no person at the table: Start is off")
	expect((s.sheet_layer.find_child("PlayersLine", true, false) as Label).text == "Choose at least two sides, and at least one person.", "and the sheet says why")
	(s.sheet_layer.find_child("Seat2_person", true, false) as Button).pressed.emit()
	await _settle()
	(s.sheet_layer.find_child("Seat3_sharp", true, false) as Button).pressed.emit()
	await _settle()
	var start := s.sheet_layer.find_child("PlayersStart", true, false) as Button
	expect(not start.disabled, "a person and two computers: Start is on")
	start.pressed.emit()
	await _settle()
	expect(s.data["seats"] == ["off", "steady", "person", "sharp"] and s.st["active"] == [false, true, true, true], "the new table is seated")
	expect(s.chips.size() == 3 and s.chips.map(func(c: Node) -> int: return c.side) == [1, 2, 3], "and the chips show it")
	expect(s.sheet_layer.get_child_count() == 0, "the sheet is closed")


func _backup(s: Node) -> void:
	QaStage.reset(s, 71, ["person", "sharp", "off", "off"], false)
	s.roll_die()
	var text := Save.backup(s.data)
	var kept: Dictionary = s.st
	expect(text.contains("\"game\": \"Sixgate\"") and text.contains("\n"), "the backup is readable text")
	QaStage.reset(s, 72, ["person", "easy", "easy", "easy"], true)
	expect(s.adopt_backup(text), "a backup is taken back")
	await _settle()
	expect(s.st["pos"] == kept["pos"] and s.st["die"] == kept["die"] and s.st["seed"] == kept["seed"] and s.data["seats"] == ["person", "sharp", "off", "off"], "it brings the game back, also mid-turn")
	expect(s.chips.size() == 2, "and its table")
	expect(not s.adopt_backup("{\"game\": \"Millpond\", \"version\": 1, \"state\": {}}"), "another game's backup is refused")
	expect(not s.adopt_backup("hello") and not s.adopt_backup(""), "text that is no backup is refused")
	expect(s.st["seed"] == kept["seed"], "and nothing was replaced")


## The pace is only how fast things are shown: the same seed and the same taps give the
## same game at every speed.
func _pace_changes_nothing(s: Node) -> void:
	var logs: Array = []
	for speed in Palette.SPEEDS:
		QaStage.reset(s, 81, ["person", "sharp", "steady", "easy"], true)
		s.data["speed"] = speed
		_play_out(s, "steady")
		logs.append(s.st["log"].duplicate())
	expect(logs[0] == logs[1] and logs[1] == logs[2] and logs[0].size() > 50, "Calm, Brisk and Instant play the same game")
	s.data["speed"] = "brisk"


func _bad_saves() -> void:
	var d := Save.defaults()
	for junk in [null, 3, "x", [], {"seats": ["person"]}, {"seats": ["off", "off", "off", "person"]}, {"seats": ["easy", "easy", "easy", "easy"]},
			{"game": {"cfg": {"seed": 1}, "log": []}}, {"game": {"cfg": "x", "log": 3}}, {"speed": 7, "look": "pink", "lang": "xx", "coach": 99, "finished": -4},
			{"records": {"solo_played": 2, "solo_won": 9, "shared_played": 1.5}}]:
		var c := Save.clean(junk)
		expect(Save.seats_ok(c["seats"]) and c["speed"] in Palette.SPEEDS and c["look"] in Palette.LOOKS and c["lang"] == "" and c["game"].is_empty()
			and int(c["coach"]) <= Palette.COACH_DONE and int(c["finished"]) >= 0, "damaged data falls back to defaults: %s" % [junk])
		expect(c["records"]["solo_won"] <= c["records"]["solo_played"] and c["records"]["shared_played"] is int, "impossible records are thrown out")
	# A saved game that does not fit the saved table is not shown.
	var st := R.roll(R.new_game(5, [true, true, false, false], 4, false, true, 0))
	var raw := {"seats": ["person", "steady", "steady", "steady"], "game": {"cfg": R.config(st), "log": st["log"]}}
	expect(Save.clean(raw)["game"].is_empty(), "a game for another table is dropped")
	raw["seats"] = ["person", "steady", "off", "off"]
	raw["quick"] = false
	expect(Save.clean(raw)["game"]["log"] == st["log"], "a game that fits is kept")
	raw["game"]["log"] = [R.ROLL, 3, 3, 3]
	expect(Save.clean(raw)["game"].is_empty(), "a game with an illegal step is dropped")
	raw["game"]["log"] = st["log"]
	raw["counted"] = true
	expect(not Save.clean(raw)["counted"], "only a finished game can have been counted")
	expect(d["seats"] == ["person", "steady", "steady", "steady"] and d["quick"] and d["head"] and d["auto"] and not d["blocks"], "the defaults are the first game")
