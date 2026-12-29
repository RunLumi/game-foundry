extends SceneTree
## Playing the computer's cards, the level, the arrangement and the record of dealt cards, on the
## real scene: a swapped hand never counts, survives a restart, and ends in the comparison.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Board = preload("res://scripts/board.gd")
const SAVE := "user://gin_rummy_v1.json"
const GATE := "user://foundry_review_gate.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void:
		push_error("FAIL: swap watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", GATE]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _open() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _texts(n: Node) -> String:
	var out := ""
	for l in n.find_children("*", "Label", true, false):
		out += (l as Label).text + "\n"
	return out


func _record(s: Node) -> Array:
	return [s.scores.duplicate(), s.hands_played, s.hands_won, s.gins, s.games_played, s.dealt.duplicate(), s.review.completions()]


func _run() -> void:
	_clean()
	root.size = Vector2i(375, 667)
	var s := _open()
	await _settle()
	expect(s.level == AI.GENTLE, "a new player starts with the gentle computer")
	expect(not s.can_swap(), "there is nothing to swap while a hand is played")
	var before: Array = s.st["hands"].duplicate(true)
	s.play_swapped()
	expect(s.st["hands"] == before and s.swap.is_empty(), "asking anyway changes nothing")
	# A finished hand can be played again from the other chair.
	s.start_hand(5)
	await _settle(2)
	var start := R.deal(5)
	for guard in 60:
		if s.st["phase"] == "over":
			break
		s.qa_play_moves(1)
	await _settle(2)
	expect(s.can_swap() and s.sheets.page == "end", "after the hand the sheet offers the computer's cards")
	var button: Button = s.sheet_layer.find_child("SwapButton", true, false)
	expect(button != null, "the button is there")
	var kept := _record(s)
	expect(kept[1] == 1 and kept[6] == 1, "the first hand counted once (%s)" % str(kept))
	var first: Dictionary = s.st["result"].duplicate(true)
	s.instant = false  # the computer waits a moment, so the deal can be read as it was given
	button.pressed.emit()
	expect(s.st["hands"][0] == start["hands"][1] and s.st["hands"][1] == start["hands"][0], "you hold the computer's cards of the same deal")
	expect(s.st["turn"] == 1 and s.busy, "the computer now begins")
	expect(s.swap == {"winner": int(first["winner"]), "points": int(first["points"]), "level": AI.GENTLE}, "the first result is kept for the comparison")
	s.instant = true
	await create_timer(1.1).timeout
	expect(s.my_turn(), "the computer has moved")
	# A restart in the middle keeps the swapped hand swapped.
	var key := R.key(s.st)
	s.queue_free()
	await _settle()
	s = _open()
	await _settle()
	expect(R.key(s.st) == key and not s.swap.is_empty(), "a restart keeps the swapped hand")
	expect(s.title_sub.text.contains("swapped"), "the header says so: %s" % s.title_sub.text)
	for guard in 60:
		if s.st["phase"] == "over":
			break
		s.qa_play_moves(1)
	await _settle(2)
	expect(s.st["phase"] == "over", "the swapped hand ends")
	expect(_record(s) == kept, "it changes no score and no record (%s, %s)" % [str(kept), str(_record(s))])
	var said := _texts(s.sheet_layer)
	expect(said.contains("With your cards") and said.contains("With the computer's cards"), "the sheet compares both chairs")
	expect(not s.can_swap() and s.sheet_layer.find_child("SwapButton", true, false) == null, "it is not offered a second time")
	s.next_hand()
	await _settle(2)
	expect(s.hand_no == 6 and s.swap.is_empty() and s.dealt[2] == kept[5][2] + 1, "the next hand is an ordinary one")
	# The level of the first time stays for the swapped hand, whatever the menu says meanwhile.
	s.qa_mode("swap")
	s.level = AI.SHARP
	expect(s.playing_level() == AI.GENTLE, "a swapped hand keeps the level of the first time")
	s.next_hand()
	expect(s.playing_level() == AI.SHARP, "the next hand takes the new level")
	s.level = AI.GENTLE
	# A hand that ends behind an open sheet still shows its result, and the table leads back to it.
	s.qa_mode("ready")
	s.instant = true
	s.sheets.open_menu()
	s.sel = s.QA.hand("KC")[0]
	s.knock()
	await _settle(3)
	expect(s.sheets.page == "menu", "the open menu stays when the hand ends")
	s.sheets.back()
	await _settle(2)
	expect(s.sheets.page == "end" and s.sheet_layer.find_child("SwapButton", true, false) != null, "closing the menu shows the result")
	s.sheets.back()
	await _settle(2)
	expect(s.sheets.page == "" and s.knock_btn.visible and s.knock_btn.text == "Show the result", "the table offers the result again")
	s.knock_btn.pressed.emit()
	await _settle(2)
	expect(s.sheets.page == "end", "and shows it")
	# A timer left over from an earlier hand does nothing.
	s.start_hand(5)
	s.instant = false
	s.tap_stock()
	s._discard(s.st["hands"][0].filter(func(c: int) -> bool: return c != s.st["taken"])[0])
	await create_timer(0.5).timeout
	s.start_hand(8)
	expect(s.st["turn"] == 1, "in deal 8 the computer begins")
	await create_timer(0.5).timeout
	expect(s.st["turn"] == 1 and s.busy, "the old timer does not move for the new hand")
	await create_timer(0.6).timeout
	expect(s.st["turn"] == 0 and not s.busy, "its own timer does")
	s.instant = true
	# After a won game the swap leaves the score alone, and the next key starts a new game.
	s.qa_mode("win")
	await _settle(2)
	var end: Array = s.scores.duplicate()
	s.play_swapped()
	await _settle(2)
	expect(s.scores == end and s.st["phase"] != "over", "a swapped hand after the game keeps its score")
	s.next_hand()
	expect(s.scores == [0, 0], "then a new game begins")
	# Level and arrangement: chosen in the menu, kept.
	s.sheets.open_menu()
	(s.sheet_layer.find_child("Level2", true, false) as Button).pressed.emit()
	(s.sheet_layer.find_child("Sort1", true, false) as Button).pressed.emit()
	expect(s.level == AI.SHARP and s.sort_by == "suits", "the menu sets level and arrangement")
	expect((s.sheet_layer.find_child("Level2", true, false) as Button).accessibility_name == "Sharp, selected", "the choice is named, not only coloured")
	expect(s.board.marks.is_empty(), "no group is marked when you arrange by suits")
	expect((s.sheet_layer.find_child("DealtLabel", true, false)) != null, "the menu shows the dealt averages")
	s.queue_free()
	await _settle()
	s = _open()
	await _settle()
	expect(s.level == AI.SHARP and s.sort_by == "suits", "both survive a restart")
	for by in s.SORTS:
		for n in range(1, 40):
			var hand: Array = R.draw(R.deal(n * 2 - 1), 0, "stock")["hands"][0]
			for per in [6, 11]:
				var shown: Array = []
				for row in Board.hand_rows(hand, per, by)["rows"]:
					expect((row as Array).size() <= per, "%s: no row is longer than %d" % [by, per])
					for x in row:
						shown.append(x["card"])
				var a := shown.duplicate()
				var b := hand.duplicate()
				a.sort()
				b.sort()
				expect(a == b, "%s: every card is shown once" % by)
	s.queue_free()
	await _settle()
	# Saves of 1.0.1 and damaged values.
	for case in [['{"version":1,"state":{"hand_no":4,"scores":[10,0],"coach":3}}', AI.STEADY, "groups"],
			['{"version":1,"state":{"hand_no":4,"level":9,"sort_by":"x","swap":[1],"dealt":["a",1,2],"lang":7}}', AI.SHARP, "groups"],
			['{"version":1,"state":{"hand_no":4,"level":"x","swap":{"winner":"a"},"dealt":[-4,1,2]}}', AI.STEADY, "groups"]]:
		_clean()
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_string(case[0])
		f.close()
		s = _open()
		await _settle()
		expect(s.level == case[1] and s.sort_by == case[2] and s.swap.is_empty() and R.valid(s.st), "loads: %s (level %d)" % [case[0], s.level])
		expect(s.dealt[0] >= 0 and s.dealt[2] >= 1, "the dealt record starts clean")
		s.queue_free()
		await _settle()
	_clean()
	print("test_swap: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
