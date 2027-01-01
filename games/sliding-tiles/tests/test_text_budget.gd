extends "res://tests/base.gd"
## The page speaks little: visible words with no sheet open, in a few states. The first start has at most 24
## words; after a hint, at most 40.


func _count(g: Node, what: String, most: int) -> void:
	await settle(3)
	var texts := PackedStringArray()
	for c in g.page_scroll.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree() and str(c.text).strip_edges() != "":
			texts.append(c.text)
	var words := RegEx.create_from_string("[A-Za-z0-9]+").search_all(" ".join(texts)).size()
	print("  %s: %d words (at most %d): %s" % [what, words, most, " | ".join(texts)])
	expect(words <= most, "%s: %d words, at most %d" % [what, words, most])


func run() -> void:
	clean()
	var g := await open_game()
	await _count(g, "first start", 24)
	g.hint_button.pressed.emit()
	await _count(g, "a hint", 40)
	await close_game(g)
