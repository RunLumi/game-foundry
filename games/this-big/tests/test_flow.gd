extends SceneTree
## A game from the first launch to the end through main.gd's own moves: claiming, doubting, exactly, the hint, the
## others, the end, the log book, leaving and coming back, and random fingers that must never break a rule.

const Save = preload("res://scripts/save.gd")
const Round = preload("res://scripts/round.gd")
const Odds = preload("res://scripts/odds.gd")
const Seat = preload("res://scripts/seat.gd")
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
	choosing()
	calls()
	hints()
	log_book()
	end_of_game()
	rules_from_the_menu()
	await coming_back()
	await two_quick_taps()
	fair_play()
	fingers()
	whole_games()
	await _close()
	Save.write(Save.defaults())
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func first_launch() -> void:
	expect(app.who == ["maud", "rita"] and app.is_mine() and app.game.total() == 15, "the first game is against Maud and Rita, and you begin")
	expect(app.pick[0] >= 2 and Odds.holds(app.pick[0], app.pick[1], app.game.dice(0), 10, true) > 0.9, "a safe claim is set ready: %s of %s" % [str(app.pick), str(app.game.dice(0))])
	expect(app.doubt_btn.disabled and app.spot_btn.disabled and not app.go_btn.disabled and app.go_btn.text == "Claim", "there is nothing to doubt yet, only to claim")
	expect(app.sentence.text.begins_with("How many dice"), "it asks the question of the game")
	app.on_go()
	expect(app.game.is_open() or (app.is_mine() and app.game.claims.size() == 3), "one tap, and both others have answered")


func _put(company: Array, dice: Array, claims: Array) -> void:
	QaStage.stage(app, company, 1, dice)
	app.game.claims = claims
	app._begin_turn()
	app.render()


func choosing() -> void:
	_put(["maud", "rita"], [5, 5, 5], [[2, 4, 3]])
	expect(app.pick == [5, 3], "after 4 threes, 5 threes are set ready (%s)" % str(app.pick))
	expect(app.less_btn.disabled and not app.more_btn.disabled, "fewer is not allowed")
	app.on_face(5)
	expect(app.pick == [4, 5], "4 fives are enough")
	app.on_count(-1)
	expect(app.pick == [4, 5], "3 are not")
	app.on_count(1)
	app.on_face(2)
	expect(app.pick == [5, 2], "and twos need 5")
	expect(app.face_btns[0].disabled, "wild ones cannot be claimed")
	app.on_face(1)
	expect(app.pick == [5, 2], "not even by force")
	for _k in 30:
		app.on_count(1)
	expect(app.pick == [15, 2] and app.more_btn.disabled, "no more than all dice")
	_put(["maud", "rita"], [5, 5, 5], [[2, 15, 6]])
	expect(app.go_btn.disabled and not app.doubt_btn.disabled and app.sentence.text.contains("everything"), "when nothing is bigger, only doubt is left")
	app.on_go()
	expect(app.game.claims.size() == 1, "and the main button does nothing")
	_put(["maud", "rita"], [5, 5, 5], [])
	app.on_count(2)
	var n: int = app.pick[0]
	app.on_face(4)
	expect(app.pick == [n, 4], "at the first claim the count stays when another number is chosen")


func calls() -> void:
	QaStage.enter(app, "opened")
	expect(app.game.is_open() and app.game.left == [5, 5, 4], "Rita's fish was too big")
	expect(app.sentence.text.contains("only 4\u00A0×\u00A02") and app.table_view.accessibility_name.contains("Rita: 1, 2, 2, 3, 6") and app.sentence.text.contains("Rita loses"), app.sentence.text)
	expect(app.go_btn.text == "Next roll" and not app.doubt_btn.visible and not app.spot_btn.visible, "one button is left")
	expect(is_equal_approx(app.table_view.length, float(app.game.result["actual"])) and app.table_view.lift == 1.0, "the fish has its true size")
	app.on_go()
	expect(not app.game.is_open() or app.game.roll > 0, "and the next roll begins")
	QaStage.enter(app, "held")
	expect(app.game.left[0] == 3 and app.sentence.text.contains("You lose a die"), app.sentence.text)
	QaStage.enter(app, "exact")
	expect(app.game.left == [5, 4, 3, 4] and app.sentence.text.contains("All others"), app.sentence.text)
	app.on_go()
	expect(app.game.turn == 0 or app.game.claims.size() > 0, "after an exact call the caller begins")
	QaStage.enter(app, "mid")
	var before := str(app.game.to_dict())
	app.data["spot"] = false
	app.game.spot = false
	app.render()
	app.on_call("spot")
	expect(str(app.game.to_dict()) != before and app.game.claims.size() == 2 and not app.game.is_open() and not app.spot_btn.visible, "without that rule Exactly is not there")


