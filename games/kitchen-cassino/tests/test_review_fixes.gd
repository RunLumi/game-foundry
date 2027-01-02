extends "res://tests/base.gd"
## Faults found by an independent review, each on a table laid out for it: the numbers in a
## refusal, which take is marked first, how a sum is written, the rules on the recipe card,
## whose turn it is, receipt lines that open, big builds, long buttons, right-to-left sums,
## what the hint and the lesson claim, the computer's random number, and four moves at once.

const Words = preload("res://scripts/words.gd")
const Recipe = preload("res://scripts/recipe_card.gd")
const LRI := "\u2066"
const PDI := "\u2069"
## Inside a sum the line may not break: "2 +" at the end of a line reads as unfinished.
const PLUS := "\u00a0+\u00a0"
## Cards: suit * 13 + rank; clubs 0, diamonds 13, hearts 26, spades 39.
const AC := 0
const TWO_C := 1
const THREE_C := 2
const FOUR_C := 3
const FIVE_C := 4
const SIX_C := 5
const SEVEN_C := 6
const EIGHT_C := 7
const NINE_C := 8
const TEN_C := 9
const JC := 10
const QC := 11
const KC := 12
const AD := 13
const TWO_D := 14
const SEVEN_D := 19
const EIGHT_D := 20
const AH := 26
const TWO_H := 27
const THREE_H := 28
const SIX_H := 31
const EIGHT_H := 33
const TWO_S := 40
const EIGHT_S := 46
const NINE_S := 47


func run() -> void:
	fresh_save()
	await refusal_numbers()
	await best_take()
	await written_sums()
	await rules_on_the_card()
	await turn_line()
	await receipt_marks()
	await big_builds()
	await long_buttons()
	await right_to_left()
	await claims()
	await computer_number()
	await four_moves()
	await small_phone()
	names()


## Waits until the game is taking taps again, however slow the machine.
func rest() -> void:
	await settle(3)
	var waited := 0
	while not app._holds.is_empty() and waited < 2000:
		await process_frame
		waited += 1


func build(id: int, value: int, cards: Array, owner: int = 1, multiple: bool = false) -> Dictionary:
	return {"id": id, "value": value, "cards": cards, "owner": owner, "multiple": multiple}


## A hand in play with exactly these cards in the player's hand and on the table.
func lay(mine: Array, table: Array, builds: Array = [], size: Vector2i = PHONE, large: bool = false) -> void:
	fresh_save()
	await boot(size)
	app.frozen = true
	app.game.settings["coach"] = 3
	app.game.settings["large"] = large
	app.apply_settings()
	app.deal(true, 7)
	await settle(2)
	var state: Dictionary = app.game.hand.duplicate(true)
	state["hands"][0] = mine.duplicate()
	state["table"] = table.duplicate()
	state["builds"] = builds.duplicate(true)
	state["next_build"] = builds.size() + 1
	state["turn"] = 0
	app.game.hand = state
	app.screen.move = {}
	app.screen.rebuild()
	await settle(3)


func words_of(name: String) -> String:
	var label := find(name) as Label
	return "" if label == null else label.text


func shown() -> String:
	var out := PackedStringArray()
	for entry in worded():
		out.append(entry[1])
	return "\n".join(out)


