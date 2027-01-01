extends "res://tests/base.gd"
## The page on phones, tablets and narrow windows: on the first and the largest boards nothing passes the
## edge and keys are at least 44 pt; at 320 x 568 the cells of the tray may be 40 pt, nothing else less than
## 44. The page does not scroll. Languages are split over test_fit.gd, _b and _c by index modulo 3.

const I18n = preload("res://scripts/i18n.gd")
const SIZES := [Vector2i(375, 667), Vector2i(390, 844), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366), Vector2i(360, 640), Vector2i(320, 568)]
const BOARDS := [0, 200, 345, 430, 505]
const NARROW := Vector2i(320, 568)
const MIN_PT := 44.0
const MIN_CELL := 40.0
const PARTS := 3
const LANGUAGE_SIZES := [Vector2i(375, 667), Vector2i(414, 896)]

var part := 0  # which third of the languages this file checks


func run() -> void:
	var g := await open_game()
	if part == 0:
		await _sizes(g)
	await _languages(g)
	Display.set_large_text(false)
	await close_game(g)


func _sizes(g: Node) -> void:
	for size in SIZES:
		root.size = size
		for index in BOARDS:
			g.open_board(index)
			await settle(5)
			_check_layout(g, "%s, board %d" % [size, index], size == NARROW)


func _check_layout(g: Node, tag: String, narrow: bool) -> void:
	var view := Rect2(Vector2.ZERO, root.get_visible_rect().size).grow(0.5)
	expect(g._margin.get_combined_minimum_size().y <= g.page_scroll.size.y + 0.5,
		"%s: no scrolling (%d of %d)" % [tag, g._margin.get_combined_minimum_size().y, g.page_scroll.size.y])
	for b in g.page_scroll.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree():
			continue
		var r: Rect2 = b.get_global_rect()
		expect(view.encloses(r), "%s: %s is on the screen" % [tag, b.name])
		var least := MIN_PT
		if narrow and g.board.places.has(b):
			least = MIN_CELL
		expect(r.size.x >= least - 0.1 and r.size.y >= least - 0.1, "%s: %s is at least %d (%s)" % [tag, b.name, int(least), r.size])


func _languages(g: Node) -> void:
	var codes: Array = []
	for i in I18n.LANGS.size():
		if i % PARTS == part:
			codes.append(I18n.LANGS[i][0])
	for code in codes:
		g.set_language(code)
		for large in [false, true]:
			Display.set_large_text(large)
			for size in LANGUAGE_SIZES:
				root.size = size
				g.relocalize()
				g.open_board(505)
				Display.apply(g)
				await settle(5)
				var tag := "%s %dx%d%s" % [code, size.x, size.y, " large" if large else ""]
				var over: float = g._margin.get_combined_minimum_size().y - g.page_scroll.size.y
				expect(over <= 0.5, "%s: the page does not scroll (%.0f too tall)" % [tag, over])
				if not large:
					expect(g.count_label.get_line_count() == 1, "%s: the count is on one line" % tag)
