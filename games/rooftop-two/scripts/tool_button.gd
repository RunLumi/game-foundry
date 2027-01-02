extends Button
## A square button with a drawing: the hint (a lamp), what can be played (a fan of cards), take back (an arrow) or the score.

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
		"back":  # an arrow that turns round
			ci.draw_arc(c + Vector2(1, 2), 9.0, -PI * 0.75, PI * 0.6, 28, tint, 2.5, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -6), c + Vector2(-2, -10), c + Vector2(-4, 1)]), tint)
		"ways":  # three cards in a fan, the middle one picked
			for k in [0, 2, 1]:
				ci.draw_set_transform(c + Vector2(0, 11), (k - 1) * 0.5)
				var r := Rect2(-5.5, -25.0 if k == 1 else -21.0, 11, 17)
				ci.draw_rect(r, lit if k == 1 else Color(lit, 0.25) if is_on else Color(tint, 0.0))
				ci.draw_rect(r, tint, false, 2.2)
			ci.draw_set_transform(Vector2.ZERO)
		"score":  # a pencil line for each of four, one ahead
			for k in 4:
				var y := -9.0 + k * 6.0
				ci.draw_line(c + Vector2(-12, y), c + Vector2([2, 12, -3, 6][k], y), tint, 3.0, true)