func refusal_numbers() -> void:
	# A seven in hand, an eight and an ace marked: 8 and 7 + A, so an eight is needed.
	await lay([SEVEN_C, SEVEN_D, KC, QC], [EIGHT_C, AC])
	await press("Hand_%d" % SEVEN_C)
	await press("Table_%d" % EIGHT_C)
	await press("Table_%d" % AC)
	var wanted := I18n.t("You need a card worth {v} in your hand to take that later.").format({"v": 8})
	expect(shown().contains(wanted), "7 onto 8 and A asks for an 8: %s" % words_of("SlipLine"))
	# A five with a nine and a four marked while nines are pegged: 9 and 5 + 4 make nines.
	await lay([FIVE_C, SEVEN_D, KC, QC], [NINE_C, FOUR_C], [build(1, 9, [SIX_H, THREE_H])])
	await press("Hand_%d" % FIVE_C)
	await press("Table_%d" % NINE_C)
	await press("Table_%d" % FOUR_C)
	wanted = I18n.t("There is already a build of {v}. Add to it instead.").format({"v": 9})
	expect(shown().contains(wanted), "5 with 9 and 4 names the 9 that is there: %s" % words_of("SlipLine"))
	# Raising a five to eight while eights are pegged.
	await lay([THREE_C, EIGHT_D, KC, QC], [], [build(1, 5, [AC, FOUR_C]), build(2, 8, [SIX_H, TWO_H])])
	await press("Hand_%d" % THREE_C)
	await press("Build_1")
	expect(shown().contains("There is already a build of 8, so no other build can be raised to it."),
		"a raise onto a taken number says so: %s" % shown().replace("\n", " | "))


func best_take() -> void:
	await lay([TEN_C, KC, QC, JC], [EIGHT_C, TWO_D, FIVE_C, TWO_S])
	await press("Hand_%d" % TEN_C)
	expect(app.screen.sel_loose == [EIGHT_C, TWO_S], "the marked take keeps the two of spades (%s)" % [app.screen.sel_loose])
	await lay([TEN_C, KC, QC, JC], [EIGHT_C, EIGHT_S, TWO_D])
	await press("Hand_%d" % TEN_C)
	expect(app.screen.sel_loose == [TWO_D, EIGHT_S], "equal points: the take with the spade (%s)" % [app.screen.sel_loose])


func written_sums() -> void:
	await lay([NINE_C, KC, QC, JC], [NINE_S, SIX_H, TWO_C, AC])
	await press("Hand_%d" % NINE_C)
	var key := find("Act0") as Button
	var said: String = key.text if key != null else ""
	expect(said == "Take: " + LRI + "9 = 9, 6" + PLUS + "2" + PLUS + "A" + PDI, "groups are set apart by a comma and an ace is A: %s" % said.c_escape())
	await press("Act0")
	var sum := find("SlipSum")
	var marks: Array = [] if sum == null else sum.items.filter(func(t: Dictionary) -> bool: return t.has("mark")).map(func(t: Dictionary) -> String: return t["mark"])
	expect(sum != null and not marks.has("·"), "no dot that reads as times on the slip (%s)" % [marks])
	await lay([AC, KC, QC, JC], [AD, TWO_C])
	await press("Hand_%d" % AC)
	key = find("Act0") as Button
	expect(key != null and key.text == "Take: " + LRI + "A = A" + PDI, "an ace takes an ace: %s" % ("" if key == null else key.text.c_escape()))


func rules_on_the_card() -> void:
	await lay([NINE_C, KC, QC, JC], [TWO_C])
	var all := ""
	app.open_recipe(0)
	await settle(3)
	for face in 10:
		if app.overlay == null:
			break
		all += shown() + "\n"
		var label := String(app.overlay.find_child("TurnOver", true, false).text)
		if label == I18n.t("Back to the table"):
			break
		await press("TurnOver")
	for line in ["Anyone holding that number may take the build, you or the computer.",
			"A build with one peg can be raised: add a card from your hand, up to 10. Either player may do it.",
			"You cannot raise it to a number that already has a peg.",
			"A second group that makes the same number, added at once or later, gives a build two pegs. Then its number can never change."]:
		expect(all.contains(line), "the card says: %s" % line)
	expect(not all.contains("Add a card to change the number, up to 10."), "the loose sentence about changing numbers is gone")


func turn_line() -> void:
	await lay([NINE_C, KC, QC, JC], [TWO_C])
	expect(words_of("TurnLine") == I18n.t("Tap one of your cards."), "with nothing picked up it says it is your turn: '%s'" % words_of("TurnLine"))
	await press("Hand_%d" % NINE_C)
	expect(find("TurnLine") == null and find("Act0") != null, "a picked card replaces the line with its buttons")


