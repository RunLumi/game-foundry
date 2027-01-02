extends "res://tests/base.gd"
## The same screens with the clock running, as a player has them: the computer takes its time,
## cards slide, the sweep is stamped, the receipt prints line by line, and leaving a screen in
## the middle of any of it breaks nothing.

const Words = preload("res://scripts/words.gd")


func watchdog_seconds() -> float:
	return 420.0


func run() -> void:
	fresh_save()
	await boot(PHONE, false)
	app.game.settings["speed"] = 2
	app.game.settings["coach"] = 0
	await drawer()
	await turns()
	await leaving()
	await sweep()
	await receipt()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


## Waits until the computer has moved and it is the player's turn again.
func computer_done(limit: float = 9.0) -> bool:
	var waited := 0.0
	while waited < limit:
		if app.screen_name != "play" or (int(app.game.hand["turn"]) == 0 and not app.screen.busy):
			return true
		await wait(0.1)
		waited += 0.1
	return false


## The drawer slides up and comes to rest at the foot of the screen.
func drawer() -> void:
	app.open_drawer()
	await wait(0.6)
	var body := find("DrawerBody") as Control
	expect(body != null and absf(body.position.y + body.size.y - app.stage.size.y) < 1.0, "the drawer slid all the way up")
	await press("Opt_four")
	await wait(0.1)
	body = find("DrawerBody") as Control
	expect(absf(body.position.y + body.size.y - app.stage.size.y) < 1.0, "and does not slide again for a switch")
	await press("Opt_four")
	await press("CloseDrawer")


func turns() -> void:
	app.deal(true, 11)
	await settle(3)
	var card := int(app.game.hand["hands"][0][0])
	await press("Hand_%d" % card)
	await press("Act0")
	var moves: int = (app.game.hand["log"] as Array).size()
	expect(moves == 1, "the player's move is made at once")
	expect(app.screen.busy and find("TurnLine") != null, "the bar says whose turn it is")
	await press("HelpButton")
	await wait(1.2)
	expect((app.game.hand["log"] as Array).size() == 1, "nothing happens behind the recipe card")
	await press("CloseRecipe")
	expect(await computer_done(), "the computer moves once the card is put away")
	expect((app.game.hand["log"] as Array).size() == 2, "exactly one move (%d)" % (app.game.hand["log"] as Array).size())
	for i in 6:
		await take_a_turn(i)
		expect(await computer_done(), "the computer answers move %d" % i)
	var fx := find("Fx")
	await wait(3.0)
	expect(fx == null or fx.get_child_count() == 0, "flying cards and notices tidy themselves away")


func leaving() -> void:
	app.deal(true, 12)
	await settle(3)
	await take_a_turn()
	# Home while they are thinking.
	await press("HomeButton")
	await wait(1.5)
	expect((app.game.hand["log"] as Array).size() == 1, "nobody plays on an empty table")
	await press("Deck")
	expect(await computer_done() and (app.game.hand["log"] as Array).size() == 2, "they move when you come back")
	# Home again while their card is being shown.
	await take_a_turn()
	await wait(0.4)
	app.show_home()
	await wait(1.5)
	await press("Deck")
	expect(await computer_done(), "and again")
	expect((app.game.hand["log"] as Array).size() == 4, "no move is made twice (%d)" % (app.game.hand["log"] as Array).size())


## A sweep is stamped, and the stamp goes.
func sweep() -> void:
	var done := false
	for seed_value in range(1, 200):
		app.deal(true, seed_value)
		await settle(1)
		if int(app.game.hand["turn"]) != 0:
			continue
		var take := QaStates._sweeping_action(app.game.hand)
		if take.is_empty():
			continue
		app.screen.act(take)
		await wait(0.5)
		expect(find("SweepStamp") != null and find("SweepWords") != null, "SWEEP is stamped on the table")
		await wait(3.0)
		expect(find("SweepStamp") == null, "and lifts off again")
		done = true
		break
	if not done:
		# No hand opens with a sweep on offer: find one a few moves in.
		var found := false
		for seed_value in range(1, 200):
			app.instant = true
			app.frozen = true
			app.deal(true, seed_value)
			while app.game.in_hand():
				if int(app.game.hand["turn"]) == 0 and not QaStates._sweeping_action(app.game.hand).is_empty():
					found = true
					break
				app.game.play(app.game.computer_action())
			if found:
				break
		expect(found, "a sweep turns up")
		app.instant = false
		app.frozen = false
		app.show_play()
		await settle(3)
		app.screen.act(QaStates._sweeping_action(app.game.hand))
		await wait(0.5)
		expect(find("SweepStamp") != null, "SWEEP is stamped on the table")
		await wait(3.0)
		expect(find("SweepStamp") == null, "and lifts off again")


func receipt() -> void:
	app.instant = true
	app.frozen = true
	app.deal(true, 40)
	while app.game.in_hand() and not (app.game.hand["deal_no"] == 6 and (app.game.hand["hands"][0] as Array).size() == 1
			and int(app.game.hand["turn"]) == 0):
		app.game.play(app.game.computer_action())
	expect(app.game.in_hand(), "one card short of the end")
	app.instant = false
	app.frozen = false
	app.show_play()
	await settle(3)
	await take_a_turn()
	await wait(4.5)
	expect(app.screen_name == "receipt", "the receipt comes up by itself (%s)" % app.screen_name)
	if app.screen_name != "receipt":
		return
	var lines: int = app.game.score()["lines"].size()
	await wait(0.09 * lines + 0.6)
	expect(not app.screen.printing and (find("Line%d" % (lines - 1)) as Control).modulate.a == 1.0, "every line is printed")
	# Leave while a fresh one is still printing.
	app.show_receipt(true)
	await wait(0.15)
	app.show_home()
	await wait(4.0)
	expect(app.screen_name == "home", "nothing pulls you back")
