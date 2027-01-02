extends "res://tests/harness.gd"
## A whole Bummerl, played through the real scene with taps against the computer player: every
## hand to its end, the result page, the slate's numbers, the opened pack, the tally, the chalk
## dots, and a new Bummerl after it. In the middle the game is killed and started again. Then
## a second Bummerl with "Count my points for me" off (the player calls 66 through the chip),
## and hands against each of the three computer players.
const Bout = preload("res://scripts/bout.gd")
const Deal = preload("res://scripts/deal.gd")
const Tally = preload("res://scripts/tally.gd")
const CardView = preload("res://scripts/card.gd")
const Words = preload("res://scripts/words.gd")


## The twenty card nodes lie where the hand says they are.
func _table_matches(main: Node, tag: String) -> void:
	var t: Control = main.table
	var h: Dictionary = main.bout.hand
	var seen := 0
	for c: CardView in t.cards:
		if c.visible:
			seen += 1
	expect(seen == 20, "%s: all twenty cards are on the table (%d)" % [tag, seen])
	for id: int in h["hands"][0]:
		expect(t.cards[id].face_up and t.cards[id].mouse_filter == Control.MOUSE_FILTER_STOP, "%s: the player's cards are face up and can be touched" % tag)
	for id2: int in h["hands"][1]:
		expect(t.cards[id2].face_up == (h["shown"][1] as Array).has(id2), "%s: the other hand is face down, except what it has shown" % tag)
	for id3: int in h["talon"]:
		expect(not t.cards[id3].face_up, "%s: the talon is face down" % tag)
	for seat in 2:
		for id4: int in h["won"][seat]:
			expect(not t.cards[id4].face_up and t.cards[id4].mouse_filter == Control.MOUSE_FILTER_IGNORE, "%s: won cards lie face down in a pile" % tag)
	if int(h["trump_card"]) >= 0:
		expect(t.cards[int(h["trump_card"])].face_up != bool(h["closed"]), "%s: the trump card is face up until the talon is closed" % tag)


func _result_page(main: Node, before: Array, tag: String) -> void:
	var r: Dictionary = main.bout.result()
	var g: Dictionary = main.bout.game
	var page: Control = main.slate.page
	expect(main.slate.visible and main.slate.kind == "result", "%s: the result is on the slate" % tag)
	expect(bool(r["over"]) and int(r["winner"]) in [0, 1] and int(r["game_points"]) in [1, 2, 3], "%s: the hand has a winner and 1 to 3 game points" % tag)
	var want: Array = before.duplicate()
	want[int(r["winner"])] = maxi(0, int(want[int(r["winner"])]) - int(r["game_points"]))
	expect(g["scores"] == want, "%s: the winner's number went down by the game points (%s to %s)" % [tag, str(before), str(g["scores"])])
	for seat in 2:
		var n := page.find_child("Number%d" % seat, true, false) as Label
		expect(n != null and n.text == str(int(g["scores"][seat])), "%s: the slate shows %d for seat %d" % [tag, int(g["scores"][seat]), seat])
	var old := page.find_child("Old%d" % int(r["winner"]), true, false) as Label
	expect(old != null and old.text == str(int(before[int(r["winner"])])), "%s: the old number stands struck through beside the new one" % tag)
	var gp := page.find_child("GamePoints", true, false) as Label
	expect(gp != null and gp.text.ends_with(str(int(r["game_points"]))), "%s: the game points are written (%s)" % [tag, gp.text if gp != null else ""])
	var title := page.find_child("Title", true, false) as Label
	var them := Words.opponent(main.bout.level)
	if bool(g["over"]):
		expect(title.text == ("The Bummerl is yours." if int(g["winner"]) == 0 else "%s wins the Bummerl." % them), "%s: the title names the Bummerl's winner" % tag)
	else:
		expect(title.text == ("Your hand." if int(r["winner"]) == 0 else "%s takes the hand." % them), "%s: the title names the hand's winner" % tag)
	var reason := page.find_child("Reason", true, false) as Label
	expect(reason != null and reason.text != "" and not reason.text.contains("%"), "%s: one sentence says how it ended: %s" % [tag, reason.text if reason != null else ""])
	var pts: Array = r["points"]
	if str(r["reason"]) == "last_trick":
		expect(reason.text.begins_with("Nobody called 66."), "%s: a hand the last trick decided says that nobody called 66: %s" % [tag, reason.text])
	if str(r["reason"]) == "close_failed":
		expect(reason.text.ends_with("closed the talon and did not go out."), "%s: a failed close is said without a number that could mislead: %s" % [tag, reason.text])
	if str(r["reason"]) in ["claim", "wrong_claim"]:
		var about := int(r["winner"]) if str(r["reason"]) == "claim" else 1 - int(r["winner"])
		expect(reason.text.contains(str(int(pts[about]))), "%s: and gives the points it turns on (%d)" % [tag, int(pts[about])])