func hints() -> void:
	QaStage.enter(app, "hint")
	expect(app.said.begins_with("doubt") and int(app.said.get_slice(" ", 1)) <= 10, "a tall story: %s" % app.sentence.text)
	var c: Array = app.game.claim()
	var p := Seat.chance(Seat.view(app.game), c[0], c[1])
	expect(int(app.said.get_slice(" ", 1)) == app.percent(p), "the hint says the chance it was made with")
	expect(app.percent(0.0) == 0 and app.percent(1.0) == 100 and app.percent(0.999) == 99 and app.percent(0.0001) == 1, "0 and 100 only for what is certain")
	app.on_count(1)
	expect(app.said == "", "it goes when something else is chosen")
	_put(["maud", "rita"], [5, 5, 5], [])
	app.on_hint()
	expect(app.said.begins_with("raise") and app.is_mine() and app.game.may_claim(app.pick[0], app.pick[1]), "at the first claim it sets one ready")
	_put(["maud", "rita"], [5, 5, 5], [[2, 1, 2]])
	app.on_hint()
	expect(app.said.begins_with("steal") and app.game.may_claim(app.pick[0], app.pick[1]), "a small claim is raised, not doubted (%s)" % app.said)


func log_book() -> void:
	QaStage.stage(app, ["olaf", "rita"], 300, [5, 5, 5], 1, func(r) -> bool: return r.claims.size() == 2)
	app.data["log"] = Save.defaults()["log"]
	var g = app.game
	var all: Array = g.dice(0) + g.dice(1) + g.dice(2)
	app.on_hint()
	app.sheets.open_log()
	expect(app.data["log"] == Save.defaults()["log"], "while the mugs are down the log book says nothing about the dice")
	app.sheets.close_sheets()
	app.on_call("doubt")
	var log: Dictionary = app.data["log"]
	for f in range(1, 7):
		expect(log["mine"][f - 1] == g.dice(0).count(f) and log["mine"][f - 1] + log["theirs"][f - 1] == all.count(f), "every %d is counted once" % f)
	var big := 0
	for c in g.claims:
		big += 1 if g.actual(c[2]) < c[1] else 0
	expect(log["big"]["olaf"][0] == 1 and log["big"]["rita"][0] == 1 and log["big"]["maud"] == [0, 0] and log["big"]["olaf"][1] + log["big"]["rita"][1] == big, "both claims are counted, with those that were too big")
	expect(log["doubts"] == [1, 0 if 0 in g.result["losers"] else 1], "and the player's doubt")


func end_of_game() -> void:
	QaStage.enter(app, "win")
	expect(app.game.has_won() and app.data["played"] == 13 and app.data["won"] == 6, "won, and counted once")
	expect(app.sheets.open_name == "ResultSheet", "the result opens")
	app.sheets.back()
	expect(app.go_btn.text == "Next game", "closed, the main button begins the next game")
	var seed_: int = app.game.seed_value
	app.on_go()
	expect(app.game.seed_value != seed_ and app.game.left == app.game.left and app.data["played"] == 13, "with new dice")
	QaStage.enter(app, "lose")
	expect(app.game.is_over() and not app.game.has_won() and app.data["won"] == 5 and app.data["played"] == 13, "out of dice is the end, also when others still have some")
	app.sheets.close_sheets()


func rules_from_the_menu() -> void:
	QaStage.enter(app, "mid")
	app.sheets.open_menu()
	(app.sheet_layer.find_child("WildToggle", true, false) as CheckButton).button_pressed = false
	(app.sheet_layer.find_child("SpotToggle", true, false) as CheckButton).button_pressed = false
	app.sheets._invite("olaf")
	expect(app.game.wild and app.game.spot and app.who == ["maud", "rita"], "this game goes on as it began")
	app.sheets.close_sheets()
	app.new_game()
	expect(not app.game.wild and not app.game.spot and app.who == ["maud", "olaf", "rita"] and app.game.seats == 4, "the next one has the new rules and company")
	for w in ["maud", "olaf", "rita"]:
		app.sheets._invite(w)
	expect(app.data["who"].size() == 1, "one always stays")
	app.sheets.close_sheets()
	expect(app.data["wild"] == false, "the choice is kept")


