extends SceneTree
## "What decided it", checked as arithmetic on the real scene and on simulated games:
##   the three numbers always add up to the result; the costliest move is the real one and can
##   be played on from; with the sides exchanged each side gets exactly the other's throws;
##   practice games never count; all dice are even and unlinked; damaged records are dropped.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Judge = preload("res://scripts/judge.gd")
const Record = preload("res://scripts/record.gd")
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
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("FAIL: record watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Judge.load_weights()
	_arithmetic()
	_exchanged_dice()
	_even_dice()
	_damaged()
	await _on_the_table()
	await _left_mid_turn()
	await _true_sentence()
	_clean()
	print("test_record: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Blurred players make slips; the split still has to add up, turn by turn.
func _arithmetic() -> void:
	for number in range(1, 13):
		var st := R.new_game(number)
		var rec := Record.fresh()
		var most := 0.0
		while st["phase"] != "over":
			if st["phase"] == "roll":
				st = R.roll(st)
			var side: int = st["turn"]
			var before := st
			var list := AI.ranked(st)
			for s in AI.choose(st, number % 3, list):
				st = R.apply_step(st, s)
			var played := Judge.value(st["b"][side], st["b"][1 - side])
			expect(float(list[0]["v"]) >= played - 0.000001, "no play beats the first of the list")
			if side == 0:
				most = maxf(most, float(list[0]["v"]) - played)
			rec = Record.add(rec, side, float(list[0]["v"]), played, before, list[0]["steps"])
			if st["phase"] != "over":
				st = R.end_turn(st)
		var end := 1.0 if st["winner"] == 0 else 0.0
		expect(absf(0.5 + rec["dice"] + rec["mine"] + rec["theirs"] - end) < 0.0001, "game %d: the parts make the result" % number)
		var n := Record.shares(rec)
		expect(n[0] + n[1] + n[2] == (50 if end == 1.0 else -50), "game %d: the whole numbers do too %s" % [number, n])
		expect(n[1] <= 0 and n[2] >= 0, "your slips cost you, the computer's help you")
		expect(most < Record.WORTH or is_equal_approx(rec["worst"]["loss"], most), "the costliest move is the costliest")
		var again: Dictionary = Record.parse(JSON.parse_string(JSON.stringify(rec)))
		expect(not again.is_empty() and Record.shares(again) == n and again["worst"].is_empty() == rec["worst"].is_empty(), "a record survives saving")


func _throws(number: int, swapped: bool, turns: int) -> Array:
	var st := R.new_game(number, swapped)
	var out := [[], []]
	for i in turns:
		if st["phase"] == "roll":
			st = R.roll(st)
		out[st["turn"]].append(st["dice"].duplicate())
		st = R.end_turn(st)
	return out


func _exchanged_dice() -> void:
	for number in range(1, 200):
		var first := _throws(number, false, 40)
		var second := _throws(number, true, 40)
		expect(first[0] == second[1] and first[1] == second[0], "game %d: every throw changes sides, in order" % number)


## 60,000 throws from 1,500 games: faces, doubles, both sides, and one throw to the next.
func _even_dice() -> void:
	var faces := [[0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0]]
	var doubles := [0, 0]
	var throws := [0, 0]
	var follow: Array = []
	follow.resize(36)
	follow.fill(0)
	for number in range(1, 1501):
		var last := 0
		for n in range(5, 45):
			var d := R.roll_at(number, n)
			faces[n % 2][d[0] - 1] += 1
			faces[n % 2][d[1] - 1] += 1
			throws[n % 2] += 1
			doubles[n % 2] += 1 if d[0] == d[1] else 0
			if last > 0:
				follow[(last - 1) * 6 + d[0] - 1] += 1
			last = d[1]
	for side in 2:
		var x := _chi(faces[side])
		expect(x < 20.5, "side %d: faces are even (chi-square %.1f, 5 degrees)" % [side, x])
		var share: float = doubles[side] / float(throws[side])
		expect(absf(share - 1.0 / 6.0) < 0.0086, "side %d: one throw in six is a double (%.4f)" % [side, share])
	expect(_chi(follow) < 66.6, "no die depends on the one before (chi-square %.1f, 35 degrees)" % _chi(follow))
	print("faces %s doubles %s of %s follow %.1f" % [faces, doubles, throws, _chi(follow)])


func _chi(counts: Array) -> float:
	var total: float = counts.reduce(func(a: int, b: int) -> int: return a + b, 0)
	var want := total / counts.size()
	var x := 0.0
	for c in counts:
		x += (c - want) * (c - want) / want
	return x


func _damaged() -> void:
	var good := Record.fresh()
	for bad in [null, 7, "x", [], {}, {"p": 0.5}, {"p": "a", "turns": 1, "dice": 0, "mine": 0, "theirs": 0},
			{"p": 0.9, "turns": 1, "dice": 0.0, "mine": 0.0, "theirs": 0.0}]:
		expect(Record.parse(bad).is_empty(), "a damaged record is dropped: %s" % [bad])
	good["worst"] = {"loss": 0.2, "turn": 3, "state": {"b": 1}, "steps": [{"from": 1}]}
	expect(Record.parse(good)["worst"].is_empty(), "a damaged turn is dropped, the rest stays")
	good["worst"] = {"loss": 0.2, "turn": 3, "state": R.new_game(2), "steps": [{"from": 3, "to": 1, "die": 2}]}
	expect(Record.parse(good)["worst"].is_empty(), "an impossible stronger move is dropped")
	for bad in [null, 3, [], [[1], [2]], [[0, 0, 0, 0, 0, 0, 0, "x"], [0, 0, 0, 0, 0, 0, 0, 0]], [[-1, 0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 0]]]:
		expect(Record.parse_dice(bad) == Record.no_dice(), "a damaged dice count starts again: %s" % [bad])


func _on_the_table() -> void:
	_clean()
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.size = Vector2i(414, 896)
	root.add_child(g)
	await _settle(4)
	g.qa_mode("lost")
	await _settle(3)
	expect(g.st["phase"] == "over" and g.st["winner"] == 1 and g.practice == "", "a game was lost")
	var grid: Node = g.sheet_layer.find_child("WhatDecided", true, false)
	expect(grid != null, "the result says what decided it")
	var counted: Array = [g.games_played, g.games_won, g.scores.duplicate(), g.rolled.duplicate(true)]
	var worst: Dictionary = g.rec["worst"].duplicate(true)
	# Saved and reopened, the finished game still offers both.
	g.persist()
	g.queue_free()
	await _settle(3)
	g = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _settle(5)
	expect(g.sheets.page == "result" and g.sheet_layer.find_child("GoBack", true, false) != null, "after a restart the result is back, with the way back")
	(g.sheet_layer.find_child("GoBack", true, false) as Button).pressed.emit()
	await _settle(2)
	expect(R.key(g.st) == R.key(worst["state"]) and g.my_turn(), "back at the turn that cost most")
	expect(g.hint_from == int(worst["steps"][0]["from"]) and g.hint_dest == int(worst["steps"][0]["to"]) and g.why_text != "", "the stronger move is starred, with its reason")
	g.qa_play_game()
	expect(g.st["phase"] == "over", "practice can be finished")
	expect([g.games_played, g.games_won, g.scores, g.rolled] == counted, "practice from an earlier turn counts nowhere")
	await _settle(2)
	expect(g.sheet_layer.find_child("WhatDecided", true, false) == null, "and claims nothing about a whole game")
	# The same game with the dice exchanged.
	var number: int = g.game_no
	g.swap_sides()
	expect(g.practice == "swap" and g.game_no == number and g.st["phase"] != "over", "the same game starts with the dice exchanged")
	g.persist()
	expect(Save.read(SAVE)["game"]["practice"] == "swap", "an exchanged game is saved as one")
	g.qa_play_game()
	await _settle(2)
	expect([g.games_played, g.games_won, g.scores, g.rolled] == counted, "it counts nowhere either")
	expect(g.sheet_layer.find_child("WhatDecided", true, false) != null, "it has its own breakdown")
	expect(g.sheet_layer.find_child("SwapSides", true, false) == null, "and is not offered a second time")
	g.sheets.back()
	g.sheets.open_menu()
	(g.sheet_layer.find_child("ResultAgain", true, false) as Button).pressed.emit()
	await _settle(2)
	expect(g.sheets.page == "result" and g.sheet_layer.find_child("WhatDecided", true, false) != null, "the menu brings a closed result back")
	g.instant = true
	g.rolled = Record.no_dice()
	g.new_game()
	expect(g.practice == "" and g.game_no == number + 1, "a new game counts again")
	g.qa_play_game()
	expect(int(g.rolled[0][6]) + int(g.rolled[1][6]) == int(g.st["rolls"]) - _opening(g.game_no), "every throw after the opening is counted once")
	g.queue_free()
	await _settle(2)


## Leaving in the middle of the computer's turn: the turn is played again from its throw, the same
## way, and the record comes out as if nobody had left.
func _left_mid_turn() -> void:
	_clean()
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _settle(4)
	for number in range(40, 60):
		g.qa_reset(number)
		g.instant = false
		g.level = 2
		g.st = R.new_game(number)
		while g.st["turn"] != 1 or R.legal(g.st).size() < 3:
			g.st = R.roll(R.end_turn(g.st))
		g.rec = Record.fresh()
		var after_throw: String = R.key(g.st)
		var rolls := int(g.st["rolls"])
		g._ai_turn()
		g.token += 1  # the test plays the steps itself instead of the timers
		g.thinker.ranked(g.st)
		g.ai_plan = AI.choose(g.st, g.level)
		var plan: Array = g.ai_plan.duplicate(true)
		g._ai_step()
		g.token += 1
		expect(R.key(g.st) != after_throw, "the computer has moved a checker")
		var kept: Dictionary = JSON.parse_string(JSON.stringify(g.snapshot()))
		expect(R.key(R.normalised(kept["state"])) == after_throw and int(kept["state"]["rolls"]) == rolls, "the save holds the turn as it was after the throw")
		expect(str(AI.choose(R.normalised(kept["state"]), g.level)) == str(plan), "and it will be played the same way")
	g.queue_free()
	await _settle(2)


## "With both sides of the dice" speaks of the counted game, also after a detour.
func _true_sentence() -> void:
	_clean()
	var g: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(g)
	await _settle(4)
	g.qa_mode("lost")
	g.instant = true
	expect(not g.first_won, "the counted game was lost")
	g.go_back()
	g.level = 0
	g.qa_play_game()
	expect(g.practice == "back" and not g.first_won, "what happens in practice does not change that")
	g.swap_sides()
	expect(g.exchanged and g.practice == "swap" and not g.first_won, "nor does the exchange")
	var opener: int = g.game_no
	g.qa_play_game()
	g.swap_sides()
	expect(g.st["phase"] == "over" and g.game_no == opener, "an exchanged game is not exchanged again")
	g.queue_free()
	await _settle(2)


func _opening(number: int) -> int:
	return int(R.new_game(number)["rolls"])