func _pack_page(main: Node, tag: String) -> void:
	(main.slate.page.find_child("PackButton", true, false) as Button).pressed.emit()
	await settle(4)
	expect(main.slate.kind == "pack", "%s: Open the pack opens the pack" % tag)
	var view: Node = main.slate.page.find_child("PackView", true, false)
	expect(view != null and view.cards.size() == 20, "%s: twenty cards are laid out" % tag)
	var h: Dictionary = main.bout.last_hand
	var report: Array = Deal.report(h)
	var ids := {}
	for i in 20:
		var c: CardView = view.cards[i]
		ids[c.card] = true
		expect(c.card == int(h["pack"][i]) and c.face_up, "%s: place %d shows the card that lay there" % [tag, i + 1])
		expect(c.card == int(report[i]["card"]) and view.slots[i] != null, "%s: and has a place to go to" % tag)
	expect(ids.size() == 20, "%s: twenty different cards" % tag)
	expect(Deal.shuffle(int(str(h["seed"]))) == h["pack"], "%s: the order is the one its shuffle number gives" % tag)
	view.settle()
	await settle(2)
	var talon_words := 0
	for i2 in range(11, 20):
		var cap: Label = view.captions[i2]
		expect(cap != null and cap.text != "", "%s: talon place %d says who drew it" % [tag, i2 + 1])
		var e: Dictionary = report[i2]
		if str(e["how"]) == "draw":
			expect(cap.text == ("you" if int(e["seat"]) == 0 else Words.opponent(main.bout.level)), "%s: place %d went to %s" % [tag, i2 + 1, cap.text])
			talon_words += 1
		else:
			expect(cap.text == "stayed", "%s: place %d stayed in the talon" % [tag, i2 + 1])
	expect(talon_words == (h["draws"] as Array).size(), "%s: as many cards are marked drawn as were drawn" % tag)
	for i3 in 20:
		var c2: Control = view.cards[i3]
		var slot: Control = view.slots[i3]
		expect(c2.global_position.distance_to(slot.global_position) < 1.5, "%s: card %d lies on its place" % [tag, i3 + 1])
	var seed_line := main.slate.page.find_child("SeedLine", true, false) as Label
	expect(seed_line != null and seed_line.text.contains(str(h["seed"])), "%s: the shuffle number is shown" % tag)
	# The fingerprint on this page is the one anybody gets from the shuffle number and the twenty cards.
	var numbers: PackedStringArray = []
	for i4 in 20:
		numbers.append(str((view.cards[i4] as CardView).card))
	var recomputed := ("%s:%s" % [str(h["seed"]), ",".join(numbers)]).sha256_text().left(8)
	var print_line := main.slate.page.find_child("PrintLine", true, false) as Label
	expect(print_line != null and print_line.text.ends_with(recomputed), "%s: the fingerprint shown is the one recomputed from the opened pack (%s)" % [tag, recomputed])
	expect(main.slate.page.find_child("PackPromise", true, false) != null and Bout.accepts("hand", h), "%s: the promise about the pack stands over a pack that passed the check" % tag)
	var trump_cap: Label = view.captions[6]
	expect(trump_cap != null and trump_cap.text != "", "%s: the trump card (place 7) says where it went: %s" % [tag, trump_cap.text if trump_cap != null else ""])
	expect(bool(main.settings["pack_seen"]), "%s: the game remembers that this pack was opened" % tag)
	(main.slate.back_btn as Button).pressed.emit()
	await settle()
	expect(main.slate.kind == "result", "%s: Back returns to the result" % tag)


