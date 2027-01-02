extends RefCounted
## The small drawn marks of the board and the buttons. One place, so the Conductor's card can
## show exactly what the board shows. Each is drawn inside `r` in one colour (plus lamp amber).
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")


static func draw(ci: CanvasItem, kind: String, r: Rect2, col: Color) -> void:
	var c := r.get_center()
	var u := minf(r.size.x, r.size.y)
	var w := maxf(1.5, u * 0.09)
	match kind:
		"sword":
			_line(ci, c + Vector2(-0.3, 0.3) * u, c + Vector2(0.34, -0.34) * u, col, w * 1.3)
			_line(ci, c + Vector2(-0.34, 0.02) * u, c + Vector2(-0.02, 0.34) * u, col, w * 1.3)
			ci.draw_circle(c + Vector2(-0.36, 0.36) * u, w * 0.9, col, true, -1.0, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.42, -0.42) * u, c + Vector2(0.22, -0.36) * u, c + Vector2(0.36, -0.22) * u]), col)
		"shield":
			var pts := PackedVector2Array()
			for p in [Vector2(-0.34, -0.36), Vector2(0.34, -0.36), Vector2(0.34, 0.02), Vector2(0.2, 0.26), Vector2(0, 0.42), Vector2(-0.2, 0.26), Vector2(-0.34, 0.02)]:
				pts.append(c + p * u)
			ci.draw_colored_polygon(pts, col)
			_line(ci, c + Vector2(0, -0.22) * u, c + Vector2(0, 0.2) * u, Pal.CARD, w * 0.7)
			_line(ci, c + Vector2(-0.18, -0.06) * u, c + Vector2(0.18, -0.06) * u, Pal.CARD, w * 0.7)
		"help":
			var f := Fonts.display(700)
			var px := int(u * 0.78)
			var tw := f.get_string_size("?", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			ci.draw_string(f, Vector2(c.x - tw * 0.5, c.y + f.get_ascent(px) * 0.36), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		"ticket":
			var t := Rect2(c - Vector2(0.4, 0.26) * u, Vector2(0.8, 0.52) * u)
			ci.draw_rect(t, col, false, w)
			ci.draw_circle(Vector2(t.position.x, c.y), u * 0.09, col, true, -1.0, true)
			ci.draw_circle(Vector2(t.end.x, c.y), u * 0.09, col, true, -1.0, true)
			for i in 3:
				var y := t.position.y + t.size.y * (0.22 + 0.28 * i)
				_line(ci, Vector2(c.x + u * 0.12, y), Vector2(c.x + u * 0.12, y + t.size.y * 0.14), col, w * 0.7)
			ci.draw_circle(c + Vector2(-0.16, 0) * u, u * 0.07, col, true, -1.0, true)
		"lamp":
			ci.draw_circle(c + Vector2(0, -0.1) * u, u * 0.26, Pal.LAMP, true, -1.0, true)
			ci.draw_arc(c + Vector2(0, -0.1) * u, u * 0.26, 0.0, TAU, 32, col, w, true)
			ci.draw_rect(Rect2(c + Vector2(-0.12, 0.18) * u, Vector2(0.24, 0.16) * u), col)
			for a in [-2.4, -1.57, -0.74]:
				var d := Vector2(cos(a), sin(a))
				_line(ci, c + Vector2(0, -0.1) * u + d * u * 0.34, c + Vector2(0, -0.1) * u + d * u * 0.44, col, w * 0.8)
		"last":
			ci.draw_rect(Rect2(c + Vector2(-0.2, -0.3) * u, Vector2(0.36, 0.5) * u), col, false, w)
			ci.draw_rect(Rect2(c + Vector2(-0.04, -0.18) * u, Vector2(0.36, 0.5) * u), Pal.CARD)
			ci.draw_rect(Rect2(c + Vector2(-0.04, -0.18) * u, Vector2(0.36, 0.5) * u), col, false, w)
			ci.draw_arc(c + Vector2(-0.2, 0.22) * u, u * 0.18, PI * 0.5, PI * 1.5, 12, col, w, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.2, -0.06) * u, c + Vector2(-0.08, 0.04) * u, c + Vector2(-0.2, 0.14) * u]), col)
		"close":
			_line(ci, c + Vector2(-0.24, -0.24) * u, c + Vector2(0.24, 0.24) * u, col, w * 1.2)
			_line(ci, c + Vector2(0.24, -0.24) * u, c + Vector2(-0.24, 0.24) * u, col, w * 1.2)
		"arrow":
			_line(ci, c + Vector2(-0.3, 0) * u, c + Vector2(0.24, 0) * u, col, w * 1.2)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0.38, 0) * u, c + Vector2(0.14, -0.2) * u, c + Vector2(0.14, 0.2) * u]), col)
		"glass":
			glass(ci, r, 1.0, col)
		"punch":
			ci.draw_circle(c, u * 0.3, col, true, -1.0, true)
			ci.draw_arc(c, u * 0.3, 0.6, 2.6, 12, Color(1, 1, 1, 0.35), w * 0.6, true)
		"epaulette":
			for k in [-1.0, 1.0]:
				var o := c + Vector2(0.23 * k, 0) * u
				ci.draw_rect(Rect2(o - Vector2(0.16, 0.24) * u, Vector2(0.32, 0.36) * u), Pal.LAMP)
				ci.draw_rect(Rect2(o - Vector2(0.16, 0.24) * u, Vector2(0.32, 0.36) * u), col, false, w * 0.7)
				for i in 3:
					var x := o.x + (i - 1) * u * 0.1
					_line(ci, Vector2(x, o.y + u * 0.12), Vector2(x, o.y + u * 0.32), col, w * 0.7)
		"lamp_on":
			ci.draw_circle(c, u * 0.42, Color(Pal.LAMP, 0.3), true, -1.0, true)
			ci.draw_circle(c, u * 0.26, Pal.LAMP, true, -1.0, true)
		"lamp_off":
			ci.draw_arc(c, u * 0.24, 0.0, TAU, 24, col, w * 0.8, true)


