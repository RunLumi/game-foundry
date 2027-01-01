extends Button
## A round button with a drawn sign instead of a word. `kind`: undo, hint, again, menu, close.

var kind := ""
var ink := Color.WHITE
var faint := Color.GRAY
var on := false
var glow := Color.YELLOW


func _draw() -> void:
	var c := size / 2.0
	var col := faint if disabled else ink
	var u := minf(size.x, size.y) / 52.0
	match kind:
		"undo":
			draw_arc(c + Vector2(1, 2) * u, 10.0 * u, deg_to_rad(-200), deg_to_rad(70), 24, col, 3.0 * u, true)
			var tip := c + Vector2(1, 2) * u + Vector2.from_angle(deg_to_rad(-200)) * 10.0 * u
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-7, -1) * u, tip + Vector2(5, -6) * u, tip + Vector2(3, 7) * u]), col)
		"again":  # back to the beginning: a bar and two arrowheads
			draw_rect(Rect2(c + Vector2(-13, -9) * u, Vector2(3.5, 18) * u), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, 0) * u, c + Vector2(2, -9) * u, c + Vector2(2, 9) * u]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(3, 0) * u, c + Vector2(13, -9) * u, c + Vector2(13, 9) * u]), col)
		"hint":  # a street lantern
			if on and not disabled:
				draw_circle(c + Vector2(0, -2) * u, 15.0 * u, Color(glow.r, glow.g, glow.b, 0.45))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-8, -8) * u, c + Vector2(8, -8) * u, c + Vector2(5, 6) * u, c + Vector2(-5, 6) * u]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5.5, -6) * u, c + Vector2(5.5, -6) * u, c + Vector2(3.3, 4) * u, c + Vector2(-3.3, 4) * u]), glow if not disabled else get_theme_stylebox("disabled").get("bg_color"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -8) * u, c + Vector2(0, -15) * u, c + Vector2(10, -8) * u]), col)
			draw_rect(Rect2(c + Vector2(-1.5, 6) * u, Vector2(3, 9) * u), col)
			draw_rect(Rect2(c + Vector2(-6, 14) * u, Vector2(12, 3) * u), col)
		"menu":
			for k in 3:
				draw_rect(Rect2(c + Vector2(-10, -8 + k * 7) * u, Vector2(20, 3) * u), col)
		"close":
			draw_line(c + Vector2(-8, -8) * u, c + Vector2(8, 8) * u, col, 3.0 * u, true)
			draw_line(c + Vector2(8, -8) * u, c + Vector2(-8, 8) * u, col, 3.0 * u, true)