func _tally_page(main: Node, tag: String) -> void:
	(main.slate.page.find_child("TallyButton", true, false) as Button).pressed.emit()
	await settle()
	expect(main.slate.kind == "tally", "%s: the tally opens" % tag)
	var t: Dictionary = main.bout.tally
	var keys := ["hands", "trump_aces", "marriages", "royal_marriages"]
	for i in keys.size():
		for seat in 2:
			var cell := main.slate.page.find_child("Tally_%d_%d" % [i, seat], true, false) as Label
			expect(cell != null and cell.text == str(int(t[keys[i]][seat])), "%s: the tally shows %s for seat %d as counted (%s)" % [tag, keys[i], seat, cell.text if cell != null else "?"])
	var mean := main.slate.page.find_child("Tally_4_0", true, false) as Label
	expect(mean != null and mean.text == "%.2f" % Tally.mean_points(t, 0), "%s: and the mean card points" % tag)
	(main.slate.back_btn as Button).pressed.emit()
	await settle()


func _bummerl(main: Node, tag: String, kill_after_hand: int = -1) -> Node:
	var hands := 0
	var guard := 0
	while not bool(main.bout.game.get("over", false)) and guard < 40:
		guard += 1
		hands += 1
		var label2 := "%s, hand %d" % [tag, hands]
		var before: Array = (main.bout.game["scores"] as Array).duplicate()
		expect(not main.slate.visible and main.bout.has_hand() and not main.bout.hand_over(), "%s: a hand is on the table" % label2)
		_table_matches(main, label2 + " at the start")
		var moves := 0
		while main.bout.my_turn() and moves < 40:
			moves += 1
			var h: Dictionary = main.bout.hint()
			if not move(main, h["action"]):
				expect(false, "%s: the move %s is carried out by taps" % [label2, str(h["action"])])
				break
			if moves == 3:
				_table_matches(main, label2 + " after three moves")
				if hands == kill_after_hand:
					var left: Dictionary = main.bout.hand.duplicate(true)
					main.free()
					await settle(2)
					main = await launch()
					expect(main.bout.hand == left and not main.slate.visible, "%s: killed and started again, the same hand is on the table" % label2)
		await settle(2)
		expect(main.bout.hand_over(), "%s: the hand is played to its end (%d moves)" % [label2, moves])
		_table_matches(main, label2 + " at the end")
		var r: Dictionary = main.bout.result()
		var total := int(main.bout.hand["trick_points"][0]) + int(main.bout.hand["trick_points"][1])
		expect(total <= 120 and (total == 120) == ((main.bout.hand["won"][0] as Array).size() + (main.bout.hand["won"][1] as Array).size() == 20), "%s: the card points add up (%d)" % [label2, total])
		_result_page(main, before, label2)
		if hands == 1:
			await _pack_page(main, label2)
			await _tally_page(main, label2)
		expect(int(r["winner"]) in [0, 1], "%s: somebody won" % label2)
		if not bool(main.bout.game["over"]):
			(main.slate.page.find_child("NextButton", true, false) as Button).pressed.emit()
			await settle()
	expect(bool(main.bout.game.get("over", false)), "%s: the Bummerl came to an end in %d hands" % [tag, hands])
	expect(hands >= 3, "%s: it took at least three hands (%d)" % [tag, hands])
	return main


