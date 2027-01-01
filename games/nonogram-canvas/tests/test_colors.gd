extends "res://tests/base.gd"
## Contrast of everything drawn on the canvas and the keys, and movement that stops under a sheet.
const P = preload("res://scripts/palette.gd")


func run() -> void:
	for pair in [["text on the wall", P.ON_WALL, P.WALL, 7.0], ["signs on keys", P.ON_WALL, P.KEY, 7.0], ["outline of keys", P.KEY_EDGE, P.WALL, 3.0],
			["white on the filled key", P.ON_LEAD, P.LEAD, 4.5], ["numbers", P.INK, P.CANVAS, 7.0], ["numbers that are ticked off", P.TICKED, P.CANVAS, 4.5],
			["numbers on the band", P.INK, P.BAND, 7.0], ["ticked numbers on the band", P.TICKED, P.BAND, 3.9], ["paint on the canvas", P.DAB, P.CANVAS, 4.5],
			["notes", P.NOTE, P.CANVAS, 4.5], ["hint", P.POINT, P.CANVAS, 4.5], ["ruled lines", P.RULE, P.CANVAS, 3.0], ["text on paper", P.INK, P.PAPER, 7.0],
			["headings on paper", P.MUTED, P.PAPER, 4.5], ["outline on paper", P.EDGE, P.PAPER, 3.0], ["chosen tool", P.INK, P.PAPER, 7.0]]:
		var r := Display.ratio(pair[1], pair[2])
		expect(r >= pair[3], "%s: %.1f, at least %.1f" % [pair[0], r, pair[3]])
	var g := await open_game()
	expect(g.easel.is_processing(), "the pointer of the first board moves")
	g.set_reduced_motion(true)
	await settle(3)
	expect(not g.easel.is_processing(), "with Reduce motion it stands still")
	g.set_reduced_motion(false)
	stroke(g, 5, 9)
	await settle(3)
	expect(not g.easel.is_processing(), "after the first stroke it is gone")
	await close_game(g)
