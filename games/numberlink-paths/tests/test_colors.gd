extends "res://tests/base.gd"
## Contrast of everything drawn, and movement that comes to rest.
const P = preload("res://scripts/palette.gd")


func run() -> void:
	for pair in [["MUTED", P.MUTED, P.PAGE, 4.5], ["TEXT", P.TEXT, P.PAGE, 7.0], ["TEXT on keys", P.TEXT, P.CARD, 7.0],
			["white on the filled key", P.ON_LEAD, P.LEAD, 4.5], ["outline of keys", P.EDGE, P.PAGE, 3.0], ["cross", P.WARN, P.CARD, 4.5]]:
		var r := Display.ratio(pair[1], pair[2])
		expect(r >= pair[3], "%s: %.1f, at least %.1f" % [pair[0], r, pair[3]])
	for i in P.LINES.size():
		expect(Display.ratio(P.ON_LEAD, P.LINES[i]) >= 4.5, "a white number on line %d (%.1f)" % [i + 1, Display.ratio(P.ON_LEAD, P.LINES[i])])
		expect(Display.ratio(P.LINES[i], P.STREET) >= 3.0, "line %d on the street (%.1f)" % [i + 1, Display.ratio(P.LINES[i], P.STREET)])
	var g := await open_game()
	expect(g.town.is_processing(), "the pointer of the first board moves")
	g.sheets.open_menu()
	await settle(2)
	expect(not g.town.is_processing(), "but not under a sheet")
	g.sheets.close_all()
	g.set_reduced_motion(true)
	await settle(3)
	expect(not g.town.is_processing(), "with Reduce motion it stands still")
	solve_by_strokes(g)
	await settle(2)
	expect(g.is_solved() and not g.town.is_processing(), "and no tram runs")
	g.set_reduced_motion(false)
	solve_by_strokes(g)
	await settle(2)
	expect(g.town.is_processing(), "otherwise they all run")
	await create_timer(g.town.PARADE_S + 0.6).timeout
	expect(not g.town.is_processing(), "and come to rest")
	await close_game(g)
