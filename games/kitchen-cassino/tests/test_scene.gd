extends "res://tests/base.gd"
## The screens one by one on the real scene: the home table and its objects, a fresh deal with
## the pack's mark, what a picked card offers, that a tap never moves a card, the reasons
## shown for a move that cannot be made, the hint, the computer's turn and back.

const Words = preload("res://scripts/words.gd")
const Deal = preload("res://scripts/deal.gd")
const Main = preload("res://scripts/main.gd")
const Play = preload("res://scripts/kitchen_play.gd")


func run() -> void:
	fresh_save()
	await boot()
	await home()
	await deal_and_coach()
	await selecting()
	await refusals()
	await hint()
	await computer()
	await back()
	await captures()


func home() -> void:
	expect(app.screen_name == "home", "the game opens on the table")
	for name in ["Seat0", "Seat1", "Seat2", "Deck", "ReceiptPad", "RecipeCardProp", "Mug"]:
		var thing := find(name) as Button
		expect(thing != null, "the table holds %s" % name)
		if thing == null:
			continue
		var caption: Array = thing.find_children("*", "Label", true, false)
		expect(not caption.is_empty() and caption[-1].text != "", "%s has a written label" % name)
		expect(thing.size.x >= 44 and thing.size.y >= 44, "%s is at least 44 px (%s)" % [name, thing.size])
		expect(thing.accessibility_name != "", "%s has a name for a screen reader" % name)
	# The plan of the page: no column of menu buttons. The objects stand at different places.
	var lefts := {}
	for name in ["Seat0", "Seat1", "Seat2", "Deck", "ReceiptPad", "RecipeCardProp", "Mug"]:
		lefts[int((find(name) as Control).position.x / 20.0)] = true
	expect(lefts.size() >= 4, "home is a table of things, not a column (%d columns of places)" % lefts.size())
	expect(find("NewGameTag") == null, "no second new-game tag before a game")
	await press("Seat2")
	expect(int(app.game.settings["level"]) == 2, "tapping a place setting picks that relative")
	expect((find("Seat2") as Button).get_meta("picked"), "and deals them in")
	await press("Seat0")


func deal_and_coach() -> void:
	app.frozen = true
	await press("Deck")
	expect(app.screen_name == "play" and app.game.in_hand(), "the deck deals a hand")
	var state: Dictionary = app.game.hand
	expect((state["hands"][0] as Array).size() == 4 and (state["table"] as Array).size() == 4, "four cards each and four on the table")
	expect(int(state["turn"]) == 0, "the player leads the first hand")
	var mark: String = Deal.fingerprint(int(state["seed"]), Deal.shuffle(int(state["seed"])))
	var slip := find("SlipLine") as Label
	expect(slip != null and slip.text.contains(mark), "the pack's mark is shown before the first card (%s)" % mark)
	expect(find("HelpButton") != null and (find("HelpButton") as Button).text == "?", "a ? button on the play screen")
	for c in state["hands"][0]:
		expect(find("Hand_%d" % c) != null, "hand card %d is a button" % c)
	for c in state["table"]:
		expect(find("Table_%d" % c) != null, "table card %d is a button" % c)
	var coach := find("CoachTag")
	expect(coach != null and coach.get_meta("step") == 0, "the first lesson points at the hand")
	expect(find("Act0") == null, "no move button before a card is picked")


func selecting() -> void:
	var state: Dictionary = app.game.hand
	var card := int(state["hands"][0][0])
	var before: int = (state["log"] as Array).size()
	await press("Hand_%d" % card)
	expect((app.game.hand["log"] as Array).size() == before, "a tap on a card does not move it")
	expect(app.screen.sel == card, "the tapped card is picked up")
	expect(int(app.game.settings["coach"]) == 1, "the lesson moves on when a card is tapped")
	var takes: Array = Rules.captures_for(app.game.hand, card)
	if takes.is_empty():
		expect(app.screen.sel_loose.is_empty(), "nothing marked when nothing can be taken")
	else:
		var first: Dictionary = Play.best_take(app.game.hand, takes)
		expect(app.screen.sel_loose == first["loose"] and app.screen.sel_builds == first["builds"], "the best take is marked")
		for c in first["loose"]:
			expect((find("Table_%d" % c) as Button).chosen, "marked cards have the yellow ring")
	var offered: Array = Rules.action_for_selection(app.game.hand, card, app.screen.sel_loose, app.screen.sel_builds)
	expect(app.screen.actions().size() == offered.size(), "the buttons come from the rules")
	for i in app.screen.actions().size():
		var key := find("Act%d" % i) as Button
		expect(key != null and key.text == Words.action_label(app.game.hand, app.screen.actions()[i]), "button %d says its move in words and numbers" % i)
	await press("Hand_%d" % card)
	expect(app.screen.sel == -1 and find("Act0") == null, "a second tap puts the card down")
	var loose := int(app.game.hand["table"][0])
	await press("Table_%d" % loose)
	expect((find("SlipLine") as Label).text == I18n.t("Tap one of your cards first."), "a table card alone asks for a hand card")