func receipt_marks() -> void:
	fresh_save()
	await boot()
	app.frozen = true
	QaStates._finished_hand(app.game, 1)
	app.show_receipt()
	await settle(4)
	var lines: int = app.game.score()["lines"].size()
	for i in lines:
		var mark := find("Line%d" % i).find_child("CardsMark", true, false) as Control
		expect(mark != null and mark.size.x >= 14 and mark.size.y >= 14, "line %d shows it opens onto cards" % i)


func big_builds() -> void:
	var cards := [EIGHT_C, AC, EIGHT_D, AD, EIGHT_H, AH]
	await lay([NINE_C, KC, QC, JC], [TWO_C], [build(1, 9, cards, 1, true)])
	await press("Build_1")
	var peek := find("Peek") as Control
	expect(peek != null and peek.get_meta("cards") == cards, "a tap on a build lays its cards out on the slip")
	if peek != null:
		expect(float(peek.get_meta("column")) >= 24.0 and int(peek.get_meta("font")) >= 16, "large enough to read (%s px wide)" % peek.get_meta("column"))
		var slip := (find("Slip") as Control).get_global_rect()
		expect(slip.grow(1).encloses(peek.get_global_rect()), "on the slip")
	await press("Hand_%d" % NINE_C)
	expect(find("Peek") == null, "picking up a card puts them away")
	await press("Build_1")
	expect(find("Peek") != null and find("Act0") != null, "with a card held, the build is marked and its cards shown")
	# Cards looked at while the computer thinks must not hide the move it then makes.
	await lay([NINE_C, KC, QC, JC], [TWO_C], [build(1, 9, cards, 0, true)])
	var state: Dictionary = app.game.hand.duplicate(true)
	state["turn"] = 1
	state["hands"][1] = [THREE_C, FIVE_C, SEVEN_C, EIGHT_S]
	app.game.hand = state
	app.screen.rebuild()
	await press("Build_1")
	expect(find("Peek") != null, "a build can be looked at on the computer's turn")
	app.frozen = false
	app.screen._next_turn()
	await settle(6)
	expect((app.game.hand["log"] as Array).size() == 1 and find("Peek") == null and find("SlipSum") != null,
		"and then the computer's move is on the slip")


func long_buttons() -> void:
	# Four moves for one selection, and long sums, at the smallest size with Larger text.
	await lay([TWO_C, TWO_D, THREE_C, SIX_C], [AC, AD, TWO_H, KC], [], SMALL_PHONE, true)
	await press("Hand_%d" % TWO_C)
	await settle(3)
	buttons_fit("four moves")
	await lay([FIVE_C, SEVEN_D, TEN_C, KC], [], [build(1, 5, [TWO_C, THREE_C])], SMALL_PHONE, true)
	await press("Hand_%d" % FIVE_C)
	await press("Build_1")
	await settle(3)
	buttons_fit("take, add and raise")
	await lay([TEN_C, KC, QC, JC], [NINE_S, AC, EIGHT_C, TWO_H, SEVEN_C, THREE_C, SIX_H, FOUR_C, FIVE_C, 17], [], SMALL_PHONE, true)
	await press("Hand_%d" % TEN_C)
	await settle(3)
	buttons_fit("a long take")


