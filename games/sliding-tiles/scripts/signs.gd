extends RefCounted
## The signs on the keys and in the lists, drawn with lines so that they stay sharp at any size.

const P = preload("res://scripts/palette.gd")


static func draw(on: CanvasItem, kind: String, c: Vector2, u: float, ink: Color) -> void:
	var w := maxf(2.4, u * 0.2)
	match kind:
		"undo":
			on.draw_arc(c + Vector2(u * 0.05, u * 0.12), u * 0.72, -PI * 0.78, PI * 0.5, 24, ink, w, true)
			var tip := c + Vector2(u * 0.05, u * 0.12) + Vector2.from_angle(-PI * 0.78) * u * 0.72
			_lines(on, [tip + Vector2(0.02, -0.52) * u, tip, tip + Vector2(0.54, -0.02) * u], ink, w)
		"hint":
			on.draw_arc(c - Vector2(0, u * 0.22), u * 0.58, PI * 0.72, PI * 2.28, 24, ink, w, true)
			_lines(on, [c + Vector2(-0.33, 0.25) * u, c + Vector2(-0.27, 0.6) * u, c + Vector2(0.27, 0.6) * u, c + Vector2(0.33, 0.25) * u], ink, w)
			on.draw_line(c + Vector2(-0.16, 0.92) * u, c + Vector2(0.16, 0.92) * u, ink, w, true)
		"numbers":
			_tile(on, c, u, ink, w)
			_lines(on, [c + Vector2(-0.2, -0.24) * u, c + Vector2(0.06, -0.46) * u, c + Vector2(0.06, 0.48) * u], ink, w)
		"picture":
			_tile(on, c, u, ink, w)
			on.draw_circle(c + Vector2(0.36, -0.36) * u, u * 0.15, ink, true, -1.0, true)
			_lines(on, [c + Vector2(-0.82, 0.56) * u, c + Vector2(-0.24, -0.16) * u, c + Vector2(0.18, 0.4) * u, c + Vector2(0.4, 0.14) * u, c + Vector2(0.82, 0.58) * u], ink, w * 0.9)
		"both":
			_tile(on, c, u, ink, w)
			_lines(on, [c + Vector2(-0.5, -0.38) * u, c + Vector2(-0.32, -0.52) * u, c + Vector2(-0.32, 0.06) * u], ink, w * 0.85)
			_lines(on, [c + Vector2(-0.5, 0.58) * u, c + Vector2(0.14, -0.06) * u, c + Vector2(0.72, 0.58) * u], ink, w * 0.9)
		"boards":
			for i in 4:
				var at := c + Vector2(-0.44 if i % 2 == 0 else 0.44, -0.44 if i < 2 else 0.44) * u
				var box := Rect2(at - Vector2.ONE * u * 0.32, Vector2.ONE * u * 0.64)
				on.draw_rect(box, ink, i != 3, w * 0.8 if i == 3 else -1.0)
		"menu":
			for y in [-0.5, 0.0, 0.5]:
				on.draw_line(c + Vector2(-0.68, y) * u, c + Vector2(0.68, y) * u, ink, w, true)
		"done":
			_lines(on, [c + Vector2(-0.6, 0.02) * u, c + Vector2(-0.14, 0.46) * u, c + Vector2(0.62, -0.46) * u], ink, w * 1.2)
		"begun":
			on.draw_arc(c, u * 0.56, 0.0, TAU, 28, ink, w, true)
			on.draw_colored_polygon(_half(c, u * 0.56), ink)
		"open":
			on.draw_arc(c, u * 0.56, 0.0, TAU, 28, ink, w, true)


static func _half(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 17:
		out.append(c + Vector2.from_angle(PI * i / 16.0) * r)
	return out


static func _tile(on: CanvasItem, c: Vector2, u: float, ink: Color, w: float) -> void:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = ink
	box.set_border_width_all(roundi(w))
	box.set_corner_radius_all(roundi(u * 0.28))
	on.draw_style_box(box, Rect2(c - Vector2.ONE * u, Vector2.ONE * u * 2.0))


static func _lines(on: CanvasItem, points: Array, ink: Color, w: float) -> void:
	on.draw_polyline(PackedVector2Array(points), ink, w, true)
	for p in points:
		on.draw_circle(p, w * 0.5, ink, true, -1.0, true)