## A selection that does nothing says why, in the rules' own terms.
func refusals() -> void:
	var seen := {}
	for seed_value in range(1, 40):
		app.deal(true, seed_value)
		await settle(2)
		var state: Dictionary = app.game.hand
		for card in state["hands"][0]:
			for other in state["table"]:
				var offered: Array = Rules.action_for_selection(state, card, [other], [])
				if not offered.is_empty():
					continue
				var code: String = Rules.why_not(state, card, [other], [])
				if seen.has(code):
					continue
				app.screen.sel = int(card)
				app.screen.sel_loose = [int(other)]
				app.screen.sel_builds = []
				app.screen.refresh()
				var line := (find("SlipLine") as Label).text
				expect(line != "" and line == app.screen.refusal(), "code %s is explained on the slip: '%s'" % [code, line])
				expect(find("Act0") == null, "and offers no button")
				seen[code] = line
		if seen.size() >= 3:
			break
	expect(seen.size() >= 3, "several kinds of refusal were seen (%s)" % [seen.keys()])
	for code in ["face_one_only", "faces_cannot_build", "sum", "no_card_to_take_it", "keep_your_card",
			"owner_cannot_trail", "build_exists", "over_ten", "no_such_build", "nothing_taken"]:
		var said := Words.why(code, 5, 8)
		expect(said != "" and not said.contains("{") and said != I18n.t("That move is not allowed."), "%s has its own words: %s" % [code, said])


func hint() -> void:
	app.deal(true, 5)
	await settle(3)
	await press("HintButton")
	var action: Dictionary = app.last_hint.get("action", {})
	expect(not action.is_empty(), "the lamp finds a move")
	if action.is_empty():
		return
	expect(Rules.check(app.game.hand, action) == "", "the hinted move is legal")
	expect(app.screen.sel == action["card"], "the hint is shown on the table first: its card is picked up")
	for c in action.get("loose", []):
		expect((find("Table_%d" % c) as Button).chosen, "its table cards are marked")
	expect(app.screen.actions().has(action), "and the button that makes it is there")
	expect((app.game.hand["log"] as Array).is_empty(), "a hint moves nothing")
	expect((find("SlipLine") as Label).text == I18n.t("Marked for you. Tap ? to see why."), "the reason waits behind ?")


func computer() -> void:
	app.frozen = false
	app.deal(true, 11)
	await settle(3)
	await take_a_turn()
	await settle(6)
	var log: Array = app.game.hand["log"]
	expect(log.size() >= 2 and int(app.game.hand["turn"]) == 0, "the computer answers (%d moves)" % log.size())
	expect(app.screen.move.get("seat", -1) == 1, "the slip shows the computer's move")
	var line := (find("SlipLine") as Label).text
	expect(line.contains(I18n.t("Nan")), "in words, with its name: %s" % line)
	var sum := find("SlipSum")
	expect(sum != null and not sum.items.is_empty(), "and written with little cards")
	# The slip survives a restart: it is rebuilt from the saved log.
	var last: Dictionary = app.screen.move.duplicate(true)
	await boot()
	app.pick_up()
	await settle(3)
	expect(app.screen.move.get("card") == last["card"] and app.screen.move.get("seat") == last["seat"], "the last move is still on the slip after a restart")


func back() -> void:
	app.open_recipe(0)
	await settle(3)
	app.go_back()
	await settle(3)
	expect(app.overlay == null and app.screen_name == "play", "back closes the recipe card first")
	app.go_back()
	await settle(3)
	expect(app.screen_name == "home", "then returns to the table")
	app.screen.ask_new_game((app.game.level() + 1) % 3)
	await settle(3)
	expect(app.screen.asking >= 0, "a new game asks first")
	app.go_back()
	await settle(3)
	expect(app.screen.asking < 0 and app.game.in_hand(), "back keeps the game")


## Every state tools/qa_shot.gd asks for is what its name says, and none is saved.
func captures() -> void:
	var expected := {"home": "home", "deal": "play", "play": "play", "build": "play", "sweep": "play", "receipt": "receipt",
		"pack": "pack", "help": "play", "settings": "home", "large": "play"}
	expect(QaStates.MODES == expected.keys(), "the capture modes are the contract's ten")
	for mode in expected:
		fresh_save()
		await boot()
		app.qa_mode(mode)
		await settle(5)
		expect(app.screen_name == expected[mode], "qa %s shows %s (%s)" % [mode, expected[mode], app.screen_name])
		expect(not FileAccess.file_exists(Keeper.PATH), "qa %s saves nothing" % mode)
		match mode:
			"deal":
				expect((app.game.hand["log"] as Array).is_empty() and find("SlipLine").text.contains(app.game.fingerprint()), "a fresh hand with its mark")
			"play", "large":
				expect(app.screen.sel >= 0 and not app.screen.actions().is_empty() and app.screen.actions()[0]["type"] == "capture", "%s has a take selected" % mode)
				expect(bool(app.game.settings["large"]) == (mode == "large"), "Larger text only for large")
			"build":
				expect((app.game.hand["builds"] as Array).any(func(b: Dictionary) -> bool: return b["owner"] == 0), "your build is pegged on the table")
			"sweep":
				expect(find("SweepStamp") != null and (app.game.hand["table"] as Array).is_empty(), "the table is swept and stamped")
			"receipt", "pack":
				expect(app.game.hand_over(), "%s is of a finished hand" % mode)
			"help":
				expect(app.overlay != null and app.overlay.name == "RecipeCard", "the recipe card is open")
			"settings":
				expect(app.overlay != null and app.overlay.name == "Drawer", "the drawer is open")
