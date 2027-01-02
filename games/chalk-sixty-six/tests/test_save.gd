extends "res://tests/harness.gd"
## Saving and coming back: the hand is written after every move, so a game killed at any moment
## comes back card for card; a finished hand is counted once however often the game is
## restarted; and a save file that is cut short, scribbled over, fails its checksum, or holds a
## hand the rules cannot go on with never crashes the game: the backup is used, then a clean slate.
const Bout = preload("res://scripts/bout.gd")
const Deal = preload("res://scripts/deal.gd")
const Table = preload("res://scripts/table.gd")


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _wrap(body: Dictionary) -> String:
	var text := JSON.stringify(body)
	return JSON.stringify({"format": Ledger.FORMAT, "sum": text.sha256_text().left(16), "body": text})


func run() -> void:
	label = "save"
	fresh()
	# The file format keeps whole numbers whole and the seed exact.
	var b := Bout.new()
	b.new_game(1)
	b.deal(-7046029254386353131)
	for i in 3:
		b.act(b.legal()[-1])
	var data := Ledger.blank()
	b.snapshot(data)
	expect(Ledger.write(data), "the slate can be written")
	var back: Dictionary = Ledger.read(Bout.accepts)
	expect(Ledger.last_load == "loaded", "and read (%s)" % Ledger.last_load)
	expect(back["hand"] == data["hand"], "a hand in the middle comes back exactly, every number a whole number")
	expect(str(back["hand"]["seed"]) == "-7046029254386353131" and Deal.shuffle(int(str(back["hand"]["seed"]))) == back["hand"]["pack"], "the seed is kept to the last digit and still shuffles that very pack")
	expect(back["match"] == data["match"] and back["tally"] == data["tally"] and back["settings"] == data["settings"], "so do the Bummerl, the tally and the settings")
	var b2 := Bout.new()
	b2.restore(back)
	expect(JSON.stringify(Rules.legal_actions(b2.hand)) == JSON.stringify(Rules.legal_actions(b.hand)), "the rules offer the same moves after the reload")
	var step_a: Dictionary = Rules.apply(b.hand, Rules.legal_actions(b.hand)[0])
	var step_b: Dictionary = Rules.apply(b2.hand, Rules.legal_actions(b2.hand)[0])
	expect(step_a["state"] == step_b["state"], "and the same move leads to the same position")

	# Killed in the middle of a hand: the real scene comes back card for card.
	fresh()
	var main: Node = await launch()
	expect(Ledger.last_load == "fresh", "a first launch finds no save")
	var tally0: Array = (main.bout.tally["hands"] as Array).duplicate()
	expect(tally0 == [1, 1], "the tally counted the first deal once (%s)" % str(tally0))
	for i in 3:
		if main.bout.my_turn():
			move(main, main.bout.hint()["action"])
	main.set_setting("level", 2)
	var hand: Dictionary = main.bout.hand.duplicate(true)
	var scores: Array = (main.bout.game["scores"] as Array).duplicate()
	var mine: Array = Table.sorted_hand(hand["hands"][0], int(hand["trump_suit"]))
	main.free()   # no goodbye: nothing is saved here
	await settle(2)
	main = await launch()
	expect(Ledger.last_load == "loaded", "the second launch loads the save")
	expect(not main.slate.visible, "and opens at the table, not at a menu")
	expect(main.bout.hand == hand, "the hand is the one that was left, card for card")
	expect(main.bout.game["scores"] == scores and int(main.settings["level"]) == 2, "with the score and the chosen player")
	expect(main.bout.tally["hands"] == tally0, "the tally did not count the same deal again")
	var shown_mine: Array = []
	for c in main.table.cards:
		if c.visible and c.face_up and c.mouse_filter == Control.MOUSE_FILTER_STOP and not c.draggable:
			shown_mine.append(c.card)
	shown_mine.sort()
	var want := mine.duplicate()
	want.sort()
	expect(shown_mine == want, "the table shows the player's own cards again (%s)" % str(shown_mine))
	expect(int(main.settings["coach"]) >= 1, "the coach does not start over")
	expect(move(main, main.bout.hint()["action"]), "and play goes on")
	# A finished hand is counted once.
	play_hand_out(main)
	await settle()
	expect(main.bout.hand_over() and main.slate.visible and main.slate.kind == "result", "the hand ends on the result")
	var played := int(main.settings["hands_played"])
	var after: Array = (main.bout.game["scores"] as Array).duplicate()
	expect(played == 1 and after != [7, 7], "one hand is written down (%d), the slate reads %s" % [played, str(after)])
	main.free()
	await settle(2)
	main = await launch()
	expect(main.slate.visible and main.slate.kind == "result", "killed on the result: the result is shown again")
	expect(int(main.settings["hands_played"]) == played and main.bout.game["scores"] == after, "and nothing is counted twice")
	expect(not main.bout.last_hand.is_empty() and main.bout.report().size() == 20, "the finished hand can still be opened")
	(main.slate.page.find_child("NextButton", true, false) as Button).pressed.emit()
	await settle()
	expect(not main.bout.hand_over() and main.bout.tally["hands"] == [2, 2], "the next hand is dealt and counted")
	expect(int(main.bout.hand["dealer"]) == 0, "the deal has passed to the player")
	await quit_scene(main)

	# A kill between the last card and the count: the hand is counted at the next launch.
	var raw: Dictionary = Ledger.read(Bout.accepts)
	var over := Bout.new()
	over.new_game(1)
	over.deal(77)
	var guard := 0
	while not over.hand_over() and guard < 40:
		guard += 1
		over.act(over.hint()["action"])
	over.snapshot(raw)
	raw["settings"]["hands_played"] = 0
	Ledger.write(raw)
	main = await launch()
	expect(main.slate.kind == "result" and int(main.settings["hands_played"]) == 1, "a hand that ended just before a kill is counted once at the next launch")
	await quit_scene(main)
	main = await launch()
	expect(int(main.settings["hands_played"]) == 1, "and not again at the launch after that")
	await quit_scene(main)

	# Damaged files.
	var good := FileAccess.get_file_as_string(Ledger.FILE)
	var cases := {
		"cut short": good.left(good.length() / 2),
		"empty": "",
		"not JSON": "slate slate slate {{{",
		"a list": "[1, 2, 3]",
		"wrong checksum": good.replace('"sum":"', '"sum":"0'),
		"another format": good.replace('"format":1', '"format":99'),
	}
	for name: String in cases:
		_put(Ledger.FILE, cases[name])
		_put(Ledger.BACKUP, good)
		var got: Dictionary = Ledger.read(Bout.accepts)
		expect(Ledger.last_load == "backup" and not (got["match"] as Dictionary).is_empty(), "%s: the backup is used (%s)" % [name, Ledger.last_load])
		_put(Ledger.BACKUP, cases[name])
		got = Ledger.read(Bout.accepts)
		expect(Ledger.last_load == "reset" and got == Ledger.blank(), "%s in both files: a clean slate (%s)" % [name, Ledger.last_load])
		main = await launch()
		expect(is_instance_valid(main) and main.bout.has_hand() and main.bout.my_turn() and not main.slate.visible, "%s: the game opens into a fresh hand" % name)
		expect(move(main, main.bout.hint()["action"]), "%s: and can be played" % name)
		await quit_scene(main)
	# A file that is whole but holds things the rules cannot go on with.
	var base := Ledger.blank()
	var bb := Bout.new()
	bb.new_game(1)
	bb.deal(123)
	bb.act(bb.legal()[-1])
	bb.snapshot(base)
	base["settings"]["level"] = 2
	base["settings"]["single_tap"] = true
	var broken := {
		"a card twice": func(d: Dictionary) -> void: d["hand"]["hands"][0][0] = d["hand"]["hands"][0][1],
		"a card missing": func(d: Dictionary) -> void: (d["hand"]["talon"] as Array).pop_back(),
		"a pack that its seed does not shuffle": func(d: Dictionary) -> void: d["hand"]["seed"] = "124",
		"a card number out of range": func(d: Dictionary) -> void: d["hand"]["hands"][0][0] = 44,
		"a phase that does not exist": func(d: Dictionary) -> void: d["hand"]["phase"] = "dance",
		"a turn that does not exist": func(d: Dictionary) -> void: d["hand"]["turn"] = 5,
		"text where a number belongs": func(d: Dictionary) -> void: d["hand"]["trump_suit"] = "hearts",
		"a missing key": func(d: Dictionary) -> void: (d["hand"] as Dictionary).erase("won"),
		"a list for a hand": func(d: Dictionary) -> void: d["hand"] = {"hands": "no"},
	}
	for name2: String in broken:
		var d: Dictionary = base.duplicate(true)
		(broken[name2] as Callable).call(d)
		_put(Ledger.FILE, _wrap(d))
		_put(Ledger.BACKUP, "")
		var got2: Dictionary = Ledger.read(Bout.accepts)
		expect((got2["hand"] as Dictionary).is_empty(), "%s: the hand is not accepted" % name2)
		expect(int(got2["settings"]["level"]) == 2 and bool(got2["settings"]["single_tap"]), "%s: the settings are kept" % name2)
		main = await launch()
		expect(main.bout.has_hand() and Bout.accepts("hand", main.bout.hand), "%s: the game deals a sound hand instead" % name2)
		await quit_scene(main)
	# Settings with wrong types or out of range fall back to their defaults.
	var odd: Dictionary = base.duplicate(true)
	odd["settings"] = {"level": 99, "count_points": "yes", "lang": 7, "coach": -4, "four_colour": true, "surprise": 1}
	odd["match"] = {"scores": [7, 9], "dealer": 0, "hands": 0, "over": false, "winner": -1, "dots": 0}
	_put(Ledger.FILE, _wrap(odd))
	var got3: Dictionary = Ledger.read(Bout.accepts)
	expect(int(got3["settings"]["level"]) == 2 and got3["settings"]["count_points"] == true and got3["settings"]["lang"] == "" and int(got3["settings"]["coach"]) == 0,
		"settings out of range or of the wrong type are put right")
	expect(got3["settings"]["four_colour"] == true and not (got3["settings"] as Dictionary).has("surprise"), "good settings are kept, unknown ones dropped")
	expect((got3["match"] as Dictionary).is_empty() and (got3["hand"] as Dictionary).is_empty(), "a score that cannot be is not taken over, and its hand goes with it")
	await _edited_files()
	fresh()


