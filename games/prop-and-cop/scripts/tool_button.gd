extends Button
## A square button with a drawing: the hint (a small lamp), take back (an arrow), the last trick (four cards) or the score.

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
		"last":  # four cards in a row, the third one higher
			for k in 4:
				var r := Rect2(c + Vector2(-15.0 + k * 7.6, -6.0 - (4.0 if k == 2 else 0.0)), Vector2(6.4, 12))
				ci.draw_rect(r, lit if is_on or k == 2 else Color(lit, 0.0))
				ci.draw_rect(r, tint, false, 2.0)
		"score":  # a pencil line for each of four, one ahead
			for k in 4:
				var y := -9.0 + k * 6.0
				ci.draw_line(c + Vector2(-12, y), c + Vector2([2, 12, -3, 6][k], y), tint, 3.0, true)
