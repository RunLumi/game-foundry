extends SceneTree
## The flow of a hand on the real scene: the coach advances on the real actions it teaches, a
## whole hand played from a fixed seed reaches Arrival, and in the next hand the seat on the
## fool's right attacks the fool. Prints checks=N failures=M.
const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Words = preload("res://scripts/words.gd")
const Display = preload("res://scripts/kit/display.gd")
const Ai = preload("res://scripts/ai.gd")
const Qa = preload("res://scripts/qa.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: watchdog")
		quit(1))
	call_deferred("_run")


func _done() -> void:
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)


func _scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


## A player who takes everything and leads the highest card: a likely fool.
func _play_badly(main: Node) -> void:
	if main.game["phase"] == "attack":
		main.tap_card(Rules.sort_hand(main.game["hands"][0], main.game["trump"])[-1])
	else:
		main.tap_main()


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var main := _scene()
	for i in 4: await process_frame
	# The coach: each line shows in its own moment and goes when that action is really done.
	var seen := {0: false, 1: false, 2: false}
	var guard := 0
	while int(main.data["coach"]) != Save.COACH_DONE and guard < 200:
		guard += 1
		if main.game["phase"] == "over":
			main.next_hand()
			continue
		var lesson: int = main._lesson(main.game)
		var before: int = main.data["coach"]
		if lesson >= 0:
			seen[lesson] = true
			expect(main.stage.status.text == Words.COACH[lesson], "coach line %d is on the status line" % lesson)
			expect(main.stage.got_it.visible, "Got it is offered with coach line %d" % lesson)
		var phase: String = main.game["phase"]
		main.qa_play_moves(1)
		var gained: int = int(main.data["coach"]) & ~before
		var bit: int = [1, 2, 4][lesson] if lesson >= 0 else 0
		expect(gained == 0 or gained == bit, "only the line on screen can be learned (had %d, gained %d)" % [before, gained])
		if phase == "attack" and lesson == 0:
			expect(gained == 1, "leading a card ticks off the first line")
	expect(seen[0] and seen[1] and seen[2], "all three coach lines were shown (%s)" % str(seen))
	expect(int(main.data["coach"]) == Save.COACH_DONE, "the coach is finished after the three real actions")
	expect(not main.stage.got_it.visible, "no coach line once it is finished")
	# Got it ends it at once.
	main.qa_mode("coach")
	expect(main.stage.got_it.visible and int(main.data["coach"]) == 0, "a first launch coaches again")
	main.stage.got_it.pressed.emit()
	expect(int(main.data["coach"]) == Save.COACH_DONE and not main.stage.got_it.visible, "Got it ends the coach")
	# A wrong card is refused with a reason and changes nothing.
	main.qa_mode("mid")
	var snapshot := JSON.stringify(main.game)
	var wrong := -1
	for c: int in main.game["hands"][0]:
		if not main.playable().has(c):
			wrong = c
	if wrong >= 0:
		main.tap_card(wrong)
		expect(JSON.stringify(main.game) == snapshot and main.stage.status.text == "That card does not beat it.", "a card that cannot beat is refused with a reason")
	# A card of the attack's rank that cannot be passed on gets that reason, not "does not beat it".
	var found := 0
	for seed_value in range(1, 400):
		if found >= 3:
			break
		var s: Dictionary = Rules.new_hand(3, seed_value, {"transfer": true, "neighbours_only": false, "first_five": true}, 2)
		s = Rules.play(s, Rules.legal(s)[0])
		if int(s["turn"]) != 0 or s["phase"] != "defend":
			continue
		# Seat 1 is left with one card, so two cards cannot be passed on to it.
		while (s["hands"][1] as Array).size() > 1:
			(s["talon"] as Array).insert(1, (s["hands"][1] as Array).pop_back())
		var lying: int = s["table"][0][0]
		for c: int in s["hands"][0]:
			if c % 9 == lying % 9 and not Rules.beats(c, lying, s["trump"]):
				found += 1
				main.qa_reset(5)
				main.game = s
				main._show_now()
				expect(not main.playable().has(c), "seed %d: the card of the same rank cannot be played" % seed_value)
				main.tap_card(c)
				expect(main.stage.status.text == "This attack cannot be passed on." and main.game == s, "a card that cannot be passed on is refused with that reason (%s)" % main.stage.status.text)
				for other: int in s["hands"][0]:
					if other % 9 != lying % 9 and not Rules.beats(other, lying, s["trump"]):
						main.tap_card(other)
						expect(main.stage.status.text == "That card does not beat it.", "a card of another rank that does not beat is told so")
						break
				break
	expect(found >= 3, "hands where an attack cannot be passed on were found (%d)" % found)
	var off: Dictionary = Rules.new_hand(2, 3, {"transfer": false, "neighbours_only": false, "first_five": true})
	off["phase"] = "defend"
	off["table"] = [[int(off["hands"][1][0]), -1]]
	expect(Words.refusal(off, int(off["hands"][1][0]) % 9 + 9 * ((int(off["hands"][1][0]) / 9 + 1) % 4)) != "This attack cannot be passed on.", "with transfer switched off nothing is said about passing on")
	var adding: Dictionary = off.duplicate(true)
	adding["phase"] = "offer"
	expect(Words.refusal(adding, 0) == "Only a rank that is on the table.", "throwing in: the rank is the reason")
	# A bout that ends because no more may be added says so; a bout everybody passed on does not.
	var full_notes := 0
	var plain_notes := 0
	var silent := 0
	var shown_blank := 0
	for seed_value in range(40, 64):
		var s: Dictionary = Rules.new_hand(2 + seed_value % 3, seed_value, {"transfer": seed_value % 2 == 0, "neighbours_only": false, "first_five": true})
		var frames: Array = []
		var turns := 0
		while s["phase"] != "over" and turns < 600:
			turns += 1
			var seat: int = s["turn"]
			var move: Dictionary = Ai.choose(Rules.view(s, seat), 1, seed_value + turns)
			var after: Dictionary = Rules.play(s, move)
			var note := Words.note(s, after, seat, move)
			var swept: bool = not (s["table"] as Array).is_empty() and (after["table"] as Array).is_empty()
			if swept and after["phase"] != "over":
				var by_card: bool = move["t"] == "attack" or move["t"] == "defend"
				var defender_cards: int = (s["hands"][s["defender"]] as Array).size() - (1 if move["t"] == "defend" else 0)
				var lying: int = (s["table"] as Array).size() + (1 if move["t"] == "attack" else 0)
				var open: int = Rules.unbeaten(s["table"]) + (1 if move["t"] == "attack" else (-1 if move["t"] == "defend" else 0))
				var is_full: bool = by_card and (lying >= int(s["limit"]) or open >= defender_cards)
				expect(note.begins_with("The table is full. ") == is_full, "seed %d: \"the table is full\" is said exactly when no more may be added (%s after %s)" % [seed_value, note, move["t"]])
				full_notes += 1 if is_full else 0
				plain_notes += 0 if is_full else 1
			# What main would play back for this move.
			var moment := {"s": after, "note": note, "by": seat, "swept": swept, "silent": seat != 0 and move["t"] == "pass" and not swept and after["phase"] != "over"}
			frames.append(moment)
			if int(after["turn"]) == 0 or after["phase"] == "over":
				var shown: Array = main.shown_frames(frames)
				silent += frames.size() - shown.size()
				expect(shown.back() == frames.back(), "the last moment is always shown: it carries the state")
				for k in shown.size() - 1:
					if int(shown[k]["by"]) != 0 and str(shown[k]["note"]) == "":
						shown_blank += 1
				frames = []
			s = after
	expect(full_notes > 5 and plain_notes > 5, "bouts ended both ways (%d full, %d passed)" % [full_notes, plain_notes])
	expect(silent > 20 and shown_blank == 0, "no computer move is played back as a blank wait (%d passes skipped, %d blank moments left)" % [silent, shown_blank])
	# The same through main's own methods: a move's frames carry the mark, and playback drops them.
	Qa.reset(main, 9, 4)
	var marked := 0
	for n in 40:
		if main.game["phase"] == "over":
			break
		var move: Dictionary = Rules.legal(main.game)[0]
		main._frames.clear()
		main._apply(0, move)
		main._run_others()
		for f: Dictionary in main._frames:
			marked += 1 if bool(f["silent"]) else 0
			expect(not bool(f["silent"]) or (int(f["by"]) != 0 and str(f["note"]) == ""), "only a computer's pass is marked silent")
		main._after()
		main._play_back()
		expect(not main.busy(), "playback is over at once in a headless run")
	expect(marked > 0, "a four-player hand has computer passes (%d)" % marked)
	# Start a new journey: one tap only asks; the second tap on the same button clears.
	main.qa_mode("win")
	main.open_page("ticket", main.stage.menu_btn)
	var ticket: Control = main.pages["ticket"]
	var again_btn: Button = ticket.find_child("NewJourneyButton", true, false)
	var hands_before: int = main.data["stats"]["hands"]
	var journey_before: int = main.data["journey"]
	expect(hands_before > 0 and again_btn.text == "Start a new journey", "a journey with a hand played, and the button as it is")
	again_btn.pressed.emit()
	expect(int(main.data["stats"]["hands"]) == hands_before and int(main.data["journey"]) == journey_before and ticket.visible, "one tap clears nothing")
	expect(again_btn.text == "Tap again to clear the journey" and ticket.journey_armed, "and the button asks for a second tap")
	ticket._journey_timer.timeout.emit()
	expect(again_btn.text == "Start a new journey" and not ticket.journey_armed, "after a few seconds the button is as before")
	again_btn.pressed.emit()
	ticket.close()
	expect(not ticket.journey_armed and int(main.data["stats"]["hands"]) == hands_before, "closing the Ticket forgets the first tap")
	main.open_page("ticket", main.stage.menu_btn)
	again_btn.pressed.emit()
	expect(int(main.data["stats"]["hands"]) == hands_before, "so the next tap is a first tap again")
	again_btn.pressed.emit()
	expect(int(main.data["stats"]["hands"]) == 0 and int(main.data["journey"]) != journey_before, "the second tap clears the journey")
	expect(again_btn.text == "Start a new journey" and ticket.JOURNEY_SECONDS <= 6.0, "and the button is as before")
	# The computer's moves are chosen at once: nothing is pending after a move.
	main.qa_reset(21)
	main.qa_play_moves(1)
	expect(not main.busy() and (main.game["phase"] == "over" or main.game["turn"] == 0), "after a move the others have already answered")
	# A whole hand from a fixed seed.
	var fools := {}
	for seed_value in [21, 22, 23, 24, 25, 26, 27, 28, 29, 30]:
		main.qa_reset(seed_value)
		var n := 0
		while main.game["phase"] != "over" and n < 400:
			n += 1
			if seed_value % 2 == 1:
				main.qa_play_moves(1)
			else:
				_play_badly(main)
		expect(main.game["phase"] == "over", "seed %d: the hand ends (%d moves)" % [seed_value, n])
		var fool: int = main.game["fool"]
		if seed_value == 21:
			expect(main.pages["arrival"].visible, "the Arrival page opens when the hand is over")
			expect(main.pages["arrival"].headline.text == Words.ending(main.game), "Arrival says who is the fool")
			expect((main.pages["arrival"].lay.data["order"] as Array).size() == 36, "Arrival shows how all 36 cards lay")
			expect(int(main.data["stats"]["hands"]) == 1, "one hand is counted once")
			expect(int(main.data["stats"]["stations"]) == (0 if fool == 0 else 1) and int(main.data["stats"]["teas"]) == (1 if fool == 0 else 0),
				"not the fool: a station further; the fool: a tea, and no station lost")
			var result := JSON.stringify(main.game)
			main.qa_reset(21)
			while main.game["phase"] != "over":
				main.qa_play_moves(1)
			expect(JSON.stringify(main.game) == result, "the same seed and the same play give the same hand")
		if fool >= 0 and not fools.has(fool):
			fools[fool] = true
			# Next hand through the page's own button.
			main.pages["arrival"].next_btn.pressed.emit()
			var g: Dictionary = main.game
			expect(not main.pages["arrival"].visible and g["phase"] != "over" and int(main.data["hand_no"]) == 2, "Next hand deals the next hand")
			expect(int(g["bout"]) == 0 and int(g["defender"]) == fool and int(g["lead"]) == posmod(fool - 1, int(g["players"])),
				"after fool %d, the seat on the fool's right attacks the fool (lead %d, defender %d)" % [fool, g["lead"], g["defender"]])
	expect(fools.has(0) and fools.has(1), "both a lost and a not-lost hand were seen (%s)" % str(fools.keys()))
	main.queue_free()
	await process_frame
	Save.clear()
	_done()
