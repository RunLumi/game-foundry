extends Button
## A round button with a drawing: the hint, undo, start over, or all rooms.

const Art = preload("res://scripts/art.gd")

var kind := ""
var ink := Color.BLACK
var glow := Color.YELLOW
var on := false


func _draw() -> void:
	draw_kind(self, kind, size / 2.0, Color(ink, 0.38) if disabled else ink, glow, on)


static func draw_kind(ci: CanvasItem, what: String, c: Vector2, tint: Color, lit: Color, is_on: bool) -> void:
	match what:
		"hint":  # a lamp
			ci.draw_circle(c + Vector2(0, -3), 9.0, lit if is_on else Color(lit, 0.5), true, -1.0, true)
			ci.draw_arc(c + Vector2(0, -3), 9.0, 0, TAU, 32, tint, 2.5, true)
			for y in [9, 13]:
				ci.draw_line(c + Vector2(-4, y), c + Vector2(4, y), tint, 2.5, true)
		"undo":
			ci.draw_arc(c + Vector2(1, 2), 9.0, -PI * 0.86, PI * 0.5, 24, tint, 2.8, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -1), c + Vector2(-3, -4), c + Vector2(-8, 6)]), tint)
		"clear":  # a broom
			ci.draw_line(c + Vector2(10, -13), c + Vector2(0, 0), tint, 3.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-3, -5), c + Vector2(6, 3), c + Vector2(1, 14), c + Vector2(-13, 2)]), tint)
			for k in [0.33, 0.66]:
				ci.draw_line(c + Vector2(-13, 2).lerp(Vector2(1, 14), k), c + Vector2(-2, -1).lerp(Vector2(3, 3), k), Color(lit, tint.a), 1.6, true)
		"rooms":  # a house
			ci.draw_polyline(PackedVector2Array([c + Vector2(-13, 0), c + Vector2(0, -12), c + Vector2(13, 0)]), tint, 2.8, true)
			ci.draw_polyline(PackedVector2Array([c + Vector2(-9, -2), c + Vector2(-9, 12), c + Vector2(9, 12), c + Vector2(9, -2)]), tint, 2.8, true)
			ci.draw_rect(Rect2(c + Vector2(-3.5, 1), Vector2(7, 7)), Color(lit, tint.a))