static func _line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w: float) -> void:
	ci.draw_line(a, b, col, w, true)
	ci.draw_circle(a, w * 0.5, col, true, -1.0, true)
	ci.draw_circle(b, w * 0.5, col, true, -1.0, true)


## A tea glass in its holder: a faceted glass, the pierced metal holder around its lower half
## and the holder's handle. `fill` 0..1 is how much tea is in it.
static func glass(ci: CanvasItem, r: Rect2, fill: float, line: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	var o := r.position
	var lw := maxf(1.0, w * 0.055)
	var left := o.x + w * 0.08
	var right := o.x + w * 0.68
	var top := o.y + h * 0.04
	var bottom := o.y + h * 0.96
	var taper := w * 0.05
	# the handle, a flat loop on the right
	var grip := PackedVector2Array([Vector2(right, o.y + h * 0.5), Vector2(right + w * 0.26, o.y + h * 0.52),
		Vector2(right + w * 0.26, o.y + h * 0.78), Vector2(right, o.y + h * 0.84)])
	ci.draw_polyline(grip, line, lw * 1.5, true)
	# the glass, a little wider at the lip, and the tea in it
	var body := PackedVector2Array([Vector2(left - taper, top), Vector2(right + taper, top), Vector2(right, bottom), Vector2(left, bottom)])
	ci.draw_colored_polygon(body, Color(0.87, 0.91, 0.94))
	if fill > 0.0:
		var level := top + (bottom - top) * (1.0 - 0.84 * fill)
		var k := (level - top) / (bottom - top)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(left - taper * (1.0 - k), level), Vector2(right + taper * (1.0 - k), level),
			Vector2(right, bottom), Vector2(left, bottom)]), Pal.TEA)
		ci.draw_line(Vector2(left - taper * (1.0 - k), level), Vector2(right + taper * (1.0 - k), level), Pal.TEA.lightened(0.35), maxf(1.0, lw * 0.8))
	# the holder: metal around the lower half, a pierced band, a foot
	var hy := o.y + h * 0.46
	var holder := PackedVector2Array([Vector2(left - w * 0.05, hy), Vector2(right + w * 0.05, hy), Vector2(right + w * 0.02, bottom), Vector2(left - w * 0.02, bottom)])
	ci.draw_colored_polygon(holder, Pal.RIM_LIGHT)
	for i in 3:
		var x := left + (right - left) * (0.2 + 0.3 * i)
		ci.draw_circle(Vector2(x, hy + (bottom - hy) * 0.42), maxf(1.0, w * 0.065), Pal.RIM_DARK, true, -1.0, true)
	ci.draw_line(Vector2(left - w * 0.03, bottom - h * 0.1), Vector2(right + w * 0.03, bottom - h * 0.1), line, lw * 0.8)
	holder.append(holder[0])
	ci.draw_polyline(holder, line, lw, true)
	body.append(body[0])
	ci.draw_polyline(body, line, lw, true)
	ci.draw_line(Vector2(left + (right - left) * 0.2, top + h * 0.08), Vector2(left + (right - left) * 0.2, hy - h * 0.05), Color(1, 1, 1, 0.8), maxf(1.0, lw * 0.8))
