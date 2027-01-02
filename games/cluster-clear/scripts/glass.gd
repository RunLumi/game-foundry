extends RefCounted
## Draws one piece of sea glass: a worn, uneven pebble in the kind's colour with the kind's
## mark pressed into it. Everything is drawn by the game; there are no pictures of pieces.

const P = preload("res://scripts/palette.gd")

## The mark of each kind, in the order of palette.GLASS.
enum { RING, TRIANGLE, SQUARE, CROSS, BARS }

const CORNERS := 11


## The outline of a pebble of radius `r`, uneven in a way fixed by `variant`.
static func outline(center: Vector2, r: float, variant: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in CORNERS:
		var wobble := 0.9 + 0.1 * sin(float(variant) * 1.7 + float(i) * 2.9) + 0.04 * sin(float(variant + i) * 4.3)
		var angle := TAU * float(i) / float(CORNERS) + 0.35 * sin(float(variant))
		points.append(center + Vector2(cos(angle), sin(angle)) * r * wobble)
	# Soften the corners: two passes of corner cutting.
	for _pass in 2:
		var soft := PackedVector2Array()
		for i in points.size():
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			soft.append(a.lerp(b, 0.25))
			soft.append(a.lerp(b, 0.75))
		points = soft
	return points


static func draw_piece(canvas: CanvasItem, center: Vector2, r: float, kind: int, variant: int) -> void:
	var color := P.GLASS[clampi(kind, 0, P.GLASS.size() - 1)]
	var shape := outline(center, r, variant)
	canvas.draw_colored_polygon(shape, color.darkened(0.25))
	canvas.draw_colored_polygon(outline(center + Vector2(-r * 0.05, -r * 0.07), r * 0.9, variant), color)
	# The frosted shine, upper left.
	canvas.draw_colored_polygon(outline(center + Vector2(-r * 0.32, -r * 0.36), r * 0.28, variant + 3),
		Color(1, 1, 1, 0.38))
	draw_mark(canvas, center, r * 0.46, kind)


## The mark alone, `s` from its middle to its edge.
static func draw_mark(canvas: CanvasItem, c: Vector2, s: float, kind: int) -> void:
	var w := maxf(2.0, s * 0.34)
	match kind:
		RING:
			canvas.draw_arc(c, s * 0.78, 0.0, TAU, 28, P.PIECE_INK, w, true)
		TRIANGLE:
			var a := c + Vector2(0, -s * 0.9)
			var b := c + Vector2(s * 0.9, s * 0.66)
			var d := c + Vector2(-s * 0.9, s * 0.66)
			canvas.draw_colored_polygon(PackedVector2Array([a, b, d]), P.PIECE_INK)
		SQUARE:
			canvas.draw_rect(Rect2(c - Vector2(s, s) * 0.68, Vector2(s, s) * 1.36), P.PIECE_INK)
		CROSS:
			canvas.draw_line(c + Vector2(-s * 0.9, 0), c + Vector2(s * 0.9, 0), P.PIECE_INK, w * 1.15)
			canvas.draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 0.9), P.PIECE_INK, w * 1.15)
		_:
			for dy in [-0.42, 0.42]:
				canvas.draw_line(c + Vector2(-s * 0.85, s * dy), c + Vector2(s * 0.85, s * dy), P.PIECE_INK, w)
