extends "res://tests/base.gd"
## The page speaks little: visible words with no sheet open, in seven states.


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
	var g := await open_game()
	await _count(g, "first start", 16)
	solve_by_strokes(g)
	await _count(g, "solved", 10)
	g.open_board(200)
	await _count(g, "a new board", 4)
	stroke(g, 0, 3)
	await _count(g, "in play", 9)
	g._hint()
	await _count(g, "a hint or a mistake", 18)
	g._restart()
	g._hint()
	await _count(g, "a hint", 18)
	g.open_tile(Daily.today())
	await _count(g, "today's tile", 8)
	await close_game(g)
