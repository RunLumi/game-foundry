extends "res://tests/base.gd"
## A second tap that arrives just after the screen changed, made with real input events as a
## finger makes them: it must press nothing on the new screen. The screens are still (no
## tweens), so nothing but the game's own hold on taps can stop it. The two worst places, the
## recipe card's way back and the opened pack's way back, must not lie on the move button or
## on "Next hand" at all.

const SIZES := [Vector2i(320, 568), Vector2i(360, 640), Vector2i(375, 667), Vector2i(450, 600), Vector2i(390, 763)]
## The gap inside a double tap.
const GAP := 0.12


func watchdog_seconds() -> float:
	return 420.0


func run() -> void:
	fresh_save()
	await sanity()
	for size in SIZES:
		await recipe(size)
		await pack(size)
	for size in [Vector2i(320, 568), Vector2i(375, 667)]:
		await transitions(size)
		await last_card(size)


## Waits until the game is taking taps again, however slow the machine.
func rest() -> void:
	await settle(3)
	var waited := 0
	while not app._holds.is_empty() and waited < 2000:
		await process_frame
		waited += 1
	expect(app._holds.is_empty(), "the hold on taps ends")


## Waits on the wall clock, as a finger does.
func pause(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func tap(at: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.button_mask = MOUSE_BUTTON_MASK_LEFT
	down.pressed = true
	down.position = at
	down.global_position = at
	root.push_input(down)
	var up := down.duplicate() as InputEventMouseButton
	up.pressed = false
	up.button_mask = 0
	root.push_input(up)
	await settle(2)


func spot(node_name: String) -> Vector2:
	var node := find(node_name) as Control
	expect(node != null, "%s is on the %s screen" % [node_name, app.screen_name])
	return node.get_global_rect().get_center() if node != null else Vector2(-100, -100)


## Taps once, then again at the same place, and says what the second tap pressed.
func second_tap(at: Vector2) -> Array:
	await tap(at)
	await settle(4)
	var hit: Array = []
	for node in app.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		b.pressed.connect(func() -> void: hit.append(String(b.name)))
		b.toggled.connect(func(_on: bool) -> void: hit.append(String(b.name)))
	await pause(GAP)
	await tap(at)
	return hit


func check_second(at: Vector2, label: String) -> void:
	var hit := await second_tap(at)
	expect(hit.is_empty(), "%s: the second tap presses nothing (%s)" % [label, ", ".join(hit)])
	await rest()


## The made taps do work when nothing holds them: without this the rest would prove nothing.
func sanity() -> void:
	await boot()
	app.frozen = true
	app.deal(true, 5)
	await rest()
	await tap(spot("HelpButton"))
	expect(app.overlay != null, "a made tap presses a button")
	await rest()
	await tap(spot("CloseRecipe"))
	expect(app.overlay == null, "and closes the card again")


func start_hand(size: Vector2i) -> void:
	fresh_save()
	await boot(size)
	app.frozen = true
	app.game.settings["coach"] = 3
	app.deal(true, 5)
	await settle(3)
	app.screen.pick(int(app.game.hand["hands"][0][0]))
	await settle(3)


func recipe(size: Vector2i) -> void:
	await start_hand(size)
	var move := find("Act0") as Control
	expect(move != null, "%s: a move button is out" % size)
	var under := move.get_global_rect()
	app.open_recipe(0)
	await rest()
	var at := Vector2.ZERO
	var taps := 0
	while app.overlay != null and taps < 20:
		var over := find("TurnOver") as Control
		expect(not over.get_global_rect().intersects(under), "%s: the card's button (%s) is not on the move button (%s)" % [size, over.get_global_rect(), under])
		at = over.get_global_rect().get_center()
		await tap(at)
		await pause(0.2)
		taps += 1
		if app.overlay != null and String(app.overlay.find_child("TurnOver", true, false).text) == I18n.t("Back to the table"):
			break
	expect(app.overlay != null, "%s: on the last face" % size)
	at = spot("TurnOver")
	await check_second(at, "%s, back to the table" % size)
	expect(app.overlay == null and (app.game.hand["log"] as Array).is_empty(), "%s: no move was made" % size)
	app.open_recipe(0)
	await rest()
	await check_second(spot("CloseRecipe"), "%s, closing the card" % size)


func finished(size: Vector2i) -> void:
	fresh_save()
	await boot(size)
	app.frozen = true
	QaStates._finished_hand(app.game, 1)
	app.show_receipt()
	await rest()


func pack(size: Vector2i) -> void:
	await finished(size)
	var next := (find("NextHand") as Control).get_global_rect()
	await tap(spot("OpenPack"))
	await rest()
	var back := find("BackButton") as Control
	expect(back != null and not back.get_global_rect().intersects(next),
		"%s: the way back from the pack is not on Next hand" % size)
	var hands := int(app.game.match_state["hands"])
	await check_second(spot("BackButton"), "%s, back to the receipt" % size)
	expect(app.screen_name == "receipt" and int(app.game.match_state["hands"]) == hands and app.game.hand_over(), "%s: no hand was dealt" % size)


func transitions(size: Vector2i) -> void:
	fresh_save()
	await boot(size)
	app.frozen = true
	app.game.settings["coach"] = 3
	await rest()
	await check_second(spot("Deck"), "%s, dealing from the deck" % size)
	expect(app.screen_name == "play", "%s: dealt" % size)
	await check_second(spot("HomeButton"), "%s, back to the table" % size)
	var seed_kept: int = app.game.hand["seed"]
	await check_second(spot("NewGameTag"), "%s, asking for a new game" % size)
	expect(app.screen.asking >= 0 and app.game.hand["seed"] == seed_kept, "%s: the note waits for an answer" % size)
	await check_second(spot("NoteNo"), "%s, keep playing" % size)
	await check_second(spot("NewGameTag"), "%s, asking again" % size)
	await check_second(spot("NoteYes"), "%s, yes, deal" % size)
	app.show_home()
	await rest()
	await check_second(spot("Mug"), "%s, opening the drawer" % size)
	# Larger text lays the drawer out again under the finger.
	await check_second(spot("Opt_large"), "%s, switching Larger text" % size)
	expect(bool(app.game.settings["large"]), "%s: and it stays switched on" % size)
	app.game.settings["large"] = false
	app.apply_settings()
	app.screen.rebuild()
	app.overlay.rebuild()
	await rest()
	await check_second(spot("CloseDrawer"), "%s, closing the drawer" % size)
	await tap(spot("Mug"))
	await rest()
	await check_second(Vector2(20, 5), "%s, tapping outside the drawer" % size)
	expect(app.overlay == null, "%s: the drawer is shut" % size)
	await check_second(spot("ReceiptPad"), "%s, opening the score pad" % size)
	await check_second(spot("BackButton"), "%s, back from the score pad" % size)
	await check_second(spot("RecipeCardProp"), "%s, opening the rules at home" % size)
	app.close_overlay()
	await finished(size)
	await check_second(spot("HomeButton"), "%s, home from the receipt" % size)
	app.show_receipt()
	await rest()
	await check_second(spot("OpenPack"), "%s, opening the pack" % size)
	app.show_receipt()
	await rest()
	await check_second(spot("NextHand"), "%s, next hand" % size)
	await tap(spot("HelpButton"))
	expect(app.overlay != null, "%s: after a moment taps work again" % size)


## The receipt comes up by itself when the last card is played: the finger may still be there.
func last_card(size: Vector2i) -> void:
	fresh_save()
	await boot(size)
	app.frozen = true
	app.game.settings["coach"] = 3
	app.deal(true, 40)
	while app.game.in_hand() and not (app.game.hand["deal_no"] == 6 and (app.game.hand["hands"][0] as Array).size() == 1
			and int(app.game.hand["turn"]) == 0):
		app.game.play(Rules.legal_actions(app.game.hand)[0])
	expect(app.game.in_hand() and int(app.game.hand["turn"]) == 0, "%s: one card left" % size)
	app.frozen = false
	app.screen.rebuild()
	await settle(3)
	app.screen.pick(int(app.game.hand["hands"][0][0]))
	await rest()
	# The right-hand part of the move button, which the receipt's "Next hand" takes over.
	var move := (find("Act0") as Control).get_global_rect()
	await check_second(Vector2(move.position.x + move.size.x * 0.8, move.get_center().y), "%s, the last card" % size)
	expect(app.screen_name == "receipt" and app.game.hand_over(), "%s: the receipt is up and nothing was pressed on it (%s)" % [size, app.screen_name])
