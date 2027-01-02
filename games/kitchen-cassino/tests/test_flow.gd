extends "res://tests/base.gd"
## A whole game to 11, played only by pressing what is on screen: deck, cards, move buttons,
## receipt lines, the opened pack, the next hand, until somebody wins. The receipt must say
## what the rules say, the pack must hold all 52 cards where they went, the counts grow, and
## the statistics events are only the allowed ones.

const Words = preload("res://scripts/words.gd")
const OpenPack = preload("res://scripts/opened_pack.gd")
const Receipt = preload("res://scripts/receipt.gd")
const Core = preload("res://scripts/telemetry/telemetry_core.gd")
const Store = preload("res://scripts/telemetry/telemetry_store.gd")
const KEY := "AAECAwQFBgcICQoLDA0ODxAREhMUFRYXGBkaGxwdHh8" # published test key
const ALLOWED := ["level_start", "level_complete", "hint_used", "tutorial_complete", "feature_used"]


func watchdog_seconds() -> float:
	return 420.0


func run() -> void:
	fresh_save()
	var telemetry := root.get_node("FoundryTelemetry")
	telemetry.core = Core.new({"endpoint": "https://statistics.example.test", "key": KEY, "kid": "v1", "app": "com.example.game",
		"environment": "development", "platform": "windows", "version": "1.0.0", "os": "11", "device": "desktop", "locale": "en"},
		Store.new("user://probe_telemetry.json"))
	telemetry.core.set_consent(true)
	await boot()
	app.open_drawer()
	await settle(4)
	await press("Opt_to_11")
	expect(app.game.settings["to_11"], "the drawer sets the game to 11")
	await press("CloseDrawer")
	await press("Deck")
	expect(app.game.target() == 11, "the game is to 11")
	var hands := 0
	var games := 0
	var hinted := false
	var packed := false
	var lines_checked := 0
	# At least three hands and one game won: long enough to pass a "next hand" and a "new game".
	while (hands < 3 or games < 1) and hands < 14:
		var turns := 0
		while app.screen_name == "play" and turns < 60:
			if not hinted and (app.game.hand["log"] as Array).size() >= 2:
				await press("HintButton")
				hinted = true
			await take_a_turn(turns)
			await settle(5)
			turns += 1
		expect(app.screen_name == "receipt", "the hand ends on the receipt (on %s after %d turns)" % [app.screen_name, turns])
		if app.screen_name != "receipt":
			break
		hands += 1
		await receipt(hands)
		lines_checked += app.game.score()["lines"].size()
		if not packed:
			packed = true
			await pack()
		var in_game := int(app.game.match_state["hands"])
		var over: bool = not app.game.game_open()
		if over:
			games += 1
			var points: Array = app.game.points()
			var winner := int(app.game.match_state["winner"])
			expect(winner >= 0 and points[winner] >= 11 and points[winner] > points[1 - winner], "somebody wins at 11 or more (%s)" % [points])
			var verdict := find("Verdict") as Label
			expect(verdict != null and verdict.text == app.screen.verdict_text() and verdict.text != "", "the receipt says who won")
		await press("NextHand")
		if over:
			expect(app.screen_name == "play" and app.game.points() == [0, 0] and app.game.game_open(), "New game starts from nothing")
		else:
			expect(app.screen_name == "play" and int(app.game.match_state["hands"]) == in_game, "the next hand is dealt")
	expect(hands >= 3 and games >= 1, "played through (%d hands, %d games)" % [hands, games])
	expect(int(app.game.tally["hands"]) == hands and app.game.completed == hands, "every hand is counted once")
	var names: Array = []
	for event in telemetry.core._state["queue"]:
		if not names.has(event["name"]):
			names.append(event["name"])
	var own := names.filter(func(n: String) -> bool: return not n in ["first_open", "session_start", "session_end", "app_open", "heartbeat", "engagement"])
	for n in own:
		expect(ALLOWED.has(n), "only allowed events are sent: %s" % n)
	for n in ["level_start", "level_complete", "hint_used", "tutorial_complete", "feature_used"]:
		expect(own.has(n), "%s was sent (%s)" % [n, own])
	print("hands=%d games=%d receipt lines=%d" % [hands, games, lines_checked])


func receipt(hands: int) -> void:
	var score: Dictionary = app.game.score()
	var lines: Array = score["lines"]
	for i in lines.size():
		var button := find("Line%d" % i) as Button
		expect(button != null, "line %d is printed" % i)
		if button == null:
			continue
		var words := button.find_children("*", "Label", true, false)
		if int(lines[i]["seat"]) >= 0:
			expect(words[0].text == Receipt.line_name(lines[i]), "line %d names what was earned" % i)
			expect(words[-1].text == str(lines[i]["points"]), "line %d gives its points" % i)
	expect(find("Line%d" % lines.size()) == null, "and there are no other lines")
	await press("Line0")
	var detail := find("Detail0") as Control
	expect(detail.visible, "a tapped line opens")
	var shown := detail.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.accessibility_name != "" and c.get_parent().name == "Cards")
	expect(shown.size() == (lines[0]["cards"] as Array).size(), "it shows the cards that earned it (%d of %d)" % [shown.size(), (lines[0]["cards"] as Array).size()])
	await press("Line0")
	expect(not detail.visible, "and closes again")
	var total: Array = score["total"]
	expect((find("Total_1_1") as Label).text == str(total[0]) and (find("Total_1_2") as Label).text == str(total[1]), "this hand's totals (%d)" % hands)
	var points: Array = app.game.points()
	expect((find("Total_2_1") as Label).text == str(points[0]) and (find("Total_2_2") as Label).text == str(points[1]), "the game's totals (%d)" % hands)


func pack() -> void:
	var state: Dictionary = app.game.hand
	var mark: String = app.game.fingerprint()
	await press("OpenPack")
	expect(app.screen_name == "pack", "the pack opens")
	expect((find("Mark") as Label).text.contains(mark), "with the same mark as at the deal")
	expect((find("Seed") as Label).text.contains(str(state["seed"])), "and its number")
	var entries: Array = OpenPack.listing(state)
	var cards := {}
	for e in entries:
		cards[e["card"]] = true
	expect(entries.size() == 52 and cards.size() == 52, "all 52 cards are listed once")
	var shown := 0
	for deal_no in range(1, 7):
		var grid := find("Cards%d" % deal_no)
		shown += grid.get_child_count()
		expect(grid.get_child_count() == (12 if deal_no == 1 else 8), "deal %d has its cards" % deal_no)
	expect(shown == 52, "52 cards on screen")
	# Where each went must agree with replaying the hand from its log.
	var replayed: Dictionary = Rules.new_hand(int(state["seed"]), int(state["dealer"]), state["options"])
	var dealt := {}
	for c in replayed["table"]:
		dealt[c] = -1
	var seen_deal := 0
	for i in (state["log"] as Array).size() + 1:
		if int(replayed["deal_no"]) != seen_deal:
			seen_deal = int(replayed["deal_no"])
			for seat in 2:
				for c in replayed["hands"][seat]:
					dealt[c] = seat
		if i < (state["log"] as Array).size():
			replayed = Rules.apply(replayed, state["log"][i])["state"]
	var right := 0
	for e in entries:
		if dealt.get(e["card"], -9) == e["to"]:
			right += 1
	expect(right == 52, "each card is listed where it was dealt (%d of 52)" % right)
	await press("BackButton")
	expect(app.screen_name == "receipt", "back to the receipt")
