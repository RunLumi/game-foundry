extends "res://tests/harness.gd"
## What the table shows and says beyond the cards (review of 2027-01-02):
##  - the fingerprint of the sealed pack is on the table before any card is shown, is already in
##    the save file at that moment, equals what anybody recomputes, and stays on the slate;
##  - the trump suit is in the header for the whole hand (also with the talon closed or used up),
##    the pack wears the number of cards left, and the card points are not among the scores;
##  - a player who listens gets the cards by name: the computer's card, the player's own draw,
##    a polite live region, spoken names for the trump card, the trick, the pack and the hand;
##  - the result comes when the "?" sheet that was opened over the last card is closed;
##  - a newly chosen player across sits down with the next deal;
##  - a callback never keeps a freed control, and the watchdog reads the time a test asks for.
const Bout = preload("res://scripts/bout.gd")
const Deal = preload("res://scripts/deal.gd")
const Chalk = preload("res://scripts/chalk.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")
const CardView = preload("res://scripts/card.gd")
const Table = preload("res://scripts/table.gd")

const SUITS := ["hearts", "diamonds", "spades", "clubs"]


## The fingerprint as anybody works it out: SHA-256 over "<seed>:<20 card numbers>", 8 characters.
func _recomputed(hand: Dictionary) -> String:
	var numbers: PackedStringArray = []
	for c: int in hand["pack"]:
		numbers.append(str(c))
	return ("%s:%s" % [str(hand["seed"]), ",".join(numbers)]).sha256_text().left(8)


func _faces_up(t: Control) -> int:
	var n := 0
	for c: CardView in t.cards:
		if c.visible and c.face_up:
			n += 1
	return n


## Plays the hint's moves until `until` says stop (or the hand ends). Returns whether it stopped there.
func _play_until(main: Node, until: Callable, limit: int = 40) -> bool:
	for i in limit:
		if until.call():
			return true
		if not main.bout.my_turn():
			return false
		var a: Dictionary = main.bout.hint()["action"]
		if str(a["type"]) == "close":
			a = main.bout.legal()[-1]
		if not move(main, a):
			return false
	return until.call()


func run() -> void:
	label = "table talk"
	watchdog_s = 300.0
	expect(watchdog_left() > 250.0, "the watchdog reads the time this test asks for (%.0f s left of 300)" % watchdog_left())
	fresh()
	await _sealed_pack()
	await _marks()
	await _other_sides_marks()
	await _language_mid_hand()
	await _by_ear()
	await _result_after_help()
	await _next_deal_player()
	await _callbacks()
	fresh()


# --- the sealed pack's fingerprint ----------------------------------------------------------

