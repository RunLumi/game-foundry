extends Button
## A square button with a drawing: the hint (a small lamp) or the log book.

var kind := ""
var ink := Color.BLACK
var glow := Color.YELLOW
var on := false


func _draw() -> void:
	draw_kind(self, kind, size / 2.0, Color(ink, 0.35) if disabled else ink, glow, on)


static func draw_kind(ci: CanvasItem, what: String, c: Vector2, tint: Color, lit: Color, is_on: bool) -> void:
	match what:
		"hint":
			ci.draw_circle(c + Vector2(0, -3), 9.0, lit if is_on else Color(lit, 0.45), true, -1.0, true)
			ci.draw_arc(c + Vector2(0, -3), 9.0, 0, TAU, 32, tint, 2.5, true)
			for y in [9, 13]:
				ci.draw_line(c + Vector2(-4, y), c + Vector2(4, y), tint, 2.5, true)
		"log":  # an open book
			for side in [-1.0, 1.0]:
				ci.draw_polyline(PackedVector2Array([c + Vector2(0, -7), c + Vector2(side * 13, -10), c + Vector2(side * 13, 8), c + Vector2(0, 11), c + Vector2(0, -7)]), tint, 2.5, true)
				for y in [-3, 2]:
					ci.draw_line(c + Vector2(side * 4, y), c + Vector2(side * 9, y - 1), tint, 2.0, true)