func coming_back() -> void:
	QaStage.enter(app, "mid")
	app.on_count(1)
	app.persist()
	var before := str(app.game.to_dict())
	var pick := str(app.pick)
	var dice := str(app.game.dice(0))
	await _close()
	await _open()
	expect(str(app.game.to_dict()) == before and str(app.pick) == pick and str(app.game.dice(0)) == dice, "after a restart the same dice, claims and choice")
	var backup := Save.backup(app.data)
	QaStage.enter(app, "full")
	expect(app.adopt_backup(backup) and str(app.game.to_dict()) == before, "a backup brings it back")
	expect(not app.adopt_backup("not a backup"), "other text changes nothing")
	# Closing the game does not change what somebody was about to say.
	QaStage.enter(app, "mid")
	app.game.say(app.pick[0], app.pick[1])
	app.persist()
	var saved: Dictionary = Save.read()
	app._others()
	var after := str(app.game.to_dict())
	app._adopt(saved)
	expect(str(app.game.to_dict()) == after, "the others say the same after coming back")


func two_quick_taps() -> void:
	QaStage.enter(app, "mid")
	app.instant = false
	app._guarded = 0
	app.on_call("doubt")
	app.on_go()
	expect(app.game.is_open(), "a second quick tap does not take the dice away before they were seen")
	app._guarded = 0
	app.on_go()
	expect(not app.game.is_open(), "a slow one does")
	# Two quick taps on Next game must not claim anything in the new one.
	app.instant = true
	QaStage.enter(app, "win")
	app.sheets.close_sheets()
	app.data["who"] = ["maud"]
	app.data["played"] = 12
	app.instant = false
	app._guarded = 0
	app.on_go()
	app.on_go()
	expect(not app.game.is_over() and app.game.claims.all(func(x: Array) -> bool: return x[0] != 0), "a second quick tap on Next game claims nothing (%s, %d)" % [str(app.game.claims), app.game.turn])
	# The result opens once: looked at and closed, it stays closed.
	app.instant = true
	QaStage.enter(app, "win")
	app.sheets.close_sheets()
	app.instant = false
	expect(app.data["seen"], "a result that was opened counts as seen")
	app._finish()
	await create_timer(0.1).timeout
	Engine.time_scale = 50.0
	await create_timer(6.0).timeout
	Engine.time_scale = 1.0
	expect(app.sheet_layer.get_child_count() == 0, "and does not open again by itself")
	# Leaving while somebody thinks.
	for k in 4:
		app.instant = false
		app._guarded = 0
		QaStage.enter(app, "mid")
		app.on_go()
		if k % 2 == 1:
			await process_frame
		await _close()
		await _open()
	expect(app.game != null, "closing the game while somebody thinks is safe")
	app.instant = true


## The others are given their own dice and what was said. Whatever lies under the other mugs, they answer the same.
func fair_play() -> void:
	for who in Seat.WHO:
		QaStage.stage(app, [who, "rita" if who != "rita" else "maud"], 60, [5, 5, 5])
		app.game.say(3, 4)
		var v := Seat.view(app.game)
		expect(not str(v).contains(str(app.game.seed_value) + ",") and not v.has("seed") and v["dice"] == app.game.dice(1), "%s is told nothing about the other mugs" % who)


func fingers() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var ended := 0
	QaStage.reset(app, 3)
	for k in 4000:
		var g = app.game
		var sum: int = g.left.reduce(func(a: int, b: int) -> int: return a + b, 0)
		var roll := rng.randf()
		if roll < 0.25:
			app.on_face(rng.randi_range(1, 6))
		elif roll < 0.5:
			app.on_count(rng.randi_range(-2, 2))
		elif roll < 0.55:
			app.on_hint()
		elif roll < 0.62:
			app.on_call(["doubt", "spot"][rng.randi_range(0, 1)])
		elif roll < 0.8:
			ended += 1 if g.is_over() else 0
			app.sheets.close_sheets()
			app.on_go()
		if app.game == g and not g.is_over():
			expect(g.left.reduce(func(a: int, b: int) -> int: return a + b, 0) <= sum, "dice never come back")
			expect(g.is_open() or app.is_mine(), "it is never left hanging at somebody else's turn")
			expect(not app.is_mine() or not g.can_raise() or g.may_claim(app.pick[0], app.pick[1]), "what is set ready may be claimed (%s after %s)" % [str(app.pick), str(g.claims)])
			expect(Round.from_dict(g.to_dict()) != null, "every state can be saved")
	expect(ended > 5, "some games ended (%d)" % ended)


func whole_games() -> void:
	for company in [["maud"], ["olaf", "rita"], ["maud", "olaf", "rita"]]:
		var won := 0
		for k in 20:
			QaStage.reset(app, 50 + k)
			app.data["who"] = company
			app.new_game()
			var played: int = app.data["played"]
			var turns := 0
			while not app.game.is_over() and turns < 300:
				app.qa_play_moves(1)
				turns += 1
			expect(app.game.is_over() and app.data["played"] == played + 1, "a game with %s ends (%d turns)" % [str(company), turns])
			won += 1 if app.game.has_won() else 0
			app.sheets.close_sheets()
		print("the hint against %s: %d of 20" % [str(company), won])
