extends "res://tests/base.gd"
## The page speaks little: visible words with no sheet open, in seven states.


func _count(g: Node, what: String, most: int) -> void:
	await settle(3)
	var texts := PackedStringArray()
	for c in g.page_scroll.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree() and str(c.text).strip_edges() != "":
			texts.append(c.text)
	var word := RegEx.create_from_string("[A-Za-z0-9]+")
	var words := word.search_all(" ".join(texts)).size()
	print("  %s: %d words (at most %d): %s" % [what, words, most, " | ".join(texts)])
	expect(words <= most, "%s: %d words, at most %d" % [what, words, most])


func run() -> void:
	var g := await open_game()
	await _count(g, "first start", 22)
	solve_by_taps(g)
	await _count(g, "solved", 16)
	g.open_board(360)
	await _count(g, "a new board", 12)
	Qa.draw(g, g.level["path"].slice(0, 4))
	await _count(g, "in play", 12)
	g._hint()
	await _count(g, "a hint", 30)
	Qa.show(g, "lost360")
	await _count(g, "a dead end", 22)
	g.open_daily()
	await _count(g, "today's board", 14)
	await close_game(g)