func _sealed_pack() -> void:
	var main: Node = await launch()
	var t: Control = main.table
	play_hand_out(main)
	await settle()
	expect(main.bout.hand_over() and int(main.settings["coach"]) == 3, "a first hand is played; the coach is done")
	for reduce in [false, true]:
		var tag := "reduced motion" if reduce else "a deal"
		main.set_setting("reduce_motion", reduce)
		main.pace = 1.0
		var old_seed := str(main.bout.hand["seed"])
		if not main.bout.has_game():
			main.new_bummerl()
		else:
			main.next_hand()
		# No frame has passed: this is the moment before the first card is shown.
		var hand: Dictionary = main.bout.hand
		var mark := _recomputed(hand)
		expect(str(hand["seed"]) != old_seed and main.bout.fingerprint() == mark and mark.length() == 8, "%s: a new pack, and its fingerprint is the recomputed one (%s)" % [tag, mark])
		expect(t.busy() and _faces_up(t) == 0, "%s: the squared pack lies face down; no card is shown yet (%d face up)" % [tag, _faces_up(t)])
		expect(t.status.text == "Pack sealed: %s." % mark, "%s: the table shows the fingerprint first: %s" % [tag, t.status.text])
		expect(t.trump_mark.accessibility_name == "" and not t.points_tag.visible, "%s: nothing about the hand is told before it" % tag)
		expect(t.pack_count.visible and t.pack_count_lbl.text == "20" and t.pack_count.accessibility_name == "The pack: 20 cards, sealed.", "%s: the pack says it holds twenty, sealed" % tag)
		var on_disk: Dictionary = Ledger.read(Bout.accepts)
		expect(Ledger.last_load == "loaded" and on_disk["hand"] == hand and on_disk["print"] == mark,
			"%s: the hand and its fingerprint are in the save file before the first card is shown" % tag)
		expect(Deal.shuffle(int(str(on_disk["hand"]["seed"]))) == on_disk["hand"]["pack"], "%s: and the saved pack is the one its shuffle number gives" % tag)
		await settle(2)
		expect(_faces_up(t) == 0, "%s: two frames later the pack still lies sealed" % tag)
		await create_timer(0.9).timeout
		expect(_faces_up(t) >= 6, "%s: then the cards are dealt (%d face up)" % [tag, _faces_up(t)])
		var waited := 0
		while t.busy() and waited < 400:
			waited += 1
			await process_frame
		expect(main.bout.hand["pack"] == hand["pack"], "%s: the pack did not change while it was dealt" % tag)
		if int(hand["dealer"]) == Bout.THEM:
			expect(t.status.text == "Pack sealed: %s. Your lead." % mark, "%s: the fingerprint stays in the note until the first move: %s" % [tag, t.status.text])
		main.pace = 0.0
		t.flush()
		t.home_btn.pressed.emit()
		await settle()
		var on_slate := main.slate.page.find_child("PackPrint", true, false) as Label
		expect(on_slate != null and on_slate.text == "Fingerprint of this hand's sealed pack: %s" % mark, "%s: the slate keeps the fingerprint for the whole hand" % tag)
		main.back_to_table()
		await settle()
		move(main, main.bout.hint()["action"])
		expect(not t.status.text.contains(mark), "%s: after the first move the note is free again: %s" % [tag, t.status.text])
		play_hand_out(main)
		await settle()
		expect(main.bout.hand_over() and main.bout.print_of(main.bout.last_hand) == mark, "%s: the opened pack will carry the same fingerprint" % tag)
	main.set_setting("reduce_motion", false)
	# With nothing to wait for (tests, captures) the line still stands over the dealt hand.
	main.pace = 0.0
	if main.bout.has_game():
		main.next_hand()
	else:
		main.new_bummerl()
	await settle()
	if main.bout.my_turn() and int(main.bout.hand["trick_no"]) == 0 and int(main.bout.hand["lead_card"]) < 0:
		expect(t.status.text.begins_with("Pack sealed: %s." % _recomputed(main.bout.hand)), "at once: the fingerprint is in the first note: %s" % t.status.text)
	await quit_scene(main)


# --- trumps, cards left, card points ---------------------------------------------------------

