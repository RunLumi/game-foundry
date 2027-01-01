extends Button
## A button with a drawn sign instead of a word. `kind`: back (one step back), fingerpost (the hint), bare
## (start again), list (the menu), shut (close a page). paint() draws the same signs
## on the help page.

var kind := ""
var ink := Color.BLACK
var faint := Color.GRAY
var on := false  # the hint is showing
var glow := Color.YELLOW


func _draw() -> void:
	paint(self, kind, size / 2.0, minf(size.x, size.y) / 52.0, faint if disabled else ink, on and not disabled, glow)


static func paint(item: CanvasItem, what: String, c: Vector2, u: float, col: Color, lit: bool = false, halo: Color = Color.YELLOW) -> void:
	var w := 3.2 * u
	match what:
		"back":  # a lane that goes out, turns and comes back, with an arrowhead
			item.draw_line(c + Vector2(-8, -6) * u, c + Vector2(5, -6) * u, col, w, true)
			item.draw_arc(c + Vector2(5, 1) * u, 7.0 * u, -PI * 0.5, PI * 0.5, 14, col, w, true)
			item.draw_line(c + Vector2(5, 8) * u, c + Vector2(-12, 8) * u, col, w, true)
			item.draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -6) * u, c + Vector2(-7, -13) * u, c + Vector2(-7, 1) * u]), col)
		"bare":  # round again to the beginning: a ring with a gap and an arrowhead
			item.draw_arc(c, 11.0 * u, deg_to_rad(-50.0), deg_to_rad(230.0), 28, col, w, true)
			var tip := c + Vector2.from_angle(deg_to_rad(-50.0)) * 11.0 * u
			item.draw_colored_polygon(PackedVector2Array([tip + Vector2(-8, -5) * u, tip + Vector2(4, -7) * u, tip + Vector2(1, 6) * u]), col)
		"fingerpost":
			if lit:
				item.draw_circle(c, 20.0 * u, Color(halo.r, halo.g, halo.b, 0.35), true, -1.0, true)
			item.draw_rect(Rect2(c + Vector2(-2, -14) * u, Vector2(4, 29) * u), col)
			item.draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -13) * u, c + Vector2(10, -13) * u, c + Vector2(16, -8) * u, c + Vector2(10, -3) * u, c + Vector2(-2, -3) * u]), col)
			item.draw_colored_polygon(PackedVector2Array([c + Vector2(2, 0) * u, c + Vector2(-10, 0) * u, c + Vector2(-15, 4) * u, c + Vector2(-10, 8) * u, c + Vector2(2, 8) * u]), col)
		"list":
			for k in 3:
				item.draw_circle(c + Vector2(-11, -8 + k * 8) * u, 2.2 * u, col, true, -1.0, true)
				item.draw_rect(Rect2(c + Vector2(-6, -9.5 + k * 8) * u, Vector2(18, 3) * u), col)
		"shut":
			item.draw_line(c + Vector2(-8, -8) * u, c + Vector2(8, 8) * u, col, w, true)
			item.draw_line(c + Vector2(8, -8) * u, c + Vector2(-8, 8) * u, col, w, true)