## Walks every screen and plays the hand out, as a player would after this launch.
func _walk(main: Node) -> void:
	main.table.flush()
	for kind in ["home", "pack", "tally", "settings", "languages", "home"]:
		main.slate.open(kind, "home")
		await settle(2)
	main.slate.close()
	main.open_help()
	await settle(2)
	main.rule_card.close()
	if main.bout.has_hand() and not main.bout.hand_over():
		main.table.refresh()
		play_hand_out(main)
		await settle(2)
	if main.bout.has_hand() and main.bout.hand_over():
		main.slate.open("result")
		await settle(2)
		main.slate.open("pack", "result")
		await settle(3)


## A save file that is whole and carries a right checksum, but in which something was changed by
## hand (review of 2027-01-02): wrong types anywhere, and cards or numbers moved so that the hand
## no longer follows from its pack. None may crash a screen; none may be played on as edited; and
## the sentence "Shuffled once ... not touched again" may stand only over a pack that passed.
func _edited_files() -> void:
	# A hand with a swap or a marriage in it, if the first few moves bring one; any hand that is
	# still running will do. The cards are random, and about one hand in 40 ends within these
	# moves: then 1 to 7 is a true score and the hand on the table is the last hand, so start again.
	var main: Node = null
	for attempt in 20:
		if main != null:
			await quit_scene(main)
		fresh()
		main = await launch()
		play_hand_out(main)
		await settle()
		(main.slate.page.find_child("NextButton", true, false) as Button).pressed.emit()
		await settle()
		for i in 3:
			if main.bout.my_turn():
				move(main, main.bout.hint()["action"])
		if not main.bout.hand_over():
			break
	expect(not main.bout.hand_over(), "the hand to edit is still running")
	main.table.hint_btn.pressed.emit()
	main.save()
	var good: Dictionary = JSON.parse_string(JSON.parse_string(FileAccess.get_file_as_string(Ledger.FILE))["body"])
	var seed_good := str(good["hand"]["seed"])
	var last_seed := str(good["last_hand"]["seed"])
	await quit_scene(main)
	expect(Bout.accepts("hand", Ledger.whole_numbers(good["hand"])) and Bout.accepts("hand", Ledger.whole_numbers(good["last_hand"])), "the untouched hands pass the check")
	# [name, change, what must hold afterwards: "hand" = the hand on the table is not the edited one,
	#  "last" = the last hand is not shown as a sealed pack, "match" = the Bummerl is not taken over,
	#  "" = only: no crash and a playable game]
	var edits: Array = [
		["marriages holding junk", func(d: Dictionary) -> void: d["hand"]["marriages"] = [1, "x", {}], "hand"],
		["a marriage that was never shown", func(d: Dictionary) -> void: (d["hand"]["marriages"] as Array).append({"seat": 1, "suit": 2, "value": 40, "trick_no": 0}), "hand"],
		["shown cards holding junk", func(d: Dictionary) -> void: d["hand"]["shown"] = [[99, "a"], "b"], "hand"],
		["a shown card that was never shown", func(d: Dictionary) -> void: (d["hand"]["shown"][1] as Array).append(int(d["hand"]["hands"][1][0])), "hand"],
		["auto_claim as text", func(d: Dictionary) -> void: d["hand"]["options"]["auto_claim"] = ["a", "b"], "hand"],
		["no tournament_close", func(d: Dictionary) -> void: (d["hand"]["options"] as Dictionary).erase("tournament_close"), "hand"],
		["an extra option", func(d: Dictionary) -> void: d["hand"]["options"]["open_cards"] = true, "hand"],
		["closed by seat 5", func(d: Dictionary) -> void:
			d["hand"]["closed"] = true
			d["hand"]["closer"] = 5, "hand"],
		["closed, though nobody closed", func(d: Dictionary) -> void:
			# The hand is random: with the player on lead, closing could be a legal move and the file a true one.
			# Nobody can have 99 points before the last trick, so this file is never a true one.
			d["hand"]["closed"] = true
			d["hand"]["closer"] = 0
			d["hand"]["close_points"] = 99, "hand"],
		["a result on a running hand", func(d: Dictionary) -> void: d["hand"]["result"] = {"junk": 1}, "hand"],
		["over, with a result of junk", func(d: Dictionary) -> void:
			d["hand"]["phase"] = "over"
			d["hand"]["turn"] = -1
			d["hand"]["result"] = {"junk": 1}, "hand"],
		["draws holding junk", func(d: Dictionary) -> void: d["hand"]["draws"] = ["x", 5, -3, 1, 1, 1, 1, 1, 1, 1, 1, 1], "hand"],
		["a draw by the wrong seat", func(d: Dictionary) -> void:
			if (d["hand"]["draws"] as Array).is_empty():
				d["hand"]["draws"] = [0]
			else:
				d["hand"]["draws"][0] = 1 - int(d["hand"]["draws"][0]), "hand"],
		["log holding junk", func(d: Dictionary) -> void: d["hand"]["log"] = ["x", 3], "hand"],
		["a negative trick number", func(d: Dictionary) -> void: d["hand"]["trick_no"] = -5, "hand"],
		["99 tricks", func(d: Dictionary) -> void:
			d["hand"]["tricks"] = [99, 99]
			d["hand"]["trick_points"] = [1000, 0], "hand"],
		["trick points raised to 65", func(d: Dictionary) -> void:
			d["hand"]["trick_points"] = [65, 0]
			d["hand"]["tricks"] = [3, 0], "hand"],
		["66 marriage points", func(d: Dictionary) -> void:
			d["hand"]["marriage_points"] = [66, 0]
			d["hand"]["tricks"] = [1, 0], "hand"],
		["another trump suit", func(d: Dictionary) -> void: d["hand"]["trump_suit"] = (int(d["hand"]["trump_suit"]) + 1) % 4, "hand"],
		["exchanged by seat 7", func(d: Dictionary) -> void: d["hand"]["exchanged_by"] = 7, "hand"],
		["the turn given to the other seat", func(d: Dictionary) -> void: d["hand"]["turn"] = 1 - int(d["hand"]["turn"]), "hand"],
		["the talon in another order", func(d: Dictionary) -> void:
			var talon: Array = d["hand"]["talon"]
			var x: Variant = talon[0]
			talon[0] = talon[talon.size() - 1]
			talon[talon.size() - 1] = x, "hand"],
		["a card taken from the talon", func(d: Dictionary) -> void:
			var talon: Array = d["hand"]["talon"]
			var mine: Array = d["hand"]["hands"][0]
			var x: Variant = talon[0]
			talon[0] = mine[0]
			mine[0] = x, "hand"],
		["a card swapped with the other hand", func(d: Dictionary) -> void:
			var theirs: Array = d["hand"]["hands"][1]
			var mine: Array = d["hand"]["hands"][0]
			var x: Variant = theirs[0]
			theirs[0] = mine[0]
			mine[0] = x, "hand"],
		["another trump card", func(d: Dictionary) -> void:
			var talon: Array = d["hand"]["talon"]
			var x: Variant = talon[talon.size() - 1]
			talon[talon.size() - 1] = d["hand"]["trump_card"]
			d["hand"]["trump_card"] = x, "hand"],
		["another seed with its own pack, the cards left as they were", func(d: Dictionary) -> void:
			d["hand"]["seed"] = "12345"
			d["hand"]["pack"] = Deal.shuffle(12345), "hand"],
		["two places of the pack exchanged", func(d: Dictionary) -> void:
			var pack: Array = d["hand"]["pack"]
			var x: Variant = pack[0]
			pack[0] = pack[19]
			pack[19] = x, "hand"],
		["a seed with a leading zero", func(d: Dictionary) -> void: d["hand"]["seed"] = "0" + str(d["hand"]["seed"]).trim_prefix("-"), "hand"],
		["another fingerprint than the pack's", func(d: Dictionary) -> void: d["print"] = "00000000", "hand"],
		["no fingerprint", func(d: Dictionary) -> void: d.erase("print"), "hand"],
		["the finished hand put back on the table unwritten", func(d: Dictionary) -> void:
			d["hand"] = (d["last_hand"] as Dictionary).duplicate(true)
			(d["hand"] as Dictionary).erase("written")
			(d["hand"] as Dictionary).erase("counted")
			d["print"] = Bout.print_of(Ledger.whole_numbers(d["hand"])), "hand"],
		["the last hand: draws holding junk", func(d: Dictionary) -> void: d["last_hand"]["draws"] = [5, 5, "x", [], {}, 2, 2, 2, 2, 2, 2, 2], "last"],
		["the last hand: a result of junk", func(d: Dictionary) -> void: d["last_hand"]["result"] = {"winner": "me", "points": "x"}, "last"],
		["the last hand: taken by seats 7 and 9", func(d: Dictionary) -> void:
			d["last_hand"]["exchanged_by"] = 7
			d["last_hand"]["trump_taken_by"] = 9, "last"],
		["the last hand: another winner", func(d: Dictionary) -> void: d["last_hand"]["result"]["winner"] = 1 - int(d["last_hand"]["result"]["winner"]), "last"],
		["the last hand: a card moved between the piles", func(d: Dictionary) -> void:
			var from: Array = d["last_hand"]["won"][0] if not (d["last_hand"]["won"][0] as Array).is_empty() else d["last_hand"]["won"][1]
			var to: Array = d["last_hand"]["won"][1] if from == d["last_hand"]["won"][0] else d["last_hand"]["won"][0]
			to.append(from.pop_back()), "last"],
		["the last hand: still running", func(d: Dictionary) -> void: d["last_hand"] = (d["hand"] as Dictionary).duplicate(true), "last"],
		["the Bummerl: before as text", func(d: Dictionary) -> void: d["match"]["before"] = "x", "match"],
		["the Bummerl: 0 to 0 and not over", func(d: Dictionary) -> void: d["match"]["scores"] = [0, 0], "match"],
		["the Bummerl: won by seat 9", func(d: Dictionary) -> void:
			d["match"]["winner"] = 9
			d["match"]["over"] = true
			d["match"]["dots"] = 1000000000, "match"],
		["the Bummerl: over while the hand runs", func(d: Dictionary) -> void:
			d["match"]["over"] = true
			d["match"]["winner"] = 0, "match"],
		["the Bummerl: no schneider key", func(d: Dictionary) -> void: (d["match"] as Dictionary).erase("schneider"), "match"],
		["the Bummerl: 1 to 7 after one hand", func(d: Dictionary) -> void: d["match"]["scores"] = [1, 7], "match"],
		["a tally below nothing", func(d: Dictionary) -> void: d["tally"] = {"v": 1, "hands": [-5, 0], "trump_aces": [-1, 3], "marriages": [9, 9], "royal_marriages": [99, 0], "points": [-100, 7]}, "tally"],
		["a tally beyond counting", func(d: Dictionary) -> void: d["tally"]["hands"] = [1.0e18, 2], "tally"],
		["settings of junk", func(d: Dictionary) -> void: d["settings"] = {"level": 99, "lang": 12345, "coach": -4, "hands_played": 1.0e30, "dots_me": -5, "dots_them": 1.0e12, "count_points": "yes", "playing": "Franz"}, "settings"],
		["a hint with lists for numbers", func(d: Dictionary) -> void: d["hint"] = {"key": "exact_win", "args": {"card": [], "game_points": {}}}, "hint"],
		["a hint with text for a card", func(d: Dictionary) -> void: d["hint"] = {"key": "sure_trick", "args": {"card": "zzz"}}, "hint"],
		["a hint with a number for its marks", func(d: Dictionary) -> void: d["hint"] = {"key": "close", "args": 5}, "hint"],
		["a hint with a list for its reason", func(d: Dictionary) -> void: d["hint"] = {"key": [1], "args": {}}, "hint"],
		["a hint with a card that does not exist", func(d: Dictionary) -> void: d["hint"] = {"key": "highest_trump", "args": {"card": 77}}, ""],
		["notes of junk", func(d: Dictionary) -> void: d["nudge"] = {"sent": "abc", "ignored": [], "lines": 5, "asked": "no", "allowed": "yes", "types": [1]}, ""],
		["notes sent on days that are no days", func(d: Dictionary) -> void: d["nudge"] = {"sent": [{}, []], "lines": {"a": "b", 3: 4}, "types": {"pack": "x"}}, ""],
		["everything of the wrong type", func(d: Dictionary) -> void:
			d["hand"] = 5
			d["match"] = "x"
			d["tally"] = []
			d["settings"] = 1
			d["hint"] = 2
			d["nudge"] = 3
			d["last_hand"] = null
			d["print"] = 7, "hand"],
	]
	errors_so_far()
	var reported := engine_errors.size()
	for edit: Array in edits:
		var name: String = edit[0]
		fresh()
		var d: Dictionary = good.duplicate(true)
		(edit[1] as Callable).call(d)
		_put(Ledger.FILE, _wrap(d))
		main = await launch()
		var b: RefCounted = main.bout
		match str(edit[2]):
			"hand":
				expect(not (b.has_hand() and str(b.hand["seed"]) == seed_good and typeof(d.get("hand")) == TYPE_DICTIONARY and str(d["hand"].get("seed")) == seed_good),
					"%s: the edited hand is not played on" % name)
				if typeof(d.get("hand")) == TYPE_DICTIONARY and str(d["hand"].get("seed", "")) == "12345":
					expect(not b.has_hand() or str(b.hand["seed"]) != "12345", "%s: nor under its new seed" % name)
				if name.begins_with("the finished hand"):
					expect(int(main.settings["hands_played"]) == int(good["settings"]["hands_played"]) and b.game["scores"] == Ledger.whole_numbers(good["match"]["scores"]),
						"%s: and is not counted or scored a second time" % name)
			"last":
				expect(b.last_hand.is_empty() or str(b.last_hand["seed"]) != last_seed, "%s: the edited record is dropped" % name)
			"match":
				expect(b.game.get("scores") == [7, 7] and int(b.game.get("hands", -1)) == 0, "%s: the Bummerl is not taken over; a new one starts (%s)" % [name, str(b.game.get("scores"))])
			"tally":
				expect(int(b.tally["hands"][0]) >= 0 and int(b.tally["hands"][0]) < 10 and int(b.tally["points"][0]) >= 0, "%s: the tally starts again (%s)" % [name, str(b.tally["hands"])])
			"settings":
				var st: Dictionary = main.settings
				expect(int(st["hands_played"]) == 0 and int(st["dots_me"]) == 0 and int(st["dots_them"]) == 0 and int(st["playing"]) == 1 and int(st["level"]) == 2,
					"%s: counts that cannot be fall back to their defaults (%s)" % [name, str(st)])
			"hint":
				main.open_help()
				await settle()
				expect(main.rule_card.why.text == main.rule_card.WHY_EMPTY, "%s: no reason is made up from it" % name)
				main.rule_card.close()
		expect(b.has_hand() and Bout.accepts("hand", b.hand), "%s: a sound hand is on the table" % name)
		# Whatever is shown as an opened pack has passed the check; whatever did not pass is not shown as one.
		main.slate.open("pack", "home")
		await settle(3)
		var promise: Node = main.slate.page.find_child("PackPromise", true, false)
		expect(promise == null or (not b.last_hand.is_empty() and Bout.accepts("hand", b.last_hand) and Deal.shuffle(int(str(b.last_hand["seed"]))) == b.last_hand["pack"]),
			"%s: the promise about the pack stands only over a checked pack" % name)
		main.slate.close()
		await _walk(main)
		expect(is_instance_valid(main) and (main.bout.hand_over() or main.bout.my_turn()), "%s: the game can be played" % name)
		expect(errors_so_far().size() == reported, "%s: no screen reports an error (%s)" % [name, str(engine_errors.slice(reported, reported + 2))])
		reported = engine_errors.size()
		await quit_scene(main)
	# A record that is tampered with while the game runs cannot happen through the game, but the
	# page checks at the moment it writes its sentence, not only at the launch.
	fresh()
	main = await launch()
	play_hand_out(main)
	await settle()
	main.slate.open("pack", "result")
	await settle(3)
	expect(main.slate.page.find_child("PackPromise", true, false) != null and main.slate.page.find_child("PackView", true, false) != null, "a played hand opens with the promise and the twenty cards")
	var talon: Array = main.bout.last_hand["pack"]
	var x: Variant = talon[3]
	talon[3] = talon[15]
	talon[15] = x
	main.slate.open("pack", "result")
	await settle(3)
	expect(main.slate.page.find_child("PackPromise", true, false) == null and main.slate.page.find_child("PackView", true, false) == null
		and main.slate.page.find_child("PackRefused", true, false) != null, "a record that does not follow from its shuffle number is not shown, and the page says so")
	await quit_scene(main)
	# Every position of 300 real hands passes the check at every step; each, with one card moved, fails.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6611
	var passed := 0
	var caught := 0
	var tried := 0
	for n in 300:
		var bb := Bout.new()
		bb.count_points = n % 3 != 0
		bb.level = n % 3
		bb.new_game(n % 2)
		bb.deal(rng.randi())
		bb.hand = bb.hand   # the computer may have to lead
		if not bb.my_turn():
			bb.answer()
		var guard := 0
		while guard < 40:
			guard += 1
			var state: Dictionary = Ledger.whole_numbers(JSON.parse_string(JSON.stringify(bb.hand)))
			if Bout.accepts("hand", state):
				passed += 1
			else:
				expect(false, "hand %d, step %d: a position reached by play passes the check" % [n, guard])
				break
			var pile_a: Array = state["hands"][0] if not (state["hands"][0] as Array).is_empty() else state["won"][0]
			var pile_b: Array = state["talon"] if not (state["talon"] as Array).is_empty() else state["won"][1]
			if not pile_a.is_empty() and not pile_b.is_empty():
				tried += 1
				var moved: Variant = pile_a[0]
				pile_a[0] = pile_b[0]
				pile_b[0] = moved
				if not Bout.accepts("hand", state):
					caught += 1
			if bb.hand_over():
				break
			var legal: Array = bb.legal()
			var pick: Dictionary = legal[rng.randi() % legal.size()]
			if str(pick["type"]) == "claim" and Rules.score(bb.hand, 0) < 66:
				pick = legal[-1]
			if pick.get("claim", false) and Rules.score(bb.hand, 0) < 26:
				pick.erase("claim")
			bb.act(pick)
	expect(passed > 2000, "%d positions of 300 hands (marriages, swaps, closes, calls, counting on and off) pass the check" % passed)
	expect(caught == tried and tried > 2000, "and every one of them fails it once two cards have changed places (%d of %d)" % [caught, tried])
