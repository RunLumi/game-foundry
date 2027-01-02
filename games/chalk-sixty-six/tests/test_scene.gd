extends "res://tests/harness.gd"
## The play screen as a player meets it: the first launch opens straight into a dealt hand with
## the coach; the coach moves on only when the player has done what it says; a card needs two
## taps unless single-tap play is on; an illegal card is refused with its reason; marriages,
## the trump jack, closing and the hint work through their own controls.
const Words = preload("res://scripts/words.gd")
const CardView = preload("res://scripts/card.gd")


func run() -> void:
	label = "scene"
	fresh()
	var main: Node = await launch()
	var t: Control = main.table
	var bout: RefCounted = main.bout
	# First launch: a hand, not a menu.
	expect(not main.slate.visible and not main.rule_card.visible, "the first launch shows the table, no menu and no sheet")
	expect(bout.has_hand() and not bout.hand_over() and bout.my_turn(), "a hand is dealt and it is the player's lead")
	expect(int(bout.hand["dealer"]) == 1 and (bout.hand["hands"][0] as Array).size() == 5, "the computer dealt; the player holds five cards")
	expect(Ledger.last_load == "fresh" and FileAccess.file_exists(Ledger.FILE), "the hand was saved before a card was played")
	expect(t.coach == 0 and t.status.text == Words.COACH[0], "the coach's first line is showing: %s" % t.status.text)
	var up := 0
	var down := 0
	for c: CardView in t.cards:
		if c.visible and c.face_up:
			up += 1
		elif c.visible:
			down += 1
	expect(up == 6 and down == 14, "five cards and the trump card lie face up, fourteen face down (%d up, %d down)" % [up, down])
	for c2: int in bout.hand["hands"][1]:
		expect(not t.cards[c2].face_up and t.cards[c2].accessibility_name == "Face-down card", "the other hand is face down and unnamed")
	expect(t.help_btn.accessibility_name == "Help" and t.help_btn.size.x >= 44.0 and t.help_btn.size.y >= 44.0, "a round Help button of 44 px or more is in the header")
	expect(t.num_me.text == "7" and t.num_them.text == "7", "the slate's edge shows 7 and 7")
	# Two taps to play, and the coach moves on the real action.
	var mine: Array = bout.hand["hands"][0]
	var first: int = mine[0]
	tap_card(main, first)
	expect(t.lifted == first and (bout.hand["hands"][0] as Array).has(first), "one tap lifts the card and plays nothing")
	expect(t.coach == 0, "lifting alone does not move the coach on")
	var other: int = mine[1]
	tap_card(main, other)
	expect(t.lifted == other and (bout.hand["hands"][0] as Array).size() == 5, "a tap on another card lifts that one instead")
	tap_card(main, other)
	t.flush()
	expect(not (bout.hand["hands"][0] as Array).has(other) or bout.hand_over(), "the second tap plays it")
	expect(t.coach == 1 and int(main.settings["coach"]) == 1, "the coach moved to its second line after a played card, and that is saved")
	expect(t.status.text.contains(Words.COACH[1]) or not bout.my_turn(), "the second line is showing")
	var guard := 0
	while t.coach < 3 and not bout.hand_over() and guard < 12:
		guard += 1
		var step: int = t.coach
		var tricks: int = int(bout.hand["trick_no"])
		play_card(main, int((bout.legal().filter(func(a: Dictionary) -> bool: return a["type"] == "play")[0] as Dictionary)["card"]))
		t.flush()
		if t.coach != step:
			expect(int(bout.hand["trick_no"]) >= 2 or bout.hand_over(), "the coach moved on only after tricks were played (step %d, %d tricks before)" % [step, tricks])
	expect(t.coach == 3, "the coach is done after a few tricks")
	await quit_scene(main)

	# An illegal card is refused, with the reason.
	fresh()
	main = await launch()
	t = main.table
	bout = main.bout
	main.qa_mode("closed")
	await settle()
	expect(bool(bout.hand["closed"]) and int(bout.hand["closer"]) == 0, "the talon is closed by the player")
	expect(not t.cards[int(bout.hand["trump_card"])].face_up, "the trump card is turned face down")
	var refused := false
	for n in 8:
		if not bout.my_turn():
			break
		if bout.hand["phase"] == "follow":
			var bad: Array = (bout.hand["hands"][0] as Array).filter(func(c: int) -> bool: return not bout.can_play(c))
			if not bad.is_empty():
				var held: int = (bout.hand["hands"][0] as Array).size()
				play_card(main, int(bad[0]))
				expect((bout.hand["hands"][0] as Array).size() == held, "a card that may not be played stays in the hand")
				expect(t.status.text.begins_with("You ") and t.cards[int(bad[0])].dim, "the table says why, and the card is greyed: %s" % t.status.text)
				refused = true
				break
		move(main, bout.hint()["action"])
	if not refused:
		print("NOTE: no position with a forbidden card came up in this closed hand; the refusal was not exercised")
	await quit_scene(main)

	# Marriage, through its chip.
	fresh()
	main = await launch()
	t = main.table
	bout = main.bout
	main.qa_mode("marriage")
	await settle()
	var suits: Array = bout.marriage_suits()
	expect(not suits.is_empty(), "a hand with king and queen on lead was found")
	if not suits.is_empty():
		var s: int = suits[0]
		var chip := t.actions.get_node_or_null("Marriage%d" % s) as Button
		expect(chip != null and chip.size.y >= 44.0, "the marriage chip is there")
		var value := 40 if s == int(bout.hand["trump_suit"]) else 20
		expect(chip != null and chip.text == str(value), "it shows %d" % value)
		chip.pressed.emit()
		expect(t.announce == s and t.lifted == s * 5 + Rules.RANK_Q, "the chip lifts the queen and arms the marriage")
		expect((bout.hand["marriages"] as Array).is_empty(), "nothing is shown yet")
		tap_card(main, s * 5 + Rules.RANK_Q)
		t.flush()
		expect((bout.hand["marriages"] as Array).size() >= 1 and int(bout.hand["marriages"][0]["value"]) == value, "playing the lifted queen shows the marriage")
		expect(int(bout.hand["marriage_points"][0]) == value, "%d is written down for the player" % value)
	await quit_scene(main)

	# Single-tap play, closing with a confirmation, and the hint.
	fresh()
	main = await launch()
	t = main.table
	bout = main.bout
	main.qa_mode("first")
	main.set_setting("single_tap", true)
	await settle()
	var h: Dictionary = bout.hint()
	t.hint_btn.pressed.emit()
	expect(not t.hinted.is_empty() and str(main.data["hint"]["key"]) == str(h["reason_key"]), "the hint marks a move and keeps its reason for the sheet")
	if str(h["action"]["type"]) in ["play", "marriage"]:
		expect(t.cards[int(h["action"]["card"])].marked, "the hinted card wears the ring")
	expect(t.status.text == Words.HINT_SHOWN, "the table shows the move, not the reason: %s" % t.status.text)
	if bout.can("close"):
		var closer := t.actions.get_node_or_null("CloseButton") as Button
		expect(closer != null, "the close chip is there while the talon can be closed")
		closer.pressed.emit()
		expect(t.confirm == "close" and not bool(bout.hand["closed"]), "closing asks first")
		expect(t.status.text == Words.ASK_CLOSE, "with its question")
		(t.actions.get_node("ConfirmNo") as Button).pressed.emit()
		expect(t.confirm == "" and not bool(bout.hand["closed"]), "Not now leaves the talon open")
		tap_card(main, int(bout.hand["trump_card"]))
		expect(t.confirm == "close", "a tap on the trump card asks the same question")
		(t.actions.get_node("ConfirmNo") as Button).pressed.emit()
		# Dragging the trump card over the pack closes without a question.
		var spot: Rect2 = t._spots["talon"]
		t._on_card_dropped(int(bout.hand["trump_card"]), t.get_global_rect().position + spot.get_center())
		t.flush()
		expect(bool(bout.hand["closed"]), "the trump card dropped on the pack closes the talon")
	var held2: Array = (bout.hand["hands"][0] as Array).duplicate()
	var legal_card: int = int((bout.legal().filter(func(a: Dictionary) -> bool: return a["type"] == "play")[0] as Dictionary)["card"])
	tap_card(main, legal_card)
	t.flush()
	expect(not (bout.hand["hands"][0] as Array).has(legal_card) or bout.hand_over() or held2.size() == 0, "with single-tap play one tap plays the card")
	# The slate button and the way back.
	t.home_btn.pressed.emit()
	await settle()
	expect(main.slate.visible and main.slate.kind == "home", "the slate button opens the slate")
	var back := main.slate.page.find_child("ContinueButton", true, false) as Button
	expect(back != null, "the slate offers the way back to the hand")
	if back != null:
		back.pressed.emit()
		await settle()
		expect(not main.slate.visible, "and it leads back to the table")
	await quit_scene(main)

	# At the table's own speed (here twenty times faster): cards travel, pauses run on a timer,
	# and a tap in the middle of it jumps to the end first. Nothing may be lost or played twice.
	fresh()
	root.size = Vector2i(390, 844)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	main.pace = 0.05
	await settle(2)
	t = main.table
	bout = main.bout
	expect(t.busy(), "a new hand is dealt out from the squared pack, not just shown")
	await create_timer(0.6).timeout
	expect(not t.busy() and t.model == t.arrange(bout.hand), "after the deal the table shows the hand")
	var taps := 0
	var hands := 0
	while hands < 2 and taps < 200:
		taps += 1
		if bout.hand_over():
			var waited := 0
			while not main.slate.visible and waited < 200:
				waited += 1
				await process_frame
			expect(main.slate.visible and main.slate.kind == "result", "the result comes by itself after the last card")
			hands += 1
			(main.slate.page.find_child("NextButton", true, false) as Button).pressed.emit()
			await create_timer(0.05).timeout
			continue
		if not bout.my_turn():
			expect(false, "between the player's moves it is always the player's turn in the hand's state")
			break
		var before2: int = (bout.hand["hands"][0] as Array).size() + int(bout.hand["trick_no"]) * 100
		var a: Dictionary = bout.hint()["action"]
		if str(a["type"]) in ["play", "marriage"]:
			play_card(main, int(a["card"]))
		else:
			t._do(a)
		expect(bout.hand_over() or (bout.hand["hands"][0] as Array).size() + int(bout.hand["trick_no"]) * 100 != before2 or str(a["type"]) in ["close", "exchange"],
			"a move made while cards were still travelling is carried out")
		# Sometimes wait for the pictures, sometimes tap straight into them.
		if taps % 3 == 0:
			await create_timer(0.12).timeout
		else:
			await process_frame
	expect(hands == 2, "two hands were played at the table's own speed (%d taps)" % taps)
	var drained := 0
	while t.busy() and drained < 300:
		drained += 1
		await process_frame
	expect(not t.busy() and t.model == t.arrange(bout.hand), "when the pictures have run out, the table shows exactly the hand's state")
	await quit_scene(main)
	fresh()
