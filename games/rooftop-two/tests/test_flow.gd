extends SceneTree
## The game as it is played on the real scene: the first hand can be won in a few taps by following the hint; cards
## are lifted, refused and played; passing, taking back, what can be played; a hand is counted once; the same deal
## with other cards leaves the match alone; a match ends; everything survives closing; and 1,500 random moves.

const Save = preload("res://scripts/save.gd")
const Deal = preload("res://scripts/deal.gd")
const Combo = preload("res://scripts/combo.gd")
const Display = preload("res://scripts/kit/display.gd")

var checks := 0
var failures := 0
var app = null


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: ", what)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("flow test watchdog")
		quit(1))
	run.call_deferred()


func _frames(n: int = 2) -> void:
	for _k in n:
		await process_frame


func _start(d: Dictionary) -> void:
	if app != null:
		app.queue_free()
		await _frames()
	d["lang"] = "en"
	Save.write(d)
	app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await _frames(4)


func run() -> void:
	root.size = Vector2i(390, 844)
	Display.clear_saved()
	await first_hand()
	await hands_on()
	await counting()
	await other_cards()
	await hint_in_time()
	await moving_pictures()
	await random_moves()
	app.queue_free()
	await _frames()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func first_hand() -> void:
	await _start(Save.defaults())
	expect(app.is_mine() and app.game.is_first() and 0 in app.game.hand(0), "the first hand begins with the player")
	expect(app.sentence.text.begins_with("You hold the three of diamonds"), "and says why")
	var taps := 0
	while not app.game.is_over() and taps < 30:
		app.on_hint()
		app.on_go()
		taps += 2
	expect(app.game.winner == 0 and taps <= 14, "following the hint wins it in %d taps" % taps)
	expect(app.data["first"] == [1, 1] and app.data["dealt"][0] == 0, "it counts for the match, but not as a deal by chance")
	app.next_hand()
	expect(app.data["dealt"][0] == 1 and not app.is_first_hand(), "the next one is dealt by chance")


func hands_on() -> void:
	app.qa_mode("pair")
	var hand: Array = app.game.hand(0).duplicate()
	var before: int = app.game.plays.size()
	app.on_card(hand[0])
	expect(app.picked == [hand[0]] and app.go_btn.disabled and app.sentence.text == "Only a pair can answer.", "one card does not answer a pair")
	app.on_go()
	expect(app.game.plays.size() == before, "and cannot be played")
	app.on_card(hand[0])
	expect(app.picked.is_empty() and app.go_btn.text == "Pass" and not app.go_btn.disabled, "put back: one may pass")
	for c in hand.slice(0, 5):
		app.on_card(c)
	app.on_card(hand[6])
	expect(app.picked == [hand[6]], "a sixth card starts afresh")
	app.on_card(hand[6])
	app.on_ways()
	expect(app.picked == app.game.options()[0] and app.way == 0 and not app.go_btn.disabled, "the fan lifts the lowest answer")
	for _k in app.ways.size():
		app.on_ways()
	expect(app.way == 0, "and comes round again")
	var can: Array = app.picked.duplicate()
	app.on_go()
	expect(app.game.plays[before] == [0, can] and not can[0] in app.game.hand(0), "the pair is played")
	if app.is_mine():
		app.on_back()
		expect(app.game.plays.size() == before and app.game.hand(0) == hand, "and taken back")
	app.qa_mode("stuck")
	expect(app.ways_btn.disabled and app.sentence.text.contains("Pass."), "nothing to play is said")
	before = app.game.plays.size()
	app.on_go()
	expect(app.game.plays[before] == [0, []], "passing")
	app.qa_mode("wait")
	app.on_card(app.game.hand(0)[0])
	expect(app.picked.size() == 1 and app.go_btn.disabled, "cards can be sorted out while the others think, but not played")


func counting() -> void:
	app.qa_mode("lost")
	var g = app.game
	var totals: Array = app.data["totals"].duplicate()
	expect(totals == [9 + g.points()[0], 14 + g.points()[1], 6 + g.points()[2], 21 + g.points()[3]], "the cards left are added")
	app._count_up()
	expect(app.data["totals"] == totals, "only once")
	var saved := Save.read()
	expect(saved["counted"] and saved["totals"] == totals and saved["hand"] == g.to_dict(), "and saved")
	await _start(saved)
	expect(app.game.is_over() and app.data["totals"] == totals and app.go_btn.text == "Count up", "after closing it is still counted once")
	app.on_go()
	expect(app.sheets.open_name == "HandSheet" and get_nodes_in_group("left_row").size() == 4, "everybody's cards are shown")
	app.sheet_layer.find_child("NextButton", true, false).pressed.emit()
	await _frames()
	expect(not app.game.is_over() and app.data["totals"] == totals and not app.data["counted"] and app.data["chairs"] == [-1, -1, -1, -1], "the next hand")
	app.qa_mode("end")
	expect(app.is_match_over() and app.data["played"] == 13 and app.data["won"] == 6, "somebody has thirty: the match is over, fewest points win")
	app.sheets.open_hand()
	app.sheet_layer.find_child("NextButton", true, false).pressed.emit()
	await _frames()
	expect(app.data["totals"] == [0, 0, 0, 0] and app.data["played"] == 13, "a new match from nothing")