func buttons_fit(label: String) -> void:
	var count := 0
	for i in 8:
		var key := find("Act%d" % i) as Button
		if key == null:
			break
		count += 1
		var r := key.get_global_rect()
		expect(r.end.y <= root.size.y - 2 and r.end.x <= root.size.x and r.size.y >= 44, "%s: button %d stays on the screen (%s)" % [label, i, r])
		var box := key.get_theme_stylebox("normal")
		var wide := r.size.x - box.content_margin_left - box.content_margin_right
		var need := key.get_theme_font("font").get_multiline_string_size(key.text, HORIZONTAL_ALIGNMENT_CENTER, wide,
			key.get_theme_font_size("font_size")).y
		expect(need + box.content_margin_top + box.content_margin_bottom <= r.size.y + 0.5,
			"%s: button %d holds its words (%.0f in %.0f): %s" % [label, i, need, r.size.y, key.text.c_escape()])
		# The bar under the hand is 72 px with Larger text: a button there that has grown has run off it.
		var bar := (find("HintButton") as Control).get_global_rect()
		if r.position.y > bar.position.y - 4.0:
			expect(r.end.y <= bar.end.y + 0.5, "%s: button %d stays in the bottom bar (%.0f past %.0f)" % [label, i, r.end.y, bar.end.y])
		expect(key.get_theme_font_size("font_size") >= 16, "%s: button %d stays readable" % [label, i])
	expect(count > 0, "%s: there are buttons" % label)


func right_to_left() -> void:
	await lay([TEN_C, KC, QC, JC], [SIX_H, FOUR_C])
	var state: Dictionary = app.game.hand
	var take := {"type": "capture", "card": TEN_C, "loose": [FOUR_C, SIX_H], "builds": []}
	expect(Words.action_label(state, take).contains(LRI + "10 = 6" + PLUS + "4" + PDI), "the whole sum is held left to right")
	# A translation that puts the sum first: each part is still held.
	var table := Translation.new()
	table.locale = "sq"
	table.add_message("Take: {v} = {sum}", "{sum} = {v} :خذ")
	table.add_message("Build {v}: {sum}", "ابنِ {v}: {sum}")
	TranslationServer.add_translation(table)
	TranslationServer.set_locale("sq")
	var turned: String = Words.action_label(state, take)
	expect(turned.contains(LRI + "6" + PLUS + "4" + PDI) and turned.contains(LRI + "10" + PDI), "sum and number held apart: %s" % turned.c_escape())
	var built: String = Words.action_label(state, {"type": "build", "card": TEN_C, "loose": [FOUR_C, SIX_H], "onto": -1, "value": 10})
	expect(built.count(LRI) == built.count(PDI) and built.contains(LRI + "10, 6" + PLUS + "4" + PDI), "a build's sum too: %s" % built.c_escape())
	TranslationServer.remove_translation(table)
	I18n.apply("en")


func claims() -> void:
	var quiet := "This card is worth no points of its own, and no single card can now sweep the table or take a scoring card it could not take before."
	expect(Words.reason("safe_trail") == quiet, "the quiet card's reason: %s" % Words.reason("safe_trail"))
	await lay([NINE_C, KC, QC, JC], [TWO_C, SIX_H])
	app.game.settings["coach"] = 2
	app.screen.refresh()
	await settle(2)
	expect(words_of("CoachWords") == "Yellow cards are the ones your move uses. Tap table cards to change them.",
		"the lesson is true for a take and for a build: %s" % words_of("CoachWords"))


## The computer may not get a number that depends on cards it has not seen.
func computer_number() -> void:
	await lay([NINE_C, KC, QC, JC], [TWO_C, SIX_H, FOUR_C])
	var state: Dictionary = app.game.hand.duplicate(true)
	state["turn"] = 1
	state["hands"][1] = [THREE_C, FIVE_C, SEVEN_C, EIGHT_D]
	app.game.opponent = 0
	var chosen := {}
	for seed_value in range(1, 60):
		state["seed"] = seed_value * 1009
		app.game.hand = state
		chosen[str(app.game.computer_action())] = true
	expect(chosen.size() == 1, "the same sight gives the same move whatever the pack's number (%d different)" % chosen.size())