func _check_marks(main: Node, tag: String) -> void:
	var t: Control = main.table
	var h: Dictionary = main.bout.hand
	var suit: String = SUITS[int(h["trump_suit"])]
	expect(t.trump_mark.is_visible_in_tree() and t.trump_mark.accessibility_name == "Trumps: %s" % suit, "%s: the header names trumps: %s" % [tag, t.trump_mark.accessibility_name])
	expect(t.header.is_ancestor_of(t.trump_mark) and t.trump_mark.size.x >= 30.0 and t.trump_mark.size.y >= 30.0, "%s: the trump mark is in the header, %dx%d" % [tag, int(t.trump_mark.size.x), int(t.trump_mark.size.y)])
	var mx: float = t.trump_mark.get_global_rect().get_center().x
	expect(mx > t.num_me.get_global_rect().end.x and mx < t.num_them.get_global_rect().position.x, "%s: it stands between the two numbers" % tag)
	var left: int = Rules.talon_count(h)
	expect(t.pack_count.visible == (left > 0), "%s: the pack shows a number while cards lie in it (%d)" % [tag, left])
	if left > 0:
		expect(t.pack_count_lbl.text == str(left), "%s: the number on the pack is the cards left (%s, want %d)" % [tag, t.pack_count_lbl.text, left])
		var want: String = ("The talon is closed. Trumps: %s." % suit) if bool(h["closed"]) else ("The pack: %d cards left. Trumps: %s." % [left, suit])
		expect(t.pack_count.accessibility_name == want and t.pack_count.focus_mode == Control.FOCUS_ALL, "%s: the pack can be reached and says: %s" % [tag, t.pack_count.accessibility_name])
		var spot: Rect2 = t._spots["talon"]
		expect(spot.grow(12.0).intersects(Rect2(t.pack_count.position, t.pack_count.size)) and t.pack_count_lbl.get_theme_font_size("font_size") >= 16, "%s: the number lies on the pack and is 16 px or more" % tag)
	# The header holds two names and two numbers, and nothing that could be read as a third score.
	var texts: Array[String] = []
	for node in t.header.find_children("*", "Label", true, false):
		if (node as Label).is_visible_in_tree() and (node as Label).text != "":
			texts.append((node as Label).text)
	var g: Array = main.bout.game["scores"]
	expect(texts == ["You", str(int(g[0])), str(int(g[1])), Words.opponent(main.bout.level)], "%s: the header reads name, number, number, name: %s" % [tag, str(texts)])
	expect(not t.header.is_ancestor_of(t.points_lbl), "%s: the card points are not in the header" % tag)
	if main.bout.counting():
		var pts := str(Rules.score(h, 0))
		var something: bool = int(h["tricks"][0]) > 0 or int(h["marriage_points"][0]) > 0
		expect(t.points_tag.visible == something, "%s: the card points show once there is something to count (%s)" % [tag, str(something)])
		expect(t.points_lbl.text.begins_with(pts) and t.points_lbl.accessibility_name == "Your card points: %s" % t.points_lbl.text,
			"%s: the card points have a spoken name (%s)" % [tag, t.points_lbl.accessibility_name])
		var pile: Vector2 = t._spots["pile_me"]
		expect(Rect2(t.points_tag.position, t.points_tag.size).has_point(pile), "%s: and lie on the pile of the player's tricks" % tag)
		expect(t.points_tag.get_global_rect().position.y > t.header.get_global_rect().end.y and t.points_lbl.get_theme_font_size("font_size") >= 16, "%s: below the slate's edge, 16 px or more" % tag)


func _marks() -> void:
	var main: Node = await launch()
	main.qa_mode("mid")
	await settle()
	expect(main.table.points_tag.visible and int(main.bout.hand["tricks"][0]) > 0, "in the middle of a hand the player's tricks wear their card points")
	_check_marks(main, "talon open")
	main.qa_mode("closed")
	await settle()
	expect(bool(main.bout.hand["closed"]) and not main.table.cards[int(main.bout.hand["trump_card"])].face_up, "the talon is closed and the trump card lies face down")
	_check_marks(main, "talon closed")
	# Talon used up: nothing on the table shows the trump card any more.
	var found := false
	for seed_value in range(30, 60):
		main._qa_deal(seed_value)
		if await _play_until(main, func() -> bool: return Rules.talon_count(main.bout.hand) == 0 and not main.bout.hand_over() and main.bout.my_turn()):
			found = true
			break
	expect(found, "a hand with the talon used up and cards still to play was reached")
	if found:
		await settle()
		expect(int(main.bout.hand["trump_card"]) == -1, "the trump card has been drawn")
		_check_marks(main, "talon used up")
	# Counting off: no card points are shown anywhere on the table.
	main.set_setting("count_points", false)
	main._qa_deal(12)
	main.table.refresh()
	await settle()
	expect(not main.bout.counting() and not main.table.points_tag.visible, "with Count my points off the table shows no card points")
	main.set_setting("count_points", true)
	expect(not main.bout.counting(), "the switch changes nothing in the hand on the table")
	# The sentences of a hand the last trick or a failed close decided are true with counting on and off.
	var s: Control = main.slate
	expect(s._reason({"winner": 0, "reason": "last_trick", "points": [70, 50]}, "Resi") == "Nobody called 66. You took the last trick.", "last trick, player")
	expect(s._reason({"winner": 1, "reason": "last_trick", "points": [60, 60]}, "Resi") == "Nobody called 66. Resi took the last trick.", "last trick, computer")
	expect(s._reason({"winner": 1, "reason": "close_failed", "points": [70, 20]}, "Resi") == "You closed the talon and did not go out.", "failed close, player")
	expect(s._reason({"winner": 0, "reason": "close_failed", "points": [20, 50]}, "Resi") == "Resi closed the talon and did not go out.", "failed close, computer")
	# The computer's points are always counted for it, so it cannot leave a 66 unsaid.
	expect(main.bout.options()["auto_claim"][1] == true, "the computer's 66 is said for it in every hand")
	await quit_scene(main)


