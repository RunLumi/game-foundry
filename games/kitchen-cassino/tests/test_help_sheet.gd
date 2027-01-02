extends "res://tests/base.gd"
## The "?" button and the recipe card behind it: three drawn steps, the scoring, a key to every
## mark on the table, our two choices, "Why?" for the last hint, and one tap back to the same
## hand. Every face fits without scrolling on a 375 x 667 phone.

const Recipe = preload("res://scripts/recipe_card.gd")


func run() -> void:
	fresh_save()
	await boot()
	app.frozen = true
	app.deal(true, 5)
	await settle(3)
	var help := find("HelpButton") as Button
	expect(help != null and help.text == "?" and help.accessibility_name == I18n.t("Help"), "a ? called Help")
	expect(help.size.x >= 44 and help.size.y >= 44, "at least 44 px (%s)" % help.size)
	# Play comes first: with the lesson done the play screen carries very few words.
	app.game.settings["coach"] = 3
	app.screen.rebuild()
	app.screen.pick(int(app.game.hand["hands"][0][0]))
	await settle(3)
	var budget := 0
	for entry in worded():
		budget += String(entry[1]).split(" ", false).size()
	expect(budget <= 30, "the play screen shows %d words" % budget)
	print("words on the play screen=%d" % budget)
	app.screen.pick(int(app.game.hand["hands"][0][0]))
	await settle(2)
	var table := str(app.game.hand)
	await press("HelpButton")
	expect(app.overlay != null and app.overlay.name == "RecipeCard", "it opens the recipe card")
	expect(app.overlay.face == Recipe.TAKE, "starting at the first step")
	var titles := [I18n.t("Take"), I18n.t("Build"), I18n.t("Lay down"), I18n.t("Bigger builds"), I18n.t("Scoring"), I18n.t("The marks"), I18n.t("Why?")]
	for face in Recipe.FACES:
		expect((find("FaceTitle") as Label).text == titles[face], "face %d is %s" % [face, titles[face]])
		fits(face)
		match face:
			Recipe.TAKE:
				expect(find("DrawTake") != null, "taking is drawn")
			Recipe.BUILD:
				expect(find("DrawBuild") != null, "building is drawn")
				var words := said()
				expect(words.contains(I18n.t("Our choice: one build of each number on the table.")), "the first choice is written")
				expect(words.contains(I18n.t("Our choice: a build belongs to whoever last changed it.")), "the second choice is written")
			Recipe.RAISE:
				expect(find("DrawRaise") != null and find("DrawTwo") != null, "raising and doubling are drawn")
			Recipe.LAY:
				expect(find("DrawLay") != null, "laying down is drawn")
			Recipe.SCORING:
				var words := said()
				for line in ["Most cards", "Most spades", "Ten of diamonds", "Two of spades", "Each ace", "Each sweep"]:
					expect(words.contains(I18n.t(line)), "scoring lists %s" % line)
			Recipe.MARKS:
				for key in Recipe.KEYS:
					var row := find("Key_" + key)
					expect(row != null and not (row.find_children("*", "Label", true, false)[0] as Label).text.is_empty(), "the key explains %s" % key)
			Recipe.WHY:
				expect(find("NoHint") != null, "with no hint yet it says how to get one")
		if face < Recipe.FACES - 1:
			await press("TurnOver")
	await press("TurnBack")
	expect(app.overlay.face == Recipe.MARKS, "it turns back")
	await press("CloseRecipe")
	expect(app.overlay == null and app.screen_name == "play", "one tap closes it")
	expect(str(app.game.hand) == table, "and the hand is as it was")

	await press("HintButton")
	await press("HelpButton")
	expect(app.overlay.face == Recipe.WHY, "after a hint, ? opens on Why")
	expect(find("WhySum") != null and not find("WhySum").items.is_empty(), "the hint's move is written with cards")
	var reason := find("WhyReason") as Label
	expect(reason != null and reason.text.length() > 10, "and one plain reason: %s" % (reason.text if reason != null else ""))
	fits(Recipe.WHY)
	await press("TurnOver")
	expect(app.overlay == null, "the last face goes back to the table")

	# Every reason the hint can give has a sentence.
	var Hint := load("res://scripts/hint.gd")
	var Words := load("res://scripts/words.gd")
	for key in Hint.REASONS:
		expect(Words.REASON_TEXT.has(key), "words for the reason %s" % key)

	# With sweeps off, the scoring face says nothing of them.
	app.game.settings["sweeps"] = false
	app.open_recipe(Recipe.SCORING)
	await settle(3)
	expect(not said().contains(I18n.t("Each sweep")), "no sweep line when sweeps do not count")


func said() -> String:
	var words := PackedStringArray()
	for label in app.overlay.find_children("*", "Label", true, false):
		words.append(label.text)
	return "\n".join(words)


func fits(face: int) -> void:
	var scroll := find("FaceScroll") as ScrollContainer
	var column := scroll.get_child(0) as Control
	expect(column.get_combined_minimum_size().y <= scroll.size.y + 0.5, "face %d fits without scrolling (%.0f in %.0f)"
		% [face, column.get_combined_minimum_size().y, scroll.size.y])
