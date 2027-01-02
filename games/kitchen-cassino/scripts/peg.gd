extends RefCounted
## The wooden clothes peg that holds a build: this game's one object. Yours stands upright,
## the computer's hangs upside down. The build's number is burnt into the wood.

const Tokens = preload("res://scripts/theme.gd")
const Paint = preload("res://scripts/paint.gd")
const Words = preload("res://scripts/words.gd")

const EDGE := Color("#8C5F2C")
const LIGHT := Color("#EBC78E")


static func draw(ci: CanvasItem, rect: Rect2, upright: bool, value: int = 0, shadow: bool = true) -> void:
	var w := rect.size.x
	var h := rect.size.y
	var at := func(x: float, y: float) -> Vector2:
		return rect.position + Vector2(x * w, (y if upright else 1.0 - y) * h)
	var body := PackedVector2Array()
	for p in [[0.24, 0.0], [0.76, 0.0], [0.86, 0.05], [0.86, 0.55], [0.75, 0.62], [0.86, 0.74], [0.74, 1.0],
			[0.26, 1.0], [0.14, 0.74], [0.25, 0.62], [0.14, 0.55], [0.14, 0.05]]:
		body.append(at.call(p[0], p[1]))
	if shadow:
		var under := body.duplicate()
		for i in under.size():
			under[i] += Vector2(2, 3)
		ci.draw_colored_polygon(under, Color(0, 0, 0, 0.28))
	Paint.fill(ci, body, Tokens.BEECH)
	ci.draw_polyline(PackedVector2Array([at.call(0.26, 0.04), at.call(0.24, 0.3), at.call(0.25, 0.52)]), LIGHT, 2.0, true)
	ci.draw_polyline(PackedVector2Array([at.call(0.7, 0.05), at.call(0.66, 0.24), at.call(0.72, 0.5)]), Color(EDGE, 0.5), 1.0, true)
	ci.draw_polyline(PackedVector2Array([at.call(0.38, 0.8), at.call(0.34, 0.96)]), Color(EDGE, 0.5), 1.0, true)
	Paint.outline(ci, body, EDGE, 1.2)
	# The jaws, seen edge on.
	ci.draw_line(at.call(0.5, 0.74), at.call(0.5, 1.0), EDGE, 1.6, true)
	# The spring: three turns of wire round the waist.
	for i in 3:
		var y := 0.585 + i * 0.045
		ci.draw_line(at.call(0.05, y), at.call(0.95, y + 0.028), Color("#5D656B"), 3.2, true)
		ci.draw_line(at.call(0.08, y - 0.004), at.call(0.92, y + 0.022), Color("#C7CDD1"), 1.2, true)
	if value > 0:
		var font := Tokens.title_font()
		var size := int(clampf(w * 0.62, 17.0, 30.0))
		var c: Vector2 = at.call(0.5, 0.31)
		Paint.text_centred(ci, font, c + Vector2(0.6, 0.8), Words.num(value), size, LIGHT)
		Paint.text_centred(ci, font, c, Words.num(value), size, Tokens.BURNT)
