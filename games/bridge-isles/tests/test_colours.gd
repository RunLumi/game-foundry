extends "res://tests/base.gd"
## Contrast of the palette, by the WCAG formula: the text on every surface, the dots and the
## bridges on the water, and the finished and open islands apart by lightness.
const P = preload("res://scripts/palette.gd")


func _lum(c: Color) -> float:
	var parts := [c.r, c.g, c.b]
	for i in 3:
		var v: float = parts[i]
		parts[i] = v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
	return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]


func _ratio(a: Color, b: Color) -> float:
	var hi := maxf(_lum(a), _lum(b))
	var lo := minf(_lum(a), _lum(b))
	return (hi + 0.05) / (lo + 0.05)


func _want(name: String, text: Color, on: Color, least: float) -> void:
	var r := _ratio(text, on)
	expect(r >= least, "%s: %.2f, at least %.1f" % [name, r, least])


func run() -> void:
	_want("CREAM on PAGE", P.CREAM, P.PAGE, 4.5)
	_want("CREAM on PAGE_ALT", P.CREAM, P.PAGE_ALT, 4.5)
	_want("CREAM on GRASS (finished islands)", P.CREAM, P.GRASS, 4.5)
	_want("MUTED on PAGE", P.MUTED, P.PAGE, 4.5)
	_want("INK on GOLD", P.INK, P.GOLD, 4.5)
	_want("INK on SAND", P.INK, P.SAND, 4.5)
	_want("MUTED dots on PAGE", P.MUTED, P.PAGE, 3.0)
	_want("WOOD on PAGE", P.WOOD, P.PAGE, 3.0)
	_want("SAND against PAGE", P.SAND, P.PAGE, 3.0)
	_want("SAND (open) against GRASS (finished)", P.SAND, P.GRASS, 3.0)
	_want("WOOD_DARK on WOOD (planks)", P.WOOD_DARK, P.WOOD, 3.0)
	_want("WARN ring (too many bridges) on PAGE", P.WARN, P.PAGE, 3.0)
	_want("CREAM hint ring on SHOAL", P.CREAM, P.SHOAL, 3.0)
	_want("CREAM ring on its INK edge", P.CREAM, P.INK, 3.0)
	_want("EDGE (key outlines) on PAGE", P.EDGE, P.PAGE, 3.0)
	expect(absf(_ratio(P.CREAM, P.PAGE) - Display.ratio(P.CREAM, P.PAGE)) < 0.05, "the formula agrees with the game's own ratio")
