extends Button
## A button with a drawn sign instead of a word. `kind`: back (one step back), fingerpost (the hint), bare
## (start again), fold (all field maps), book (settings), shut (close a page). paint() draws the same signs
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
		"fold":  # a map folded in three, with a road across it
			var top := [Vector2(-15, -8), Vector2(-5, -12), Vector2(5, -8), Vector2(15, -12)]
			var rim := PackedVector2Array()
			for k in 4:
				rim.append(c + top[k] * u)
			for k in 4:
				rim.append(c + (top[3 - k] + Vector2(0, 20)) * u)
			rim.append(rim[0])
			item.draw_polyline(rim, col, 2.4 * u, true)
			for k in [1, 2]:
				item.draw_line(c + top[k] * u, c + (top[k] + Vector2(0, 20)) * u, col, 1.6 * u, true)
			item.draw_polyline(PackedVector2Array([c + Vector2(-11, 7) * u, c + Vector2(-4, -1) * u, c + Vector2(4, 4) * u, c + Vector2(11, -4) * u]), col, 2.8 * u, true)
		"book":  # the clerk's ledger: ruled lines, two of them ticked
			item.draw_rect(Rect2(c + Vector2(-13, -14) * u, Vector2(26, 28) * u), col, false, 2.4 * u)
			for k in 3:
				var y := -7.0 + 7.0 * k
				item.draw_line(c + Vector2(-1, y) * u, c + Vector2(9, y) * u, col, 2.0 * u, true)
				item.draw_rect(Rect2(c + Vector2(-9, y - 2.0) * u, Vector2(4, 4) * u), col, k != 1, -1.0 if k != 1 else 1.4 * u)
		"shut":
			item.draw_line(c + Vector2(-8, -8) * u, c + Vector2(8, 8) * u, col, w, true)
			item.draw_line(c + Vector2(8, -8) * u, c + Vector2(-8, 8) * u, col, w, true)
