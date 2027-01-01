extends Button
## A button with a drawing: papers, menu, hint, rubber, undo, and the sieve that leaves only words that fit.

var kind := ""
var ink := Color.BLACK
var glow := Color.YELLOW
var mark := Color.RED
var ground := Color.WHITE
var on := false
var fresh := false  # something new waits behind it: a red dot


func _draw() -> void:
	draw_kind(self, kind, size / 2.0 - Vector2(0, 1), Color(ink, 0.5) if disabled else ink, glow, on)
	if fresh:
		draw_circle(Vector2(size.x - 9, 9), 7.5, ground, true, -1.0, true)
		draw_circle(Vector2(size.x - 9, 9), 5.5, mark, true, -1.0, true)


static func draw_kind(ci: CanvasItem, what: String, c: Vector2, tint: Color, lit: Color, is_on: bool) -> void:
	match what:
		"papers":  # a folded newspaper
			ci.draw_rect(Rect2(c + Vector2(-13, -10), Vector2(21, 21)), tint, false, 2.4)
			ci.draw_polyline(PackedVector2Array([c + Vector2(8, -4), c + Vector2(13, -4), c + Vector2(13, 11), c + Vector2(6, 11)]), tint, 2.4, true)
			ci.draw_rect(Rect2(c + Vector2(-9, -6), Vector2(13, 5)), tint)
			for y in [3.0, 7.0]:
				ci.draw_line(c + Vector2(-9, y), c + Vector2(4, y), tint, 2.0, true)
		"menu":
			for y in [-8, 0, 8]:
				ci.draw_line(c + Vector2(-11, y), c + Vector2(11, y), tint, 3.2, true)
		"hint":  # a reading lamp
			if is_on:
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-2, -3), c + Vector2(8, -6), c + Vector2(14, 11), c + Vector2(-9, 11)]), Color(lit, tint.a))
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -3), c + Vector2(1, -12), c + Vector2(7, -12), c + Vector2(10, -6)]), tint)
			ci.draw_polyline(PackedVector2Array([c + Vector2(1, -11), c + Vector2(-10, -5), c + Vector2(-5, 10)]), tint, 2.6, true)
			ci.draw_line(c + Vector2(-12, 11), c + Vector2(3, 11), tint, 3.4, true)
		"rubber":
			var p := PackedVector2Array([c + Vector2(-12, 3), c + Vector2(1, -11), c + Vector2(12, -2), c + Vector2(-1, 11), c + Vector2(-12, 3)])
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-12, 3), c + Vector2(-5, -4.5), c + Vector2(6, 4), c + Vector2(-1, 11)]), Color(tint, tint.a * 0.45))
			ci.draw_polyline(p, tint, 2.4, true)
			ci.draw_line(c + Vector2(-5, -4.5), c + Vector2(6, 4), tint, 2.4, true)
		"undo":
			ci.draw_arc(c + Vector2(1, 2), 9.0, -PI * 0.86, PI * 0.5, 24, tint, 2.8, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -1), c + Vector2(-3, -4), c + Vector2(-8, 6)]), tint)
		"fits":  # a funnel
			var f := PackedVector2Array([c + Vector2(-12, -10), c + Vector2(12, -10), c + Vector2(3, 1), c + Vector2(3, 11), c + Vector2(-3, 7), c + Vector2(-3, 1), c + Vector2(-12, -10)])
			if is_on:
				ci.draw_colored_polygon(f.slice(0, 6), tint)
			ci.draw_polyline(f, tint, 2.4, true)
		"back", "on":
			var d := -1.0 if what == "back" else 1.0
			ci.draw_polyline(PackedVector2Array([c + Vector2(-5 * d, -9), c + Vector2(5 * d, 0), c + Vector2(-5 * d, 9)]), tint, 3.4, true)