## Two marriages shown by the other side: both tags stay clear of its cards on the smallest phone.
func _other_sides_marks() -> void:
	var main: Node = await launch(Vector2i(375, 667))
	main.qa_mode("marriage40")
	for large: bool in [false, true]:
		main.set_display("large_text", large)
		main.bout.hand["marriages"] = [{"seat": 1, "suit": 2, "value": 20, "counted": true}, {"seat": 1, "suit": 3, "value": 20, "counted": true}]
		main.table.refresh()
		await settle(6)
		var tags: Array = main.table.their_marks.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion())
		expect(tags.size() == 2, "both marriages have a tag")
		for tag: Control in tags:
			for c: int in main.table.model["theirs"]:
				expect(not tag.get_global_rect().intersects(main.table.cards[c].get_global_rect().grow(-3.0)), "a marriage tag is clear of card %d (larger text %s)" % [c, large])
	main.set_display("large_text", false)
	await quit_scene(main)


## A language chosen in the middle of a hand leaves no sentence of the old one on the table.
func _language_mid_hand() -> void:
	var main: Node = await launch()
	main._qa_deal(12)
	main.table.coach = 3
	main.table.deal_out()
	await settle()
	expect(main.table.status.text.contains(main.bout.fingerprint()), "the sealed pack is named")
	main.set_language("de")
	await settle()
	expect(main.table.status.text.contains(I18n.t(Words.SEALED) % main.bout.fingerprint()) and not main.table.status.text.contains("Pack sealed"), "German: %s" % main.table.status.text)
	main.table.aside = "Resi leads: Queen of clubs."
	main.set_language("fr")
	await settle()
	expect(not main.table.status.text.contains("Resi leads"), "French: %s" % main.table.status.text)
	main.set_language("en")
	await quit_scene(main)


# --- playing by ear ---------------------------------------------------------------------------

