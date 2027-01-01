extends Button
## A button with a drawing: the hint, undo, start over, all gardens, or the menu.

var kind := ""
var ink := Color.BLACK
var glow := Color.YELLOW
var on := false


func _draw() -> void:
	draw_kind(self, kind, size / 2.0 - Vector2(0, 1), Color(ink, 0.55) if disabled else ink, glow, on)


static func draw_kind(ci: CanvasItem, what: String, c: Vector2, tint: Color, lit: Color, is_on: bool) -> void:
	match what:
		"hint":  # a lantern
			ci.draw_arc(c + Vector2(0, -8), 5.0, PI, TAU, 16, tint, 2.4, true)
			ci.draw_rect(Rect2(c + Vector2(-8, -8), Vector2(16, 3.5)), tint)
			ci.draw_rect(Rect2(c + Vector2(-6.5, -4), Vector2(13, 13)), Color(lit, tint.a) if is_on else Color(lit, 0.55 * tint.a))
			for x in [-6.5, 6.5]:
				ci.draw_line(c + Vector2(x, -5), c + Vector2(x, 10), tint, 2.2, true)
			ci.draw_rect(Rect2(c + Vector2(-9, 9), Vector2(18, 4)), tint)
		"undo":  # paw prints would be cute; an arrow back is understood
			ci.draw_arc(c + Vector2(1, 2), 9.0, -PI * 0.86, PI * 0.5, 24, tint, 2.8, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -1), c + Vector2(-3, -4), c + Vector2(-8, 6)]), tint)
		"over":  # all the way round
			ci.draw_arc(c, 10.0, -PI * 0.30, PI * 1.42, 32, tint, 2.8, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-1, -16), c + Vector2(-1, -4), c + Vector2(8, -10)]), tint)
		"menu":
			for y in [-8, 0, 8]:
				ci.draw_line(c + Vector2(-11, y), c + Vector2(11, y), tint, 3.2, true)
		"gardens":  # beds seen from above
			for y in 2:
				for x in 2:
					ci.draw_rect(Rect2(c + Vector2(-12 + x * 13, -12 + y * 13), Vector2(11, 11)), tint, false, 2.4)
			ci.draw_circle(c + Vector2(6.5, 6.5), 3.2, tint, true, -1.0, true)
