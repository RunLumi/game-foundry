extends "res://tests/harness.gd"
## The "?" sheet: the round Help button is in the header of the play screen, 44 px or more;
## it opens a sheet with the rules in three drawn steps, a key for every mark the table can
## show (Table.MARKS) and "Why?" for the last hint; one tap closes it and the focus goes back
## to where it was. The reason shown is the engine's own, in words, for the hinted move.
const Table = preload("res://scripts/table.gd")
const RuleCard = preload("res://scripts/rule_card.gd")
const Reasons = preload("res://scripts/reasons.gd")
const Hint = preload("res://scripts/hint.gd")
const CardView = preload("res://scripts/card.gd")


func run() -> void:
	label = "help sheet"
	fresh()
	var main: Node = await launch()
	main.qa_mode("first")
	await settle()
	var t: Control = main.table
	var sheet: Control = main.rule_card
	var help: Button = t.help_btn
	expect(help.get_parent().get_parent() == t.header, "the Help button sits in the header of the play screen")
	expect(help.accessibility_name == "Help" and help.size.x >= 44.0 and help.size.y >= 44.0, "it is named Help and is %dx%d" % [int(help.size.x), int(help.size.y)])
	expect(absf(help.size.x - help.size.y) < 1.0 and help.glyph == "help", "it is round and shows the question mark")
	expect(help.get_global_rect().end.x <= canvas(main).x and help.get_global_rect().position.x > canvas(main).x * 0.75, "it is at the right end of the header")
	expect(not sheet.visible, "the sheet is closed while playing")
	help.grab_focus()
	help.pressed.emit()
	await settle()
	expect(sheet.visible, "the Help button opens the sheet")
	expect(sheet.close_btn.has_focus(), "the focus moves onto the sheet")
	for i in 3:
		var step := sheet.body.get_node_or_null("Step%d" % (i + 1)) as Control
		expect(step != null and step.get_node_or_null("Picture") != null, "step %d is there with its picture" % (i + 1))
		if step != null:
			expect((step.get_node("Picture") as Control).size.x >= 80.0, "and the picture has room")
	expect(sheet.body.get_node_or_null("Step4") == null and RuleCard.STEPS.size() == 3, "there are three steps, not more")
	for id: String in Table.MARKS:
		var row := sheet.body.get_node_or_null("Key_%s" % id) as Control
		expect(row != null, "the key explains the table's mark \"%s\"" % id)
		if row != null:
			var words := ""
			for l in row.find_children("*", "Label", true, false):
				words += (l as Label).text
			expect(words.length() > 12, "with words: %s" % words.left(40))
	expect(sheet.body.get_node_or_null("Key_dot") != null, "the slate's chalk dot is in the key too")
	var ids: Array = RuleCard.KEY.map(func(e: Array) -> String: return e[0])
	for id2: String in ids:
		expect(id2 == "dot" or Table.MARKS.has(id2), "the key explains nothing the game does not show (%s)" % id2)
	# The rules the game enforces and the three steps leave out, each with its mark (review of 2027-01-02).
	var fine := {
		"wait": ["once you have won a trick", "count for nothing"],
		"jack": ["swap the jack of trumps", "on your lead", "face-down card is left"],
		"close": ["two or more cards lie face down", "2 game points", "3 if it had no trick when you closed"],
		"last": ["talon is used up", "nobody has gone out", "last trick wins", "1 game point"],
		"points": ["1 game point", "2 if the other side has fewer than 33", "3 if it has no trick", "when the talon was closed"],
		"call": ["calling 66 on your lead", "wrong call", "nobody calls counts for nothing"],
	}
	expect(RuleCard.FINE.size() == fine.size(), "six rules stand under the three steps")
	for id3: String in fine:
		var rule := sheet.body.get_node_or_null("Rule_%s" % id3) as Control
		expect(rule != null and rule.get_node_or_null("Picture") != null and (rule.get_node("Picture") as Control).size.x >= 40.0, "the rule \"%s\" is on the sheet with its picture" % id3)
		if rule == null:
			continue
		var said := ""
		for l2 in rule.find_children("*", "Label", true, false):
			said += (l2 as Label).text.to_lower()
		for part: String in fine[id3]:
			expect(said.contains(part.to_lower()), "the rule \"%s\" says: %s" % [id3, part])
		expect(said.split(" ").size() <= 50, "and is short (%d words)" % said.split(" ").size())
	# What those sentences say is what the rules do.
	var manual := {"auto_claim": [false, false], "tournament_close": false}
	var probe: Dictionary = Rules.new_hand(3, 1, manual)
	expect(Rules.can_close(probe) and (probe["talon"] as Array).size() >= 2, "closing is allowed on lead with two or more cards face down")
	probe["talon"] = [(probe["talon"] as Array)[0]]
	expect(not Rules.can_close(probe), "and not with one")
	expect(not Rules.legal_actions(Rules.new_hand(3, 1, manual)).has({"type": "claim"}), "66 cannot be called before a trick has been won")
	# How to check a pack: the paragraph gives the whole recipe.
	var seal := sheet.body.get_node_or_null("Seal") as Label
	expect(seal != null and sheet.body.get_node_or_null("SealTitle") != null, "the sheet says how to check a pack")
	if seal != null:
		for part2 in ["fingerprint", "shuffle number", "SplitMix64", "0x9E3779B97F4A7C15", "top 32 bits", "SHA-256", "first 8 hex characters", "colon", "commas", "hearts, diamonds, spades, clubs", "jack, queen, king, ten, ace"]:
			expect(seal.text.contains(part2), "the recipe names: %s" % part2)
		for claim in ["provably", "certified", "guarantee", "fair"]:
			expect(not seal.text.to_lower().contains(claim), "and claims nothing it cannot keep (%s)" % claim)
	for id4 in ["trump", "left", "points"]:
		expect(Table.MARKS.has(id4), "the table's marks include \"%s\"" % id4)
	expect(sheet.why.text == RuleCard.WHY_EMPTY, "before any hint, Why? says how to get one")
	# One tap closes; the focus is back on the button that opened it.
	sheet.close_btn.pressed.emit()
	await settle()
	expect(not sheet.visible and help.has_focus(), "one tap closes the sheet and the focus is back on Help")
	# After a hint, Why? gives the engine's reason for that very move.
	var hint: Dictionary = main.bout.hint()
	t.hint_btn.pressed.emit()
	help.pressed.emit()
	await settle()
	var want := Reasons.sentence(Reasons.keep(hint))
	expect(want != "" and sheet.why.text == want, "Why? shows the reason for the hinted move: %s" % sheet.why.text)
	expect(not sheet.why.text.contains("{") and not sheet.why.text.contains("%"), "with every number and name filled in")
	(sheet.get_node("Shade") as Button).pressed.emit()
	await settle()
	expect(not sheet.visible, "a tap beside the sheet closes it as well")
	help.pressed.emit()
	await settle()
	var done := sheet.body.get_node_or_null("DoneButton") as Button
	expect(done != null and done.size.y >= 44.0, "the sheet ends with a button back to the table")
	if done != null:
		done.pressed.emit()
	expect(not sheet.visible, "which closes it")
	# Every reason the engine can give has a sentence, and the sentence uses only marks the engine fills.
	for key: String in Hint.KEYS:
		expect(Reasons.TEXT.has(key), "there is a sentence for the reason \"%s\"" % key)
	for key2: String in Reasons.TEXT:
		expect(Hint.KEYS.has(key2.trim_suffix("_1")), "no sentence for a reason the engine does not give (%s)" % key2)
	expect(Reasons.sentence({"key": "exact_win", "args": {"card": 4, "game_points": 1}}).contains("1 game point,"), "one game point is said in the singular")
	expect(Reasons.sentence({"key": "exact_win", "args": {"card": 4, "game_points": 2}}).contains("2 game points,"), "two in the plural")
	expect(Reasons.sentence({"key": "highest_trump", "args": {"card": 4}}) == "Ace of hearts. Your highest trump.", "a sentence about a card begins with its name")
	expect(Reasons.sentence({"key": "nonsense", "args": {}}) == "" and Reasons.sentence({"key": "highest_trump", "args": "x"}) == "", "an unknown reason gives no sentence")
	var rng := RandomNumberGenerator.new()
	rng.seed = 66
	var seen := {}
	for n in 300:
		main.qa_mode("first")
		main.bout.deal(rng.randi())
		main.table.sync()
		if not main.bout.my_turn():
			main.table.play_steps(main.bout.answer())
		var guard := 0
		while main.bout.my_turn() and guard < 30:
			guard += 1
			var h: Dictionary = main.bout.hint()
			var kept := Reasons.keep(h)
			var text := Reasons.sentence(kept)
			seen[str(h["reason_key"])] = true
			if text == "" or text.contains("{"):
				expect(false, "the reason \"%s\" with %s makes a whole sentence (got \"%s\")" % [h["reason_key"], str(h["reason_args"]), text])
				break
			if (h["reason_args"] as Dictionary).has("card"):
				expect(text.contains(CardView.name_of(int(h["reason_args"]["card"]))), "the sentence names the card: %s" % text)
			if not move(main, h["action"]):
				break
	expect(seen.size() >= 12, "the hands met at least 12 kinds of reason (%d: %s)" % [seen.size(), ", ".join(seen.keys())])
	await quit_scene(main)
	fresh()
