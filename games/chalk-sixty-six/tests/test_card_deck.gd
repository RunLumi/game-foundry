extends "res://tests/harness.gd"
## The deck (AGENTS.md, playing cards must look like real cards). This game's pack has twenty
## cards: ace, ten, king, queen, jack in four suits.
##   - all twenty faces and the back draw without an error, each from a plan unlike any other:
##     two corner indices, the ace one pip, the ten exactly ten pips inside the card and clear
##     of the corner index, the courts a figure each (jack, queen, king);
##   - every card's accessibility name is its rank and suit, a face-down card gives nothing away;
##   - the four-colour deck gives each suit its own ink, and suits also differ by shape;
##   - in the player's fanned hand, at 375x667 and 414x896, with Larger text on and off, every
##     card's corner index lies inside the screen (and inside the safe frame), and the part of
##     the index not covered by the next card is wide enough to read.
## A headless run has no pixels to compare: "distinct" is checked on what each face is drawn
## from. The pictures themselves were looked at (tools/card_sheet.gd).
const DeckArt = preload("res://scripts/deck_art.gd")
const CardView = preload("res://scripts/card.gd")
const Table = preload("res://scripts/table.gd")
const Chalk = preload("res://scripts/chalk.gd")
const RANKS := ["Jack", "Queen", "King", "Ten", "Ace"]
const SUITS := ["hearts", "diamonds", "spades", "clubs"]


func run() -> void:
	label = "card deck"
	fresh()
	var plans := {}
	var holder := Control.new()
	root.add_child(holder)
	for id in 20:
		var plan := DeckArt.plan(id)
		var key := JSON.stringify([plan["index"], plan["suit"], plan["court"], (plan["pips"] as Array).size()])
		expect(not plans.has(key), "card %d is drawn unlike every other card (%s)" % [id, key])
		plans[key] = true
		expect(int(plan["corners"]) == 2, "card %d has its index in two corners" % id)
		expect(plan["index"] == DeckArt.RANK_INDEX[Rules.rank(id)] and plan["suit"] == SUITS[Rules.suit(id)], "card %d shows its own rank and suit" % id)
		match Rules.rank(id):
			Rules.RANK_A:
				expect((plan["pips"] as Array).size() == 1 and plan["court"] == "", "the ace has one large pip")
			Rules.RANK_TEN:
				expect((plan["pips"] as Array).size() == 10, "the ten has ten pips")
			_:
				expect(plan["court"] == ["jack", "queen", "king"][Rules.rank(id)] and (plan["pips"] as Array).is_empty(), "card %d is a court with its figure" % id)
		var c: CardView = CardView.new()
		c.setup(id)
		c.size = Vector2(84, 118)
		holder.add_child(c)
		expect(c.accessibility_name == "%s of %s" % [RANKS[Rules.rank(id)], SUITS[Rules.suit(id)]], "card %d is named %s" % [id, c.accessibility_name])
		c.face_up = false
		expect(c.accessibility_name == "Face-down card", "face down it gives nothing away")
		c.face_up = true
		c.four_colour = true
	expect(plans.size() == 20, "twenty different faces")
	# The ten: ten pips, all inside the card, none under the corner index.
	var zone := DeckArt.index_zone()
	var field := Rect2(0.385, 0.13, 0.23, 0.74)
	var src := FileAccess.get_file_as_string("res://scripts/deck_art.gd")
	expect(src.contains("Rect2(w * 0.385, h * 0.13, w * 0.23, h * 0.74)"), "the pip field this test measures is the one the art uses")
	for p: Vector2 in DeckArt.ten_pips():
		var at := field.position + p * field.size
		var pip := Rect2(at - Vector2(0.075, 0.075 / 1.4), Vector2(0.15, 0.15 / 1.4))
		expect(pip.position.x > 0.02 and pip.end.x < 0.98 and pip.position.y > 0.02 and pip.end.y < 0.98, "a pip of the ten lies inside the card")
		expect(not pip.intersects(zone) and not pip.intersects(Rect2(Vector2.ONE - zone.end, zone.size)), "and clear of both corner indices")
	# Four colours.
	var inks := {}
	for s in 4:
		inks[DeckArt.suit_ink(s, true).to_html()] = true
	expect(inks.size() == 4, "the four-colour deck has four inks")
	expect(DeckArt.suit_ink(0, false) == DeckArt.suit_ink(1, false) and DeckArt.suit_ink(2, false) == DeckArt.suit_ink(3, false), "the plain deck has red and black")
	for s2 in 4:
		expect(Display.ratio(DeckArt.suit_ink(s2, true), Chalk.PAPER) >= 4.5, "four-colour ink %d reads on card stock" % s2)
	# Drawing: the faces and the back go through a real draw call without an error.
	for node in holder.get_children():
		(node as Control).queue_redraw()
	var back: CardView = CardView.new()
	back.setup(0, false)
	back.size = Vector2(84, 118)
	holder.add_child(back)
	await settle(3)
	holder.queue_free()
	# The fanned hand.
	for phone: Vector2i in [Vector2i(375, 667), Vector2i(414, 896)]:
		for large in [false, true]:
			Display.set_large_text(large)
			var main: Node = await launch(phone)
			main.frame.offset_top = 47.0
			main.frame.offset_bottom = -34.0
			main.qa_mode("first")
			await settle()
			var t: Control = main.table
			var safe: Rect2 = main.frame.get_global_rect()
			var hand: Array = Table.sorted_hand(main.bout.hand["hands"][0], int(main.bout.hand["trump_suit"]))
			expect(hand.size() == 5, "a full hand of five")
			var rects: Array = t.index_rects()
			var tag := "%dx%d%s" % [phone.x, phone.y, ", larger text" if large else ""]
			for r: Rect2 in rects:
				expect(safe.grow(0.5).encloses(r), "%s: a corner index lies inside the safe frame (%s)" % [tag, str(r)])
			for i in hand.size() - 1:
				var a: Control = t.cards[int(hand[i])]
				var b: Control = t.cards[int(hand[i + 1])]
				var free: float = b.position.x - a.position.x
				var need: float = a.size.x * zone.end.x
				expect(free >= need, "%s: the next card leaves the index free (%d px free, index %d px wide)" % [tag, int(free), int(need)])
				expect(a.get_index() < b.get_index(), "%s: cards overlap left under right, so the top-left index shows" % tag)
			expect(t.cards[int(hand[0])].size.x >= 80.0, "%s: a card in the hand is 80 px wide or more (%d)" % [tag, int(t.cards[int(hand[0])].size.x)])
			# A lifted card stays inside as well.
			tap_card(main, int(hand[0]))
			await settle()
			for r2: Rect2 in t.index_rects():
				expect(safe.grow(0.5).encloses(r2), "%s: with a card lifted the indices stay inside" % tag)
			await quit_scene(main)
	fresh()