func run() -> void:
	label = "flow"
	watchdog_s = 400.0
	fresh()
	var main: Node = await launch()
	main = await _bummerl(main, "first Bummerl", 2)
	var g: Dictionary = main.bout.game
	var loser_me := int(g["winner"]) != 0
	var dots := int(g["dots"])
	expect(dots == (2 if bool(g["schneider"]) else 1), "the loser gets one chalk dot, or two for a Schneider (%d)" % dots)
	expect(int(main.settings["dots_me"]) == (dots if loser_me else 0) and int(main.settings["dots_them"]) == (0 if loser_me else dots), "and the dots are written to the right side")
	var dot_line := main.slate.page.find_child("DotLine", true, false) as Label
	expect(dot_line != null and dot_line.text.contains("chalk dot"), "the slate says so: %s" % (dot_line.text if dot_line != null else ""))
	expect(main.slate.page.find_child("Dots", true, false) != null, "and draws the dots")
	var hands_played := int(main.settings["hands_played"])
	expect(hands_played == int(g["hands"]), "every hand of the Bummerl was counted once (%d)" % hands_played)
	expect(main.bout.tally["hands"] == [hands_played, hands_played], "and the tally counted each deal once")
	# A new Bummerl, with the player calling 66.
	await visit(main, "home")
	(main.slate.page.find_child("CountSwitch", true, false) as Button).button_pressed = false
	await settle()
	expect(not bool(main.settings["count_points"]), "Count my points for me is switched off")
	main.qa_mode("home")
	main.bout.game = g
	main.bout.hand = {}
	main.slate.open("home")
	await settle()
	var start := main.slate.page.find_child("NewBummerlButton", true, false) as Button
	expect(start != null, "a finished Bummerl offers a new one")
	start.pressed.emit()
	await settle()
	expect(main.bout.game["scores"] == [7, 7] and not main.slate.visible and main.bout.has_hand(), "the new Bummerl starts at 7 and 7 with a dealt hand")
	expect(main.bout.hand["options"]["auto_claim"] == [false, true], "in which the player calls 66 himself, and the computer's points are still counted for it")
	expect(main.table.points_lbl.text == "", "and the slate's edge no longer counts the points")
	main = await _bummerl(main, "second Bummerl (player calls 66)")
	var claims := 0
	for n in 1:
		claims += 1 if str(main.bout.result()["reason"]) in ["claim", "wrong_claim", "last_trick", "close_failed", "close_beaten"] else 0
	expect(claims == 1, "its last hand ended in a way the rules know")
	# A hand against each computer player, and the wipe question.
	for level in 3:
		main.qa_mode("first")
		main.set_setting("level", level)
		main.set_setting("count_points", true)
		main.new_bummerl()
		await settle()
		expect(main.table.name_them.text == Words.OPPONENTS[level], "%s sits across" % Words.OPPONENTS[level])
		var moves2 := play_hand_out(main)
		await settle()
		expect(main.bout.hand_over() and main.slate.kind == "result", "a hand against %s is played out (%d moves)" % [Words.OPPONENTS[level], moves2])
	(main.slate.page.find_child("NextButton", true, false) as Button).pressed.emit()
	await settle()
	move(main, main.bout.hint()["action"])
	main.table.home_btn.pressed.emit()
	await settle()
	var scores: Array = (main.bout.game["scores"] as Array).duplicate()
	var seed_before := str(main.bout.hand["seed"])
	(main.slate.page.find_child("NewBummerlButton", true, false) as Button).pressed.emit()
	await settle()
	expect(main.slate.kind == "wipe" and main.bout.game["scores"] == scores and str(main.bout.hand["seed"]) == seed_before, "New Bummerl in a running one asks before wiping anything")
	(main.slate.page.find_child("KeepButton", true, false) as Button).pressed.emit()
	await settle()
	expect(main.slate.kind == "home" and str(main.bout.hand["seed"]) == seed_before, "Keep it keeps it")
	(main.slate.page.find_child("NewBummerlButton", true, false) as Button).pressed.emit()
	await settle()
	(main.slate.page.find_child("WipeButton", true, false) as Button).pressed.emit()
	await settle()
	expect(main.bout.game["scores"] == [7, 7] and str(main.bout.hand["seed"]) != seed_before and not main.slate.visible, "Wipe it deals a new Bummerl")
	await quit_scene(main)
	fresh()