func four_moves() -> void:
	await lay([TWO_C, TWO_D, THREE_C, SIX_C], [AC, AD, TWO_H, KC])
	var offered: Array = Rules.action_for_selection(app.game.hand, TWO_C, [AC, AD, TWO_H], [])
	expect(offered.size() == 4, "a table with four moves for one selection (%d)" % offered.size())
	await press("Hand_%d" % TWO_C)
	await settle(3)
	var keys: Array = []
	for i in 8:
		var key := find("Act%d" % i) as Button
		if key != null:
			keys.append(key)
	expect(keys.size() == offered.size(), "every move has its button (%d of %d)" % [keys.size(), offered.size()])
	var others: Array = []
	for c in app.game.hand["table"]:
		others.append(find("Table_%d" % c))
	for c in app.game.hand["hands"][0]:
		others.append(find("Hand_%d" % c))
	others.append(find("HintButton"))
	for key in keys:
		var r: Rect2 = key.get_global_rect()
		expect(r.size.x >= 44 and r.size.y >= 44, "%s can be tapped" % key.name)
		for other in others:
			expect(not r.intersects((other as Control).get_global_rect()), "%s does not lie on %s" % [key.name, other.name])
		for twin in keys:
			if twin != key:
				expect(not r.intersects((twin as Control).get_global_rect()), "%s and %s do not overlap" % [key.name, twin.name])
	# A button that has just appeared is not pressed by a tap already on its way.
	await press("Hand_%d" % TWO_C)
	await rest()
	app.screen.pick(TWO_C)
	await settle(2)
	var last := find("Act%d" % (offered.size() - 1)) as Control
	if last != null and offered.size() > 2:
		var at := last.get_global_rect().get_center()
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = at
			event.global_position = at
			root.push_input(event)
		await settle(3)
		expect((app.game.hand["log"] as Array).is_empty(), "a move button that has just appeared waits a moment")
		await rest()
		for pressed in [true, false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.pressed = pressed
			event.position = at
			event.global_position = at
			root.push_input(event)
		await settle(3)
		expect((app.game.hand["log"] as Array).size() == 1, "and then works")
	else:
		expect(false, "the fourth button is there to try")


## At 320 x 568: a long reason shown while a build's cards are on the slip keeps all its words,
## and no face of the recipe card needs scrolling.
func small_phone() -> void:
	for large in [false, true]:
		await lay([THREE_C, EIGHT_D, KC, QC], [], [build(1, 5, [AC, FOUR_C]), build(2, 8, [SIX_H, TWO_H])], SMALL_PHONE, large)
		await press("Hand_%d" % THREE_C)
		await press("Build_1")
		var line := find("WhyLine") as Label
		expect(line != null, "the reason is shown beside the build's cards")
		if line != null:
			var need := line.get_theme_font("font").get_multiline_string_size(line.text, HORIZONTAL_ALIGNMENT_CENTER, line.size.x,
				line.get_theme_font_size("font_size")).y
			expect(need <= line.size.y + 0.5, "all of it fits%s (%.0f in %.0f)" % [", Larger text" if large else "", need, line.size.y])
			var r := line.get_global_rect()
			var paper := (line.get_parent().get_child(line.get_index() - 1) as Control).get_global_rect()
			expect(r.end.y <= root.size.y - 2 and paper.grow(4.5).encloses(r), "on its strip of paper%s (%s in %s)" % [", Larger text" if large else "", r, paper])
			for c in app.game.hand["hands"][0]:
				expect(not r.intersects((find("Hand_%d" % c) as Control).get_global_rect()), "and on no card")
	await lay([NINE_C, KC, QC, JC], [TWO_C], [], SMALL_PHONE)
	for face in Recipe.FACES:
		app.open_recipe(face)
		await settle(4)
		var scroll := find("FaceScroll") as ScrollContainer
		var need: float = (scroll.get_child(0) as Control).get_combined_minimum_size().y
		expect(need <= scroll.size.y + 0.5, "recipe face %d fits 320 x 568 (%.0f in %.0f)" % [face, need, scroll.size.y])


func names() -> void:
	expect([Words.level_name(0), Words.level_name(1), Words.level_name(2)] == ["Gentle", "Careful", "Crafty"],
		"the three are Gentle, Careful and Crafty (%s)" % [[Words.level_name(0), Words.level_name(1), Words.level_name(2)]])
