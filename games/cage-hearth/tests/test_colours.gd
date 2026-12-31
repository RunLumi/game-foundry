extends "res://tests/base.gd"
## Contrast of everything drawn by hand: numbers, clues, notes and warnings on every clay and glaze.
const P = preload("res://scripts/palette.gd")


func run() -> void:
	for ground in P.GLAZES + P.CLAY + [P.CHOSEN, P.PAGE, P.PAGE_ALT]:
		expect(Display.ratio(P.INK, ground) >= 7.0, "ink on %s: %.1f" % [ground.to_html(false), Display.ratio(P.INK, ground)])
		expect(Display.ratio(P.WARN, ground) >= 3.0, "a warning on %s: %.1f" % [ground.to_html(false), Display.ratio(P.WARN, ground)])
	for ground in P.CLAY + [P.CHOSEN, P.PAGE, P.PAGE_ALT]:
		expect(Display.ratio(P.MUTED, ground) >= 4.5, "notes on %s: %.1f" % [ground.to_html(false), Display.ratio(P.MUTED, ground)])
		expect(Display.ratio(P.WARN, ground) >= 4.5, "a warning on clay %s: %.1f" % [ground.to_html(false), Display.ratio(P.WARN, ground)])
	expect(Display.ratio(P.ON_EMBER, P.EMBER) >= 4.5 and Display.ratio(P.EMBER, P.PAGE) >= 4.5, "the ember key and title")
	for ground in P.CLAY + P.GLAZES:
		expect(Display.ratio(P.GROUT, ground) >= 3.0, "grout beside %s" % ground.to_html(false))
	# cages that touch never share a glaze
	var g := await open_game()
	for index in range(0, Boards.COUNT, 9):
		g.kiln.open(Boards.make(index), Boards.solution(index), [])
		var n := int(g.kiln.level["size"])
		for cell in n * n:
			for other in g.kiln._around(cell, n):
				if other >= 0 and g.kiln.cage_at(other) != g.kiln.cage_at(cell):
					expect(g.kiln._glaze[g.kiln.cage_at(other)] != g.kiln._glaze[g.kiln.cage_at(cell)], "board %d: neighbors differ" % index)
	await close_game(g)
