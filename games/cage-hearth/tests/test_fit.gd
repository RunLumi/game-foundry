extends "res://tests/base.gd"
## The page on phones, tablets and narrow windows, first and largest boards: nothing passes the
## edge, squares and keys are at least 44, and the page does not scroll in normal text.
const I18n = preload("res://scripts/i18n.gd")


func run() -> void:
	var g := await open_game()
	for size in [Vector2i(375, 667), Vector2i(390, 844), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366), Vector2i(360, 640)]:
		root.size = size
		for index in [0, 229, 379, 479]:
			g.open_board(index)
			await settle(5)
			var tag := "%s, board %d" % [size, index]
			var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(0.5)
			expect(g._margin.get_combined_minimum_size().y <= g.page_scroll.size.y + 0.5, "%s: no scrolling (%d of %d)" % [tag, g._margin.get_combined_minimum_size().y, g.page_scroll.size.y])
			for b in g.page_scroll.find_children("*", "Button", true, false):
				if b.is_visible_in_tree():
					var r: Rect2 = b.get_global_rect()
					expect(view.encloses(r), "%s: %s is on the screen" % [tag, b.name])
					expect(r.size.x >= 43.9 and r.size.y >= 43.9, "%s: %s is at least 44 (%s)" % [tag, b.name, r.size])
	# every language on the smallest phone, largest board, normal and Larger text
	for pair in I18n.offered():
		g.set_language(pair[0])
		for large in [false, true]:
			root.size = Vector2i(375, 667)
			Display.set_large_text(large)
			g.relocalize()
			g.open_board(479)
			Display.apply(g)
			await settle(5)
			var over: float = g._margin.get_combined_minimum_size().y - g.page_scroll.size.y
			expect(over <= 0.5, "%s%s: the tools are on the screen (%.0f too low)" % [pair[0], " large" if large else "", over])
	Display.set_large_text(false)
	await close_game(g)
