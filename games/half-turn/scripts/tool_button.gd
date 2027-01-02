extends Button
## A round button with a drawing: the hint, undo, a bare board, or all boards.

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
		"clear":  # a bare board
			ci.draw_rect(Rect2(c + Vector2(-12, -12), Vector2(24, 24)), tint, false, 2.8)
			for p in [Vector2(-6, -6), Vector2(6, -6), Vector2(-6, 6), Vector2(6, 6)]:
				ci.draw_circle(c + p, 1.8, Color(tint, tint.a * 0.7), true, -1.0, true)
		"boards":  # sheets of paper, one behind the other
			ci.draw_rect(Rect2(c + Vector2(-7, -13), Vector2(20, 20)), tint, false, 2.4)
			ci.draw_rect(Rect2(c + Vector2(-13, -7), Vector2(20, 20)), Color(lit, tint.a))
			ci.draw_rect(Rect2(c + Vector2(-13, -7), Vector2(20, 20)), tint, false, 2.8)
