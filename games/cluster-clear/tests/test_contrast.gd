extends "res://tests/harness.gd"
## Writing reaches 4.5:1 on what it is written on; pieces, rings and marks reach 3:1 against
## what they lie on; the five kinds do not rely on colour (each has its own mark).

const Glass = preload("res://scripts/glass.gd")


func run() -> void:
	label = "contrast"
	for pair in [
			[P.INK, P.SAND], [P.INK, P.SHEET], [P.INK, P.DRIFT], [P.INK, P.DRIFT.darkened(0.08)],
			[P.INK_SOFT, P.SAND], [P.INK_SOFT, P.SHEET],
			[P.FOAM, P.SEA], [P.FOAM, P.SEA.darkened(0.08)], [P.WARN, P.SAND], [P.WARN, P.SHEET]]:
		var ratio := _ratio(pair[0], pair[1])
		expect(ratio >= 4.5, "writing %s on %s: %.2f" % [pair[0].to_html(false), pair[1].to_html(false), ratio])
	for kind in P.GLASS.size():
		var color: Color = P.GLASS[kind]
		expect(_ratio(color, P.BED) >= 3.0, "kind %d stands out on the slate: %.2f" % [kind, _ratio(color, P.BED)])
		expect(_ratio(P.PIECE_INK, color) >= 4.5, "kind %d's mark: %.2f" % [kind, _ratio(P.PIECE_INK, color)])
	expect(_ratio(P.SUN, P.BED) >= 3.0, "the chosen ring")
	expect(_ratio(P.FOAM, P.BED) >= 3.0, "the alone ring")
	expect(P.GLASS.size() == Rules.KINDS and [Glass.RING, Glass.TRIANGLE, Glass.SQUARE, Glass.CROSS, Glass.BARS] == [0, 1, 2, 3, 4],
		"five kinds, five marks")


func _ratio(a: Color, b: Color) -> float:
	var x := _light(a) + 0.05
	var y := _light(b) + 0.05
	return maxf(x, y) / minf(x, y)


func _light(c: Color) -> float:
	var out := 0.0
	var weights := [0.2126, 0.7152, 0.0722]
	var parts := [c.r, c.g, c.b]
	for i in 3:
		var v: float = parts[i]
		out += weights[i] * (v / 12.92 if v <= 0.04045 else pow((v + 0.055) / 1.055, 2.4))
	return out
