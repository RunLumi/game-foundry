extends "res://tests/base.gd"
## Saved after every move and back after a kill; a damaged or edited file starts clean, with
## no script error, and a finished hand is scored exactly once.

const Game = preload("res://scripts/game.gd")


func run() -> void:
	fresh_save()
	await resume()
	await owed_score()
	await tampered()


func file_text() -> String:
	return FileAccess.get_file_as_string(Keeper.PATH)


func write_text(text: String) -> void:
	var f := FileAccess.open(Keeper.PATH, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func resume() -> void:
	await boot()
	app.game.settings["four"] = true
	app.game.settings["level"] = 0
	app.deal(true, 4242)
	await settle(3)
	for i in 5:
		await take_a_turn(i)
		await settle(5)
	var before: Dictionary = app.game.hand.duplicate(true)
	var match_before: Dictionary = app.game.match_state.duplicate(true)
	expect((before["log"] as Array).size() >= 10, "moves are made (%d)" % (before["log"] as Array).size())
	var saved: Dictionary = JSON.parse_string(file_text())
	expect((saved["hand"]["log"] as Array).size() == (before["log"] as Array).size(), "every move is on disk at once")
	expect(typeof(saved["hand"]["seed"]) == TYPE_STRING, "the number is kept as text, so no digit is lost")
	# The app is killed: a new scene, nothing said goodbye.
	await boot()
	expect(app.game.in_hand(), "the hand is back")
	for key in ["seed", "dealer", "turn", "deal_no", "table", "builds", "hands", "taken", "sweeps", "log"]:
		expect(str(app.game.hand[key]) == str(before[key]), "%s comes back as it was" % key)
	expect(str(app.game.match_state["points"]) == str(match_before["points"]), "the game's score comes back")
	expect(app.game.settings["four"] == true, "the settings come back")
	await press("Deck")
	expect(app.screen_name == "play" and str(app.game.hand["log"]) == str(before["log"]), "the deck carries on where it was")
	# Killed while the computer was thinking: it moves when the table is looked at again.
	app.frozen = true
	await take_a_turn()
	expect(int(app.game.hand["turn"]) == 1, "the computer is to move")
	var moves: int = (app.game.hand["log"] as Array).size()
	await boot()
	app.pick_up()
	await settle(6)
	expect((app.game.hand["log"] as Array).size() == moves + 1 and int(app.game.hand["turn"]) == 0, "the computer takes its turn after a restart")


## Killed between the last card and the receipt.
func owed_score() -> void:
	fresh_save()
	await boot()
	app.frozen = true
	app.deal(true, 99)
	await settle(2)
	while app.game.in_hand():
		var action: Dictionary = Rules.legal_actions(app.game.hand)[0]
		expect(app.game.play(action).has("move"), "a legal move is taken")
	expect(not app.game.scored, "not yet scored")
	var total: Array = app.game.score()["total"]
	await boot()
	expect(app.game.scored and str(app.game.points()) == str(total), "the hand is scored on the way back in (%s)" % [total])
	expect(app.game.completed == 1 and int(app.game.tally["hands"]) == 1, "counted once")
	await boot()
	expect(app.game.completed == 1 and str(app.game.points()) == str(total), "and not again at the next start")
	await press("Deck")
	expect(app.screen_name == "receipt", "the deck shows the receipt that is owed")
	await press("HomeButton")
	await press("Deck")
	expect(app.screen_name == "play" and app.game.in_hand(), "once it has been seen, the deck deals the next hand")


func tampered() -> void:
	fresh_save()
	await boot()
	app.frozen = true
	app.deal(true, 31337)
	await settle(2)
	for i in 3:
		await take_a_turn(i)
		if int(app.game.hand["turn"]) == 1:
			app.game.play(Rules.legal_actions(app.game.hand)[0])
			app.screen.rebuild()
			await settle(2)
	var good: Dictionary = JSON.parse_string(file_text())
	expect((good["hand"]["log"] as Array).size() >= 4, "a good save to damage")
	var spoiled := {
		"nothing": "",
		"noise": "\u0001\u0002 not json {{{",
		"bytes": "\u00ff\u00fe",
		"cut short": file_text().substr(0, file_text().length() / 2),
		"a list": "[1,2,3]",
		"a number": "7",
		"no version": JSON.stringify({"hand": good["hand"]}),
		"huge": "{\"v\":1,\"x\":\"%s\"}" % "a".repeat(300000),
	}
	var change := func(path: Array, value: Variant) -> String:
		var copy: Dictionary = good.duplicate(true)
		var at: Variant = copy
		for i in path.size() - 1:
			at = at[path[i]]
		at[path[-1]] = value
		return JSON.stringify(copy)
	var log: Array = good["hand"]["log"]
	var first: Dictionary = log[0]
	var wrong_card := int(first["card"] + 13) % 52
	spoiled["seed as a number"] = change.call(["hand", "seed"], 31337)
	spoiled["seed not a number"] = change.call(["hand", "seed"], "queen of hearts")
	spoiled["seed too long"] = change.call(["hand", "seed"], "123456789012345678901234567890")
	spoiled["seed changed"] = change.call(["hand", "seed"], "31338")
	spoiled["dealer"] = change.call(["hand", "dealer"], 5)
	spoiled["options"] = change.call(["hand", "options"], "all")
	spoiled["log not a list"] = change.call(["hand", "log"], {"a": 1})
	spoiled["a card nobody holds"] = change.call(["hand", "log", 0, "card"], wrong_card)
	spoiled["a card past the pack"] = change.call(["hand", "log", 0, "card"], 999999999)
	spoiled["half a card"] = change.call(["hand", "log", 0, "card"], 3.5)
	spoiled["no such move"] = change.call(["hand", "log", 0, "type"], "win")
	spoiled["move is text"] = change.call(["hand", "log", 0], "trail")
	spoiled["greedy take"] = change.call(["hand", "log", 0], {"type": "capture", "card": first["card"], "loose": range(52), "builds": [1, 2]})
	spoiled["nested"] = change.call(["hand", "log", 0], {"type": "capture", "card": first["card"], "loose": [[1]], "builds": []})
	spoiled["a hundred moves"] = change.call(["hand", "log"], range(100).map(func(_i): return first))
	spoiled["score of text"] = change.call(["match", "points"], ["many", "few"])
	spoiled["score of one"] = change.call(["match", "points"], [1])
	spoiled["huge score"] = change.call(["match", "points"], [1e300, 2])
	spoiled["match is a list"] = change.call(["match"], [1])
	var count := 0
	for name in spoiled:
		write_text(spoiled[name])
		await boot()
		count += 1
		expect(app.screen_name == "home", "%s: the table is there" % name)
		expect(app.game.hand.is_empty(), "%s: the spoiled hand is not loaded" % name)
		await press("Deck")
		if app.screen_name == "play":
			expect(app.game.in_hand(), "%s: a clean deal follows" % name)
		else:
			expect(false, "%s: the deck deals (%s)" % [name, app.screen_name])
	print("spoiled saves=%d" % count)
	# Damage in one part leaves the rest.
	write_text(change.call(["settings"], {"level": 9, "speed": "fast", "four": 1, "lang": "vi", "coach": -4, "large": []}))
	await boot()
	expect(app.game.in_hand(), "bad settings do not cost the hand")
	expect(int(app.game.settings["level"]) == 0 and int(app.game.settings["speed"]) == 1 and app.game.settings["four"] == false
		and int(app.game.settings["coach"]) == 0 and app.game.settings["large"] == false, "bad settings fall back")
	expect(TranslationServer.get_locale().begins_with("en") or app.game.settings["lang"] == "vi" and TranslationServer.get_locale() != "vi",
		"an unshipped language is not used (%s)" % TranslationServer.get_locale())
	write_text(change.call(["tally"], {"hands": -3, "big": "x"}))
	await boot()
	expect(app.game.in_hand() and int(app.game.tally["hands"]) == 0, "a bad tally starts at zero")
	expect(Game.clean_action({"type": "build", "card": 3.0, "loose": [1.0], "onto": -1.0, "value": 7.0})
		== {"type": "build", "card": 3, "loose": [1], "onto": -1, "value": 7}, "whole numbers from JSON are read as integers")
