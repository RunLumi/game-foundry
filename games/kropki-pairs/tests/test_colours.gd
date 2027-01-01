extends "res://tests/base.gd"
## Contrast of everything drawn by hand, measured on the pictures of the beads themselves.
const P = preload("res://scripts/palette.gd")
const Amber = preload("res://scripts/amber.gd")


## The ink against every point of the middle of a bead, where the number stands.
func _worst(texture: Texture2D) -> float:
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var side := image.get_width()
	var worst := 99.0
	for y in range(int(side * 0.3), int(side * 0.72), 4):
		for x in range(int(side * 0.34), int(side * 0.66), 4):
			worst = minf(worst, Display.ratio(P.DIGIT, image.get_pixel(x, y)))
	return worst


func run() -> void:
	for texture in Amber.CLOUDY + Amber.CLEAR:
		expect(_worst(texture) >= 7.0, "a number on %s: %.1f" % [texture.resource_path.get_file(), _worst(texture)])
	for ground in [P.PAGE, P.PAGE_ALT]:
		expect(Display.ratio(P.INK, ground) >= 7.0 and Display.ratio(P.MUTED, ground) >= 4.5 and Display.ratio(P.ACCENT, ground) >= 4.5, "text on %s" % ground.to_html(false))
		expect(Display.ratio(P.EDGE, ground) >= 3.0, "edges of keys on %s: %.1f" % [ground.to_html(false), Display.ratio(P.EDGE, ground)])
	expect(Display.ratio(P.ON_ACCENT, P.ACCENT) >= 7.0, "the Next key")
	for ground in [P.TRAY, P.ROW]:
		for mark in [P.GOLD, P.RING, P.SILVER, P.MISSING]:
			expect(Display.ratio(mark, ground) >= 3.0, "%s on %s: %.1f" % [mark.to_html(false), ground.to_html(false), Display.ratio(mark, ground)])
	expect(Display.ratio(P.TRAY, P.PAGE) >= 3.0, "the tray on the page")