func other_cards() -> void:
	app.qa_mode("lost")
	var plain = app.game
	var match_ := str([app.data["totals"], app.data["played"], app.data["first"], app.data["dealt"]])
	app.sheets.open_hand()
	app.sheet_layer.find_child("Chair_2", true, false).pressed.emit()
	await _frames()
	expect(app.is_replay() and app.game.dealt[0] == plain.dealt[2] and app.game.dealt[2] == plain.dealt[0], "the player has Bo's cards, and Bo the player's")
	var saved := Save.read()
	expect(saved["hand"]["chair"] == 2 and saved["counted"], "a replay is saved as one")
	app.qa_play_moves(1)
	await _start(Save.read())
	expect(app.is_replay(), "and goes on after closing")
	while not app.game.is_over():
		app.qa_play_moves(1)
	expect(app.data["chairs"][2] == app.game.points()[0] and app.data["chairs"][0] == plain.points()[0], "the points of both are kept side by side")
	expect(str([app.data["totals"], app.data["played"], app.data["first"], app.data["dealt"]]) == match_, "the match has not changed")
	app.sheets.open_menu()
	await _frames()
	app.sheet_layer.find_child("LeaveButton", true, false).pressed.emit()
	await _frames()
	expect(not app.is_replay() and not app.data["counted"], "back to the match")


## A hint thinks while the screen goes on, and is dropped when the player lifts a card meanwhile.
func hint_in_time() -> void:
	app.qa_mode("mid")
	app.instant = false
	app.on_hint()
	app.on_card(app.game.hand(0)[0])
	for _k in 90:
		await process_frame
	expect(app.said == "" and app.picked == [app.game.hand(0)[0]], "a card that is lifted stays, the hint is dropped")
	app.on_card(app.game.hand(0)[0])
	app.on_hint()
	var until := Time.get_ticks_msec() + 8000
	while app.said == "" and Time.get_ticks_msec() < until:
		await process_frame
	expect(app.said != "", "and comes when it is waited for")
	app.instant = true


## With time and movement: the others take their turns one by one, and a second tap in a hurry does nothing.
func moving_pictures() -> void:
	app.qa_mode("pair")
	app.instant = false
	app._guarded = 0
	var n: int = app.game.plays.size()
	app.on_ways()
	app.on_go()
	app.on_go()
	app.on_go()
	expect(app.game.plays.size() == n + 1, "three taps are one play")
	var until := Time.get_ticks_msec() + 9000
	while not app.is_mine() and not app.game.is_over() and Time.get_ticks_msec() < until:
		await process_frame
	expect(app.game.is_over() or app.is_mine() and app.game.plays.size() > n + 1, "the others have answered")
	expect(app.game.is_over() or absf(app.house.grown - app.game.storeys().size()) < 1.2, "the house has grown with them")
	app.sheets.open_help()
	app._run += 1
	await _frames()
	app.sheets.close_sheets()
	app.instant = true


func random_moves() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	app.qa_reset(77)
	var hands := 0
	for n in 1500:
		if app.game.is_over():
			hands += 1
			match rng.randi_range(0, 3):
				0:
					app.take_chair(rng.randi_range(1, 3))
				_:
					if app.is_match_over():
						app.new_match()
					else:
						app.next_hand()
			continue
		match rng.randi_range(0, 9):
			0:
				app.on_hint()
			1, 2:
				app.on_ways()
			3:
				app.on_back()
			4:
				app.on_card(app.game.hand(0)[rng.randi_range(0, app.game.hand(0).size() - 1)])
			5:
				app.data["rules"] = ["hk", "manila"][rng.randi_range(0, 1)]
				app.data["locks"] = rng.randf() < 0.5
			_:
				app.on_ways()
				app.on_go()
		if n % 25 == 0:
			var saved := Save.read()
			expect(saved["hand"] == app.game.to_dict() and saved["totals"] == app.data["totals"], "move %d: what is saved is what is played" % n)
			expect(app.game.is_over() or app.is_mine(), "move %d: it is the player's turn" % n)
			expect(app.game.is_over() or app.data["counted"] == app.is_replay(), "move %d: counted only when over" % n)
	expect(hands > 20, "many hands were played (%d)" % hands)
