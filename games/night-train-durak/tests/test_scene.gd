extends SceneTree
## The real scene: it builds, a real move goes through main's own methods, the save comes back
## as it was written, a fresh scene resumes it, there is exactly one ReduceMotionToggle and
## every QA mode runs. Prints checks=N failures=M; exits 1 on any failure.
const Save = preload("res://scripts/save.gd")
const Rules = preload("res://scripts/rules.gd")
const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: scene test watchdog")
		quit(1))
	call_deferred("_run")


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _run() -> void:
	Save.clear()
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var main := _fresh()
	for i in 4: await process_frame
	expect(main.page is VBoxContainer and main.stage != null, "the scene builds its page and stage")
	expect(main.game["players"] == 2 and main.my_turn() and main.game["phase"] == "attack", "the first hand: two players, the player leads")
	expect(int(main.data["coach"]) == 0 and main.stage.got_it.visible, "a first launch starts with the coach")
	expect(main.stage.help_btn.accessibility_name == "Help", "the ? button is named Help")
	# one real move through main's own method
	var before: int = (main.game["hands"][0] as Array).size()
	var low: int = Rules.sort_hand(main.game["hands"][0], main.game["trump"])[0]
	main.tap_card(low)
	for i in 2: await process_frame
	expect(not (main.game["hands"][0] as Array).has(low), "tapping a card plays it")
	expect(main.game["phase"] == "over" or main.game["turn"] == 0, "after the move it is the player's turn again (or over)")
	expect((main.game["hands"][0] as Array).size() <= before, "the card left the hand")
	# save round-trip
	var saved: Dictionary = main.read_data()
	expect(saved.has("game") and Rules.valid(saved["game"]), "the save holds a valid hand")
	expect(JSON.stringify(Rules.normalised(saved["game"])) == JSON.stringify(main.game), "the saved hand is the hand in play")
	var raw := Save.read_raw()
	expect(int(raw.get("version", 0)) == 1 and raw.has("state"), "the file is {version:1, state:{...}}")
	expect(not FileAccess.file_exists(Save.PATH + ".tmp"), "no temporary file is left behind")
	var snapshot := JSON.stringify(main.game)
	main.queue_free()
	await process_frame
	var again := _fresh()
	for i in 4: await process_frame
	expect(JSON.stringify(again.game) == snapshot, "a fresh scene resumes the hand where it stopped")
	var toggles := again.find_children("ReduceMotionToggle", "CheckButton", true, false)
	expect(toggles.size() == 1, "exactly one ReduceMotionToggle (%d)" % toggles.size())
	for n in ["FeedbackSoundToggle", "FeedbackVibrationToggle", "DisplayLargeTextToggle", "DisplayHighContrastToggle", "FourColourToggle", "PunchToggle",
			"TransferToggle", "NeighboursToggle", "FirstFiveToggle", "NudgeOpenToggle", "NudgeStationToggle", "PrivacyButton", "LanguageButton"]:
		expect(again.find_children(n, "BaseButton", true, false).size() == 1, "the Ticket has %s" % n)
	# the hooks
	again.qa_reset(5)
	expect(int(again.data["coach"]) == Save.COACH_DONE and again.game["bout"] == 0, "qa_reset deals a fresh hand with the coach done")
	var first := JSON.stringify(again.game)
	again.qa_reset(5)
	expect(JSON.stringify(again.game) == first, "qa_reset is deterministic")
	again.qa_play_moves(3)
	expect(JSON.stringify(again.game) != first, "qa_play_moves plays real moves")
	for mode in ["mid", "win", "menu", "help", "ticket36", "arrival", "coach"]:
		again.qa_mode(mode)
		for i in 2: await process_frame
		match mode:
			"mid":
				expect(again.my_turn() and not (again.game["table"] as Array).is_empty(), "mid: a bout is on the table")
			"win":
				expect(again.game["phase"] == "over" and int(again.game["fool"]) != 0, "win: the hand is over and the player is not the fool")
				expect(int(again.data["stats"]["stations"]) == 1, "win: one station reached")
			"menu":
				expect(again.pages["ticket"].visible, "menu: the Ticket is open")
			"help":
				expect(again.pages["help"].visible, "help: the Conductor's card is open")
			"ticket36":
				expect(again.pages["punched"].visible, "ticket36: the punched ticket is open")
			"arrival":
				expect(again.pages["arrival"].visible and again.game["phase"] == "over", "arrival: the Arrival page is open")
			"coach":
				expect(int(again.data["coach"]) == 0 and again.stage.got_it.visible, "coach: the first coach line shows")
	# What a screen reader is told: the trump and the deck, the route, and the cards of the two sheets.
	again.qa_mode("mid")
	for i in 2: await process_frame
	var g: Dictionary = again.game
	var deck: Control = again.stage.table.deck
	var suit_line: String = ["Clubs are trump.", "Diamonds are trump.", "Hearts are trump.", "Spades are trump."][int(g["trump"])]
	expect(deck.is_visible_in_tree() and deck.size.x >= 30.0, "the deck has a place of its own on the table")
	expect(deck.accessibility_name == "%s Cards left in the deck: %d" % [suit_line, (g["talon"] as Array).size()], "the deck is named with the trump suit and what is left (%s)" % deck.accessibility_name)
	expect(again.stage.strip.accessibility_name == "Stations reached: %d" % int(again.data["stats"]["stations"]), "the window is named with the stations reached (%s)" % again.stage.strip.accessibility_name)
	again.open_page("punched", again.stage.table.discard)
	for i in 2: await process_frame
	var grid: Control = again.pages["punched"].grid
	var beaten: Array = g["discard"]
	expect(not beaten.is_empty() and grid.accessibility_name.begins_with("%d of 36 cards are beaten: " % beaten.size()), "the punched ticket says how many cards are punched (%s)" % grid.accessibility_name.left(40))
	for card: int in beaten:
		expect(grid.accessibility_name.contains(Words.card_name(card)), "and names the punched %s" % Words.card_name(card))
	expect(grid.accessibility_name.count(" of ") == beaten.size() + 1, "and no card that is still in play")
	again.pages["punched"].close()
	again.qa_mode("arrival")
	for i in 2: await process_frame
	var lay: Control = again.pages["arrival"].lay
	var parts: PackedStringArray = lay.accessibility_name.trim_prefix("How the deck lay: ").split(", ")
	expect(lay.accessibility_name.begins_with("How the deck lay: ") and parts.size() == 36, "\"how the deck lay\" names all 36 cards (%d)" % parts.size())
	expect(parts[0] == Words.card_name(again.game["deck_order"][0]) and parts[35] == Words.card_name(again.game["deck_order"][35]), "in the order they lay")
	again.pages["arrival"].close()
	expect(again.has_method("read_data") and again.has_method("qa_reset") and again.has_method("qa_play_moves") and again.has_method("qa_mode"), "the QA hooks exist")
	again.queue_free()
	await process_frame
	Save.clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
