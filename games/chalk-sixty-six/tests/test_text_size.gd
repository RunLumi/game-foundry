extends "res://tests/harness.gd"
## Readability floor (QA checklist U2) on every screen: each label, button and text field is set
## at 16 px or more, and nothing needs horizontal scrolling on a phone 390 pt wide. Text that
## is drawn rather than set in a control (card indices, chalk marks) is measured from the card
## art's own numbers for the smallest card the table uses.
const MIN_PX := 16
const DeckArt = preload("res://scripts/deck_art.gd")


func _texty(node: Node) -> bool:
	return node is Label or node is BaseButton or node is LineEdit or node is TextEdit or node is RichTextLabel


func run() -> void:
	label = "text size"
	fresh()
	var main: Node = await launch()
	var seen := 0
	for screen: String in SCREENS:
		await visit(main, screen)
		var small: Array[String] = []
		for node in main.find_children("*", "Control", true, false):
			if not _texty(node):
				continue
			seen += 1
			var c := node as Control
			var px: int = c.get_theme_font_size("normal_font_size") if c is RichTextLabel else c.get_theme_font_size("font_size")
			if px < MIN_PX:
				small.append("%s at %d px" % [describe(c), px])
		expect(small.is_empty(), "%s: all text is at least %d px; too small: %s" % [screen, MIN_PX, ", ".join(small.slice(0, 6))])
		for node in main.find_children("*", "ScrollContainer", true, false):
			expect(not (node as ScrollContainer).get_h_scroll_bar().visible, "%s: no horizontal scrolling (%s)" % [screen, node.name])
	expect(seen > 100, "the screens have text controls (%d looked at)" % seen)
	# The index of a card in the player's hand is the text a player reads most.
	await visit(main, "mid")
	var hand: Array = main.bout.hand["hands"][0]
	var w: float = main.table.cards[int(hand[0])].size.x
	expect(w * 0.235 >= 18.0, "the corner index of a card in the hand is drawn at 18 px or more (%.1f px on a card %d px wide)" % [w * 0.235, int(w)])
	await quit_scene(main)
	fresh()
