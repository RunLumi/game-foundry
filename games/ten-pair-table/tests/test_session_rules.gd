extends SceneTree
## Session rules on the real scene: wrong types in saved flags, the review completion only for a
## cleared board, the Go back offer and its key timing, the win sheet's contents, and the Advisor's
## positions against replays of random games.
const R = preload("res://scripts/rules.gd")
const Advisor = preload("res://scripts/advisor.gd")
const Pips = preload("res://scripts/pips.gd")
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
		push_error("FAIL: session rules watchdog")
		_clean()
		print("test_session_rules: %d checks, %d failures" % [checks, failures + 1])
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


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


## Plays a legal random game from the deal: pairs, adds now and then, and the spare when stuck.
func _random_game(rng: RandomNumberGenerator, number: int, length: int) -> Array:
	var st: Dictionary = R.deal(number)
	var moves: Array = []
	for k in length:
		if R.won(st):
			break
		var pairs: Array = R.legal_pairs(st["cells"])
		if (pairs.is_empty() or rng.randf() < 0.15) and R.can_add(st):
			st = R.add_rows(st)
		elif not pairs.is_empty():
			var p: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
			st = R.take(st, p[0], p[1])
		else:
			break
		moves = (st["moves"] as Array).duplicate(true)
	return moves


func _run() -> void:
	_clean()
	await _flags()
	await _review_and_key()
	await _win_sheet()
	_advisor_positions()
	_clean()
	print("test_session_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## (4) Wrong types for the flags load without errors, and the rest of the save is kept.
func _flags() -> void:
	var part: Array = R.solve(R.deal(7)["cells"], R.WITNESS_ADDS, "top")["moves"].slice(0, 3)
	var variants := [
		{"reduced_motion": "yes", "recorded": "1"},
		{"reduced_motion": 7, "recorded": 7},
	]
	for v in variants:
		_clean()
		var state := {"board_no": 7, "coach": 3, "boards_cleared": 5, "moves": part, "lang": "en"}
		state.merge(v)
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(JSON.stringify({"version": 1, "state": state}))
		f.close()
		var s := _fresh()
		await _settle(4)
		expect(typeof(s.reduced_motion) == TYPE_BOOL and not s.reduced_motion, "a wrong type for reduced_motion is not on (%s)" % str(v))
		expect(typeof(s.recorded) == TYPE_BOOL and not s.recorded, "a wrong type for recorded is not a cleared board (%s)" % str(v))
		expect(s.board_no == 7 and s.boards_cleared == 5, "the rest of the save is kept (%s)" % str(v))
		expect(s.st["cells"] == R.replay(7, part)["cells"], "the moves are kept with wrong flags (%s)" % str(v))
		await _drop(s)


## (5) A review completion only for a cleared board; (6) a tap dismisses Go back when not at a dead end;
## (7) the key button waits for key_ready_ms before Go back.
func _review_and_key() -> void:
	_clean()
	var s := _fresh()
	await _settle(4)
	# A dead end records no completion; a cleared board records one.
	var dead_ends := 0
	for n in range(1, 80):
		s.start_board(n)
		var k := 0
		while not R.won(s.st) and not s.dead_end() and k < 300:
			k += 1
			var pairs: Array = R.legal_pairs(s.st["cells"])
			if pairs.is_empty():
				s.add_rows()
				continue
			var p: Array = pairs[pairs.size() - 1]
			s.tap_tile(p[0])
			s.tap_tile(p[1])
		if s.dead_end() and not R.won(s.st):
			dead_ends += 1
			var n_before: int = s.review.completions()
			expect(s.can_go_back() or R.stuck(s.st), "a dead end is reached on board %d" % n)
			expect(s.review.completions() == n_before, "a dead end does not record a review completion (board %d)" % n)
		if dead_ends >= 3:
			break
	expect(dead_ends >= 1, "coverage: a dead end was reached")
	var won_before: int = s.review.completions()
	s.start_board(7)
	s.qa_play_solution(500)
	expect(s.review.completions() == won_before + 1, "a cleared board records one completion (%d -> %d)" % [won_before, s.review.completions()])
	s.start_board(7)
	s.qa_mode("back")
	await _settle(2)
	expect(s.dead_end() and s.can_go_back(), "a dead end offers Go back")
	expect(s.key_ready_ms == 0, "a search in headless runs makes Go back ready at once")
	var st_before: Array = (s.st["cells"] as Array).duplicate()
	var adds_before: int = s.st["adds"]

	# (7) While the key is not ready, it does nothing: no move, no Add rows.
	var moves_before: int = (s.st["moves"] as Array).size()
	s.key_ready_ms = Time.get_ticks_msec() + 100000
	s._on_key()
	expect(s.can_go_back() and (s.st["moves"] as Array).size() == moves_before and s.st["cells"] == st_before and s.st["adds"] == adds_before,
		"the key does nothing before key_ready_ms")
	s.key_ready_ms = 0
	var back: int = s.back_moves()
	s._on_key()
	expect((s.st["moves"] as Array).size() == moves_before - back, "the key goes back once it is ready (%d moves)" % back)
	await _settle(1)

	# (6) A search has offered Go back on a position that is not a dead end: a tap dismisses the offer.
	var found := false
	for n in range(1, 60):
		s.start_board(n)
		for k in 2:
			var pairs: Array = R.legal_pairs(s.st["cells"])
			if pairs.is_empty() or R.won(s.st):
				break
			s.tap_tile(pairs[0][0])
			s.tap_tile(pairs[0][1])
		if R.won(s.st) or s.dead_end():
			continue
		if not R.stuck(s.st) and (s.st["moves"] as Array).size() == 2:
			# Hand the search an earlier position that it found, as a finished search would.
			s.advisor.back_to = (s.st["moves"] as Array).size() - 1
			s.advisor.back_line = [[0, 0]]
			s.render()
			if s.can_go_back() and not s.dead_end():
				found = true
				break
	expect(found, "coverage: a position that is not a dead end can offer Go back")
	if found:
		var pair: Array = R.legal_pairs(s.st["cells"])[0]
		var mv := (s.st["moves"] as Array).size()
		s.tap_tile(pair[0])
		s.tap_tile(pair[1])
		expect(not s.can_go_back(), "a tap on a tile dismisses the Go back offer when not at a dead end")
		expect((s.st["moves"] as Array).size() == mv + 1, "the tap plays the pair")
	await _drop(s)


## (8) The win sheet says "Pairs: N" with a pip strip, and no "Rows added".
func _win_sheet() -> void:
	_clean()
	var s := _fresh()
	await _settle(4)
	s.qa_mode("win")
	await _settle(4)
	expect(s.sheets.is_open() and s.sheets.page == "win", "the win sheet is open")
	var pairs := 0
	for m in s.st["moves"]:
		if int(m[0]) >= 0:
			pairs += 1
	var pair_label := false
	var rows_label := false
	for node in s.sheet_layer.find_children("*", "Label", true, false):
		var t: String = (node as Label).text
		pair_label = pair_label or t == "Pairs: %d" % pairs
		rows_label = rows_label or t.contains("Rows added")
	expect(pair_label, "the win sheet says Pairs: %d" % pairs)
	expect(not rows_label, "the win sheet does not say Rows added")
	var strips := 0
	for node in s.sheet_layer.find_children("*", "Control", true, false):
		if node.get_script() == Pips:
			strips += 1
	expect(strips >= 1, "the win sheet shows a pip strip (%d)" % strips)
	await _drop(s)


## (9) Advisor.positions matches a replay at every step of 40 random games.
func _advisor_positions() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	var bad := 0
	var compared := 0
	for i in 40:
		var number := 1 + i * 293
		var moves := _random_game(rng, number, 30)
		var pos: Array = Advisor.positions(number, moves)
		expect(pos.size() == moves.size() + 1, "positions has one entry per position (game %d)" % number)
		for k in mini(pos.size(), moves.size() + 1):
			var g: Dictionary = R.replay(number, moves.slice(0, k))
			compared += 1
			if g.is_empty() or pos[k]["cells"] != g["cells"] or pos[k]["adds"] != g["adds"] or pos[k]["spare"] != g["spare"]:
				bad += 1
				if bad <= 3:
					push_error("FAIL: positions[%d] of board %d differs from the replay" % [k, number])
	expect(bad == 0, "every position matches its replay (%d of %d differ)" % [bad, compared])
	expect(compared > 200, "coverage: %d positions compared" % compared)