func _by_ear() -> void:
	var main: Node = await launch()
	var t: Control = main.table
	var them: String = Words.opponent(main.bout.level)
	expect(t.status.accessibility_live == AccessibilityServer.LIVE_POLITE, "the note is a polite live region")
	# The computer's lead is named.
	var led := false
	for seed_value in range(1, 40):
		main._qa_deal(seed_value)
		if await _play_until(main, func() -> bool: return main.bout.my_turn() and str(main.bout.hand["phase"]) == "follow", 12):
			led = true
			break
	expect(led, "a position with the computer on lead was reached")
	if led:
		await settle()
		var lead: int = main.bout.hand["lead_card"]
		expect(t.status.text.contains("%s leads: %s." % [them, CardView.name_of(lead)]), "the note names the card that was led: %s" % t.status.text)
		var c: CardView = t.cards[lead]
		expect(c.focus_mode == Control.FOCUS_ALL and c.accessibility_name == "%s played: %s" % [them, CardView.name_of(lead)], "the led card can be reached and is read out: %s" % c.accessibility_name)
		c.grab_focus()
		expect(c.has_focus(), "it takes the keyboard focus")
	# The trump card, the hand, the hidden cards.
	main._qa_deal(11)
	await settle()
	var h: Dictionary = main.bout.hand
	var up: CardView = t.cards[int(h["trump_card"])]
	expect(up.focus_mode == Control.FOCUS_ALL and up.accessibility_name == "Trump card: %s" % CardView.name_of(up.card), "the trump card is read out as such: %s" % up.accessibility_name)
	for id: int in h["hands"][0]:
		var mine: CardView = t.cards[id]
		var want := CardView.name_of(id) + (", trump" if id / 5 == int(h["trump_suit"]) else "")
		expect(mine.accessibility_name == want, "a card in hand says its name and whether it is a trump: %s" % mine.accessibility_name)
	var first: int = h["hands"][0][0]
	tap_card(main, first)
	expect(t.cards[first].accessibility_name.ends_with(", lifted"), "a lifted card says so: %s" % t.cards[first].accessibility_name)
	tap_card(main, int(h["hands"][0][1]))
	expect(not t.cards[first].accessibility_name.contains("lifted"), "and stops saying so when another is lifted")
	for id2: int in h["hands"][1]:
		expect(t.cards[id2].accessibility_name == "Face-down card", "the other hand stays unnamed")
	for id3: int in h["talon"]:
		expect(t.cards[id3].accessibility_name == "Face-down card" and t.cards[id3].spoken == "", "the talon stays unnamed")
	# The player's own draw is named; the other side's never is.
	var drew := false
	for seed_value2 in range(1, 30):
		main._qa_deal(seed_value2)
		if not main.bout.my_turn() or str(main.bout.hand["phase"]) != "lead":
			continue
		var before: Array = (main.bout.hand["hands"][0] as Array).duplicate()
		var theirs_before: Array = (main.bout.hand["hands"][1] as Array).duplicate()
		var a: Dictionary = main.bout.hint()["action"]
		if str(a["type"]) != "play":
			continue
		move(main, a)
		var now: Array = main.bout.hand["hands"][0]
		var got: Array = now.filter(func(x: int) -> bool: return not before.has(x))
		if got.size() != 1 or main.bout.hand_over():
			continue
		drew = true
		var their_new: Array = (main.bout.hand["hands"][1] as Array).filter(func(x: int) -> bool: return not theirs_before.has(x))
		if str(main.bout.hand["phase"]) == "lead":
			expect(t.status.text.contains("You draw: %s." % CardView.name_of(int(got[0]))), "the player's drawn card is named in the note: %s" % t.status.text)
		for x: int in their_new:
			if not (main.bout.hand["shown"][1] as Array).has(x):
				expect(not t.status.text.contains(CardView.name_of(x)), "the other side's drawn card is not named: %s" % t.status.text)
		break
	expect(drew, "a trick with a draw was played")
	# A card that may not be played says so.
	var strict := false
	for seed_value3 in range(60, 160):
		main._qa_deal(seed_value3)
		if await _play_until(main, func() -> bool:
				return main.bout.my_turn() and str(main.bout.hand["phase"]) == "follow" and Rules.is_strict(main.bout.hand) \
					and (main.bout.hand["hands"][0] as Array).any(func(x: int) -> bool: return not main.bout.can_play(x))):
			strict = true
			break
	expect(strict, "a position with a card that may not be played was reached")
	if strict:
		await settle()
		for id4: int in main.bout.hand["hands"][0]:
			expect(t.cards[id4].accessibility_name.contains("not playable now") == (not main.bout.can_play(id4)),
				"a card says \"not playable now\" exactly when it is not: %s" % t.cards[id4].accessibility_name)
	await quit_scene(main)


# --- the result and the "?" sheet ---------------------------------------------------------------

