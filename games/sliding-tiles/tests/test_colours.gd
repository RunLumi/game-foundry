extends "res://tests/base.gd"
## Contrast of the palette (scripts/palette.gd) for text, edges, the brass pin and the numbers cut into the
## tiles, as the WCAG ratios in the spec. Pictures of the planks are sampled when they exist.

const P = preload("res://scripts/palette.gd")
const Pictures = preload("res://scripts/pictures.gd")


func run() -> void:
	for ground in [P.WALL, P.WALL_LOW, P.SHEET]:
		expect(Display.ratio(P.INK, ground) >= 7.0, "INK on %s: %.1f" % [ground.to_html(false), Display.ratio(P.INK, ground)])
	expect(Display.ratio(P.MUTED, P.WALL) >= 4.5, "MUTED on WALL: %.1f" % Display.ratio(P.MUTED, P.WALL))
	for ground in [P.BENCH, P.KEY]:
		expect(Display.ratio(P.ON_BENCH, ground) >= 7.0, "ON_BENCH on %s: %.1f" % [ground.to_html(false), Display.ratio(P.ON_BENCH, ground)])
	expect(Display.ratio(P.INK, P.BRASS) >= 7.0, "INK on BRASS: %.1f" % Display.ratio(P.INK, P.BRASS))
	expect(Display.ratio(P.ACCENT, P.SHEET) >= 4.5, "ACCENT on SHEET: %.1f" % Display.ratio(P.ACCENT, P.SHEET))
	for ground in [P.SHEET, P.WALL]:
		expect(Display.ratio(P.EDGE, ground) >= 3.0, "EDGE on %s: %.1f" % [ground.to_html(false), Display.ratio(P.EDGE, ground)])
	expect(Display.ratio(P.TILE_INK, P.PLAIN) >= 7.0, "TILE_INK on PLAIN: %.1f" % Display.ratio(P.TILE_INK, P.PLAIN))
	expect(Display.ratio(P.BRASS, P.BRASS_DARK) >= 3.0, "BRASS on BRASS_DARK: %.1f" % Display.ratio(P.BRASS, P.BRASS_DARK))
	_planks()


## TILE_INK on the darkest 5 percent of the sampled plank pixels: the contrast at the 5th percentile is at least 4.5.
func _planks() -> void:
	var found := 0
	for i in Pictures.PLANKS:
		var path := "res://assets/pictures/plank_%d.webp" % i
		if not ResourceLoader.exists(path):
			continue
		found += 1
		var image := (load(path) as Texture2D).get_image()
		if image.is_compressed():
			image.decompress()
		var ratios: Array = []
		for y in range(0, image.get_height(), 4):
			for x in range(0, image.get_width(), 4):
				ratios.append(Display.ratio(P.TILE_INK, image.get_pixel(x, y)))
		ratios.sort()
		var fifth: float = ratios[int(ratios.size() * 0.05)]
		expect(fifth >= 4.5, "TILE_INK on plank %d, darkest 5%%: %.1f" % [i, fifth])
	if found == 0:
		print("test_colours: no plank pictures yet, the plank check waits for them")
