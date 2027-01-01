extends Button
## A square button with a drawing: the hint (a lamp), take back (an arrow), the aim a little to the left or right, or the score.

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
		"left", "right":  # the line swings a little to one side
			var s := -1.0 if what == "left" else 1.0
			var foot := c + Vector2(0, 14)
			ci.draw_dashed_line(foot, foot + Vector2(0, -27), Color(tint, 0.55), 2.0, 4.0, true, true)
			ci.draw_line(foot, foot + Vector2(11.0 * s, -23), tint, 2.5, true)
			ci.draw_circle(foot, 3.5, tint, true, -1.0, true)
			var tip := foot + Vector2(15.0 * s, -31.0 + 4.0)
			ci.draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-9.0 * s, 1.0), tip + Vector2(-1.0 * s, 9.0)]), tint)
		"score":  # a cup for the best of the cafe
			ci.draw_line(c + Vector2(-9, -10), c + Vector2(9, -10), tint, 2.5, true)
			ci.draw_arc(c + Vector2(0, -10), 9.0, 0.0, PI, 20, tint, 2.5, true)
			for s in [-1.0, 1.0]:
				ci.draw_arc(c + Vector2(9.5 * s, -6), 4.0, -PI / 2.0 if s > 0 else PI / 2.0, PI / 2.0 if s > 0 else PI * 1.5, 12, tint, 2.0, true)
			ci.draw_line(c + Vector2(0, -1), c + Vector2(0, 8), tint, 2.5, true)
			ci.draw_line(c + Vector2(-7, 10), c + Vector2(7, 10), tint, 3.0, true)