func _result_after_help() -> void:
	var main: Node = await launch()
	play_hand_out(main)
	await settle()
	for close_early in [false, true]:
		main.next_hand() if main.bout.has_game() else main.new_bummerl()
		await settle(2)
		main.table.flush()
		main.pace = 1.0
		var guard := 0
		while not main.bout.hand_over() and guard < 40:
			guard += 1
			var a: Dictionary = main.bout.hint()["action"]
			move(main, a)
		expect(main.bout.hand_over() and not main.slate.visible, "the hand is over and the result is still on its way")
		main.table.help_btn.pressed.emit()
		expect(main.rule_card.visible, "the ? sheet is opened over the last card")
		if close_early:
			# Opened and closed again before the result was due: it comes at its own time.
			main.rule_card.close()
			expect(not main.slate.visible, "closed at once: the result is not hurried")
			await create_timer(1.3).timeout
			expect(main.slate.visible and main.slate.kind == "result", "and comes by itself")
		else:
			await create_timer(1.3).timeout
			expect(main.rule_card.visible and not main.slate.visible, "the result does not push the sheet away")
			main.rule_card.close()
			await settle(2)
			expect(main.slate.visible and main.slate.kind == "result", "closing the sheet shows the result of the finished hand")
			expect(not pressable(main).filter(func(b: BaseButton) -> bool: return b.name == "NextButton").is_empty(), "with the way on to the next hand")
		main.pace = 0.0
		await settle()
	# The sheet opened from the slate while a hand is running brings no result.
	main.next_hand() if main.bout.has_game() else main.new_bummerl()
	await settle(2)
	main.open_help()
	main.rule_card.close()
	await settle(2)
	expect(not main.slate.visible and not main.bout.hand_over(), "closing the sheet in the middle of a hand leaves the table as it was")
	await quit_scene(main)


# --- who sits across ----------------------------------------------------------------------------

func _next_deal_player() -> void:
	var main: Node = await launch()
	var t: Control = main.table
	move(main, main.bout.hint()["action"])
	expect(main.bout.level == 1 and t.name_them.text == "Resi", "Resi sits across at first")
	main.table.home_btn.pressed.emit()
	await settle()
	(main.slate.page.find_child("Level2", true, false) as Button).pressed.emit()
	await settle()
	expect(int(main.settings["level"]) == 2 and int(main.settings["playing"]) == 1 and main.bout.level == 1 and t.name_them.text == "Resi",
		"Franz is chosen; Resi stays for the hand on the table")
	var note := main.slate.page.find_child("LevelNote", true, false) as Label
	expect(note != null and note.text == "Franz sits down with the next deal.", "the slate says when the change comes")
	var hand: Dictionary = main.bout.hand.duplicate(true)
	main.free()
	await settle(2)
	main = await launch()
	t = main.table
	expect(main.bout.hand == hand and main.bout.level == 1 and t.name_them.text == "Resi" and int(main.settings["level"]) == 2, "after a kill the hand is still Resi's, and Franz is still chosen")
	play_hand_out(main)
	await settle()
	var title := main.slate.page.find_child("Title", true, false) as Label
	expect(main.slate.kind == "result" and not title.text.contains("Franz"), "the finished hand is told with the player who played it: %s" % title.text)
	(main.slate.page.find_child("NextButton", true, false) as Button).pressed.emit()
	await settle()
	expect(main.bout.level == 2 and int(main.settings["playing"]) == 2 and t.name_them.text == "Franz", "with the next deal Franz sits across")
	main.table.home_btn.pressed.emit()
	await settle()
	expect(main.slate.page.find_child("LevelNote", true, false) == null, "and the slate has nothing more to announce")
	await quit_scene(main)


# --- callbacks and freed controls ---------------------------------------------------------------

func _callbacks() -> void:
	errors_so_far()
	var before := engine_errors.size()
	# A control that is freed before the frame ends: the focus callback must not hold it.
	var lone := Button.new()
	root.add_child(lone)
	Chalk.focus_later(lone)
	lone.free()
	Chalk.focus_later(null)
	await settle(2)
	expect(errors_so_far().size() == before, "focus_later on a control freed in the same frame reports nothing (%s)" % str(engine_errors.slice(before)))
	var kept := Button.new()
	root.add_child(kept)
	Chalk.focus_later(kept)
	await settle(2)
	expect(kept.has_focus(), "and still gives the focus to a control that stays")
	kept.free()
	# The slate written several times from a timer, then thrown away within the same frame.
	var main: Node = await launch()
	await create_timer(0.05).timeout
	for kind in ["home", "settings", "home", "tally", "languages", "home"]:
		main.slate.open(kind, "home")
	main.table.refresh()
	main.table.refresh()
	main.queue_free()
	await settle(3)
	await create_timer(0.05).timeout
	expect(errors_so_far().size() == before, "screens written and freed within one frame report nothing (%s)" % str(engine_errors.slice(before, before + 3)))
