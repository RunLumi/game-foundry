extends SceneTree
## From the first launch through whole journeys by main.gd's own moves: bidding, playing, the hint, taking back, the
## last trick, scores added once, leaving and coming back in every place, settings changed in the middle, and random
## fingers that must never break a rule.

const Save = preload("res://scripts/save.gd")
const Hand = preload("res://scripts/hand.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures < 30:
			print("FAIL: ", what)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	_run.call_deferred()


func _open() -> void:
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	for _k in 5:
		await process_frame


func _close() -> void:
	app.queue_free()
	await process_frame


func _run() -> void:
	Display.clear_saved()
	if FileAccess.file_exists(Save.PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(390, 844)
	await _open()
	first_launch()
	tickets()
	playing()
	taking_back()
	last_trick()
	await coming_back()
	await stopping_setting()
	journeys()
	fingers()
	await two_quick_taps()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func first_launch() -> void:
	expect(app.is_first_hand() and app.is_mine() and app.game.phase == "bid" and app.game.bids.is_empty(), "the first hand begins with the player")
	expect(app.tickets.size() == 6 and app.sentence.text.contains("solo"), "six tickets, and a word about the solo")
	app.on_hint()
	expect(app.advised_bid == Hand.SOLO and app.tickets[1].advised, "the hint is a solo (%s)" % app.said)
	app.on_ticket(Hand.SOLO)
	expect(app.game.phase == "play" and app.game.contract == Hand.SOLO and app.game.declarer == 0 and app.is_mine() and app.tickets.is_empty(), "one tap later the player leads in a solo")
	expect(app.sentence.text.begins_with("Win five tricks"), app.sentence.text)
	for _k in 13:
		if app.game.phase == "play":
			QaStage.play(app, 1)
	expect(app.game.phase == "over" and app.game.decided() == 1, "following the hint, the first solo is made")
	expect(app.data["totals"] == [3, -1, -1, -1] and app.data["bids"]["you"][1] == [1, 1], "three points, one from each")
	expect(app.window_view.stopped and app.go_btn.text == "Next hand", "and the train stands at a stop")
	app.on_go()
	expect(app.data["hand_no"] == 1 and app.data["deals"][0] == 1 and not app.is_first_hand(), "the next hand; the chosen first deal is not in the count")


func tickets() -> void:
	app.qa_mode("proposed")
	expect(app.tickets.map(func(t) -> int: return t.bid) == [2, 3, 4, 5, 7, 8], "over a prop: cop and everything higher")
	app.on_ticket(Hand.PROP)
	expect(app.game.turn == 0 and app.game.bids.size() == 2, "a second prop is not taken")
	app.on_ticket(Hand.COP)
	expect(app.game.contract in [Hand.COP, Hand.SOLO, Hand.MISERE, Hand.ABUNDANCE, Hand.OPEN] or app.game.phase == "bid", "a cop is")
	app.qa_mode("overcalled")
	expect(app.tickets.map(func(t) -> int: return t.bid) == [6, 7, 8], "over an abundance: three")
	app.qa_mode("alone")
	expect(app.go_btn.text == "Throw in" and app.tickets.size() == 5, "a prop nobody takes can be thrown in or raised")
	app.on_go()
	expect(app.game.is_thrown_in() and app.data["hand_no"] == 3 and app.go_btn.text == "Deal again", "thrown in")
	var d: int = app.game.dealer
	app.on_go()
	expect(app.data["hand_no"] == 3 and app.game.dealer == (d + 1) % 4, "it does not count, and the next one deals")
	app.qa_mode("suit")
	expect(app.tickets.map(func(t) -> int: return t.suit) == [3, 2, 0, 1] and app.go_btn.disabled, "four suits")
	app.on_hint()
	expect(app.tickets.any(func(t) -> bool: return t.advised), "the hint names one")
	app.on_ticket(2)
	expect(app.game.trumps == 2 and app.game.phase == "play" and app.window_view.trumps == 2, "hearts it is")


func playing() -> void:
	app.qa_mode("mid")
	var before: int = app.game.plays.size()
	var not_now: Array = app.game.hand(0).filter(func(c: int) -> bool: return not c in app.game.legal(0))
	expect(not not_now.is_empty(), "some cards may not be played")
	app.on_card(not_now[0])
	expect(app.game.plays.size() == before and app.refused and app.sentence.text.contains("you have one"), "and are not: %s" % app.sentence.text)
	app.on_hint()
	expect(app.advised in app.game.legal(0) and app.go_btn.text == "Play it" and not app.go_btn.disabled, "the hint names a card")
	app.on_go()
	expect(app.game.plays.size() > before and app.said == "", "and the main button plays it")


func taking_back() -> void:
	app.qa_mode("mid")
	var was := str(app.game.to_dict())
	var card: int = app.game.legal(0)[0]
	app.on_card(card)
	if app.game.phase == "over":
		return
	var after := str(app.game.to_dict())
	expect(app.can_go_back(), "a card can be taken back")
	app.on_back()
	expect(str(app.game.to_dict()) == was and app.is_mine(), "everything is as it was")
	app.on_card(card)
	expect(str(app.game.to_dict()) == after, "the others do the same again")
	app.qa_mode("made")
	expect(not app.can_go_back() and app.back_btn.disabled, "a hand that is over stays over")
	app.qa_mode("bid")
	app.on_ticket(Hand.MISERE)
	while app.can_go_back() and app.game.plays.size() > 0:
		app.on_back()
	if app.game.phase == "play":
		app.on_back()
	expect(app.game.phase == "bid" and app.is_mine(), "back to the bidding")


func last_trick() -> void:
	app.qa_mode("peek")
	expect(app.peek and app.shown_trick() == app.game.last_trick() and app.table_view.plates.filter(func(p: Dictionary) -> bool: return p["best"]).size() == 1, "the last trick, and who took it")
	app.on_last()
	expect(not app.peek and app.shown_trick() == app.game.trick(), "and back")


## Closed and opened again in every state: the same hand, and nothing counted twice.
func coming_back() -> void:
	for state in ["bid", "proposed", "suit", "mid", "open", "made", "lost", "thrown", "end"]:
		app.qa_mode(state)
		app.persist()
		var hand := str(app.game.to_dict())
		var was := str([app.data["totals"], app.data["played"], app.data["bids"], app.data["deals"], app.data["hand_no"]])
		await _close()
		await _open()
		expect(str(app.game.to_dict()) == hand, "%s: the same hand is on the table" % state)
		expect(str([app.data["totals"], app.data["played"], app.data["bids"], app.data["deals"], app.data["hand_no"]]) == was, "%s: nothing is counted twice" % state)
	# Left while the others were thinking: they go on.
	app.qa_mode("wait")
	app.persist()
	await _close()
	await _open()
	expect(app.is_mine() or app.game.phase == "over", "the others finish their turn")


## "Stop a hand once it is decided", switched in the middle of a hand that is decided.
func stopping_setting() -> void:
	app.qa_mode("mid")
	app.data["stops"] = false
	app.settings_changed()
	var guard := 0
	while app.game.phase != "over" and app.game.decided() == 0 and guard < 14:
		guard += 1
		QaStage.play(app, 1)
	expect(app.game.phase == "play" and app.game.decided() != 0, "the hand goes on after it is decided")
	QaStage.play(app, 1)
	if app.game.phase == "play":
		var n: int = app.game.plays.size()
		app.persist()
		await _close()
		await _open()
		expect(app.game.plays.size() == n and app.game.phase == "play", "also after coming back")
		var totals := str(app.data["totals"])
		app.data["stops"] = true
		app.settings_changed()
		if app.game.phase == "play":
			QaStage.play(app, 1)
		expect(app.game.phase == "over" and str(app.data["totals"]) != totals, "switched on again, it ends and counts")
		totals = str(app.data["totals"])
		app.data["stops"] = false
		app.settings_changed()
		app.persist()
		await _close()
		await _open()
		expect(app.game.phase == "over" and str(app.data["totals"]) == totals, "switched off after the end, it stays over and counted once")
	app.data["stops"] = true
	# Switched on, and then taken back to before the end of a trick that had decided the hand: it ends, and counts.
	var tested := 0
	for n in 60:
		app.qa_mode("mid")
		app.data["stops"] = false
		app._deal(3000 + n, 3)
		if not app.game.say(Hand.SOLO):
			continue
		app._others()
		while app.game.phase == "play" and (app.game.decided() == 0 or app.game.trick().is_empty() or not app.is_mine()) and app.game.plays.size() < 48:
			QaStage.play(app, 1)
		if app.game.phase != "play" or app.game.trick().is_empty():
			continue
		app.data["stops"] = true
		app.settings_changed()
		var before: Array = app.data["totals"].duplicate()
		while app.can_go_back() and app.game.phase == "play" and app.game.decided() != 0:
			app.on_back()
		if app.game.phase == "over":
			tested += 1
			expect(app.data["counted"] and app.data["totals"] != before, "a hand ended by taking back is counted (%d)" % n)
	expect(tested > 0, "that was tried (%d)" % tested)


func journeys() -> void:
	app.data["next_length"] = 4
	for level in ["easy", "sharp"]:
		app.data["level"] = level
		app.new_journey()
		var played: int = app.data["played"]
		var guard := 0
		while not app.is_journey_over() and guard < 30:
			guard += 1
			QaStage.play(app, 14)
			expect(app.data["totals"].reduce(func(a: int, b: int) -> int: return a + b, 0) == 0, "points add up to nothing")
			if app.game.phase == "over" and not app.is_journey_over():
				app.on_go()
		expect(app.is_journey_over() and app.data["hand_no"] == 3 and app.data["played"] == played + 1, "four hands are a journey (%s)" % level)
		app.on_go()
		expect(app.sheets.open_name == "ResultSheet", "then the result")
		app.sheets.close_sheets()


func fingers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	app.data["level"] = "easy"
	for n in 1500:
		match rng.randi() % 9:
			0, 1, 2:
				app.on_card(rng.randi() % 52)
			3:
				if app.hand_view.buttons.size() > 0:
					app.on_card(app.hand_view.buttons[rng.randi() % app.hand_view.buttons.size()].card)
			4:
				app.on_ticket(rng.randi() % 9)
			5:
				if app.is_journey_over():
					app.new_journey()
				else:
					app.on_go()
			6:
				if rng.randi() % 4 == 0:
					app.on_hint()
			7:
				app.on_back()
			8:
				app.on_last()
		expect(app.is_mine() or app.game.phase == "over", "it is always the player's turn, or the end")
		expect(app.data["totals"].reduce(func(a: int, b: int) -> int: return a + b, 0) == 0, "points add up to nothing")
		if n % 25 == 0:
			expect(Hand.from_dict(JSON.parse_string(JSON.stringify(app.game.to_dict()))) != null, "the hand can be saved")


## With animation: the second of two quick taps must not pass, lead or deal.
func two_quick_taps() -> void:
	app.qa_mode("made")
	app.instant = false
	app._guarded = 0
	app.on_go()
	var deals: int = app.data["deals"][0]
	app.on_go()
	expect(app.data["deals"][0] == deals and app.game.bids.filter(func(b: Array) -> bool: return b[0] == 0).is_empty(), "the second tap does nothing")
	var from := Time.get_ticks_msec()
	while not app.is_mine() and app.game.phase != "over" and Time.get_ticks_msec() - from < 12000:
		await process_frame
	expect(app.is_mine() or app.game.phase == "over", "the others speak in time (%d ms)" % (Time.get_ticks_msec() - from))
	app.instant = true
