extends "res://tests/harness.gd"
## The states the store pictures are taken from (main.qa_mode; tools/brand/shots.json names them)
## show what their captions say: a royal marriage on offer, the slate in the middle of a Bummerl
## with chalk dots, a score that has moved and "Open the pack" on the first screen, the opened
## pack with all twenty cards on one phone screen, a tally after many hands, and larger text that
## is larger. They are reached through the game's own moves (the hint's), never by drawing.
const CardView = preload("res://scripts/card.gd")
const Bout = preload("res://scripts/bout.gd")

## Canvas sizes of a store capture (430 x 932, the 6.9-inch phone) and of a 375-wide phone of the same shape.
const PHONES := [Vector2i(430, 932), Vector2i(375, 812)]


func run() -> void:
	label = "capture states"
	watchdog_s = 240.0
	fresh()
	for phone: Vector2i in PHONES:
		var main: Node = await launch(phone)
		var tag := "%dx%d" % [phone.x, phone.y]
		var view := canvas(main)
		# A 40 on offer.
		main.qa_mode("marriage40")
		await settle(3)
		var trumps := int(main.bout.hand["trump_suit"])
		var chip := main.table.actions.get_node_or_null("Marriage%d" % trumps) as Button
		expect(main.bout.my_turn() and chip != null and chip.text == "40" and chip.is_visible_in_tree(), "%s: king and queen of trumps are in hand and the 40 is on offer" % tag)
		expect((main.bout.hand["hands"][0] as Array).has(trumps * 5 + 1) and (main.bout.hand["hands"][0] as Array).has(trumps * 5 + 2), "%s: both cards are really held" % tag)
		expect(not main.slate.visible and Bout.accepts("hand", main.bout.hand), "%s: it is a hand the rules reached" % tag)
		# The slate in the middle of a Bummerl.
		main.qa_mode("home_mid")
		await settle(3)
		var scores: Array = main.bout.game["scores"]
		expect(main.slate.visible and main.slate.kind == "home", "%s: the slate is open" % tag)
		expect(scores != [7, 7] and int(scores[0]) > 0 and int(scores[1]) > 0 and not bool(main.bout.game["over"]), "%s: the Bummerl is running and the score has moved (%s)" % [tag, str(scores)])
		for seat in 2:
			var n := main.slate.page.find_child("Number%d" % seat, true, false) as Label
			expect(n != null and n.text == str(int(scores[seat])), "%s: the slate shows the score of the Bummerl that was played" % tag)
		expect(main.slate.page.find_child("Dots", true, false) != null, "%s: chalk dots are on the slate" % tag)
		var pack_btn := main.slate.page.find_child("PackButton", true, false) as Button
		expect(pack_btn != null and not pack_btn.disabled and pack_btn.get_global_rect().end.y <= view.y, "%s: Open the pack is offered on the first screen" % tag)
		expect(main.bout.has_hand() and not main.bout.hand_over() and main.slate.page.find_child("PackPrint", true, false) != null, "%s: a hand is running and its fingerprint is on the slate" % tag)
		expect(main.bout.last_hand_checked(), "%s: the last hand is a played one that passes the check" % tag)
		# The opened pack: all twenty on one screen.
		main.qa_mode("pack_mid")
		await settle(4)
		var pack_view: Node = main.slate.page.find_child("PackView", true, false)
		expect(main.slate.kind == "pack" and pack_view != null and pack_view.cards.size() == 20, "%s: the pack is open" % tag)
		if pack_view != null:
			pack_view.settle()
			await settle(2)
			var seen := {}
			for i in 20:
				var c: CardView = pack_view.cards[i]
				var r := c.get_global_rect()
				seen[c.card] = true
				expect(r.position.y >= 0.0 and r.end.y <= view.y and r.position.x >= 0.0 and r.end.x <= view.x, "%s: place %d lies on the first screen (%d to %d of %d)" % [tag, i + 1, int(r.position.y), int(r.end.y), int(view.y)])
				expect(c.size.x >= 36.0 and c.accessibility_name.begins_with("Place %d: " % (i + 1)), "%s: place %d is a readable card with its place in its name" % [tag, i + 1])
			expect(seen.size() == 20, "%s: twenty different cards" % tag)
			for name in ["PackPromise", "PrintLine", "SeedLine"]:
				var line := main.slate.page.find_child(name, true, false) as Label
				expect(line != null and line.get_global_rect().end.y <= view.y, "%s: %s is on the first screen too" % [tag, name])
			var bar := (main.slate.scroll as ScrollContainer).get_v_scroll_bar()
			expect(bar.max_value <= bar.page + 1.0, "%s: nothing is left to scroll to (%d of %d)" % [tag, int(bar.max_value), int(bar.page)])
		# The tally after many hands.
		main.qa_mode("tally_many")
		await settle(3)
		var hands := main.slate.page.find_child("Tally_0_0", true, false) as Label
		expect(main.slate.kind == "tally" and hands != null and int(hands.text) >= 1000 and int(hands.text) == int(main.bout.tally["hands"][0]), "%s: the tally shows many hands, as counted (%s)" % [tag, hands.text if hands != null else "?"])
		for row in [1, 2, 3]:
			for seat2 in 2:
				var cell := main.slate.page.find_child("Tally_%d_%d" % [row, seat2], true, false) as Label
				expect(cell != null and int(cell.text) > 0, "%s: row %d is filled for seat %d" % [tag, row, seat2])
		# Larger text is larger.
		main.qa_mode("home_mid")
		await settle(3)
		var plain_title: int = (main.slate.page.find_child("Title", true, false) as Label).get_theme_font_size("font_size")
		var plain_button: int = (main.slate.page.find_child("ContinueButton", true, false) as Button).get_theme_font_size("font_size")
		main.qa_mode("large_home")
		await settle(4)
		var big_title: int = (main.slate.page.find_child("Title", true, false) as Label).get_theme_font_size("font_size")
		var big_button: int = (main.slate.page.find_child("ContinueButton", true, false) as Button).get_theme_font_size("font_size")
		expect(Display.large_text and big_title >= int(plain_title * 1.2) and big_button >= int(plain_button * 1.2), "%s: with larger text the title and buttons are a fifth larger or more (%d to %d, %d to %d)" % [tag, plain_title, big_title, plain_button, big_button])
		Display.set_large_text(false)
		Display.apply(main)
		await quit_scene(main)
	fresh()
