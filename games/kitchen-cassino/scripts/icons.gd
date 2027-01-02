extends RefCounted
## Small drawn pictures for the buttons, so a move can be told apart without reading.

const Tokens = preload("res://scripts/theme.gd")
const Paint = preload("res://scripts/paint.gd")
const Peg = preload("res://scripts/peg.gd")


static func _card(ci: CanvasItem, c: Vector2, w: float, h: float, angle: float, ink: Color, fill: Color = Tokens.CARD_WHITE) -> void:
	var xf := Transform2D(angle, c)
	var pts := PackedVector2Array([xf * Vector2(-w / 2, -h / 2), xf * Vector2(w / 2, -h / 2), xf * Vector2(w / 2, h / 2), xf * Vector2(-w / 2, h / 2)])
	ci.draw_colored_polygon(pts, fill)
	Paint.outline(ci, pts, ink, 1.6)


static func _arrow(ci: CanvasItem, from: Vector2, to: Vector2, col: Color, w: float = 3.0) -> void:
	ci.draw_line(from, to, col, w, true)
	var d := (to - from).normalized()
	var n := d.orthogonal()
	ci.draw_colored_polygon(PackedVector2Array([to + d * 4.0, to - d * 4.0 + n * 5.0, to - d * 4.0 - n * 5.0]), col)


static func draw(ci: CanvasItem, kind: String, rect: Rect2, ink: Color = Tokens.INK) -> void:
	var c := rect.get_center()
	var s := minf(rect.size.x, rect.size.y)
	match kind:
		"home":
			# A kitchen table seen from the side.
			Paint.fill(ci, Paint.quad(c + Vector2(-0.46, -0.16) * s, c + Vector2(0.46, -0.16) * s, c + Vector2(0.46, -0.03) * s, c + Vector2(-0.46, -0.03) * s), ink)
			for x in [-0.34, 0.34]:
				ci.draw_line(c + Vector2(x, -0.03) * s, c + Vector2(x * 1.15, 0.38) * s, ink, s * 0.09, true)
			_card(ci, c + Vector2(0.02, -0.3) * s, s * 0.22, s * 0.16, -0.2, ink)
		"take":
			# Two cards gathered down into a pile.
			_card(ci, c + Vector2(-0.18, -0.2) * s, s * 0.3, s * 0.42, -0.25, ink)
			_card(ci, c + Vector2(0.18, -0.2) * s, s * 0.3, s * 0.42, 0.25, ink)
			_arrow(ci, c + Vector2(0, -0.02) * s, c + Vector2(0, 0.3) * s, ink, s * 0.1)
			ci.draw_line(c + Vector2(-0.34, 0.45) * s, c + Vector2(0.34, 0.45) * s, ink, s * 0.08, true)
		"lay":
			_card(ci, c + Vector2(0, -0.02) * s, s * 0.44, s * 0.6, 0.12, ink)
			_arrow(ci, c + Vector2(0, -0.48) * s, c + Vector2(0, -0.08) * s, ink, s * 0.1)
			ci.draw_line(c + Vector2(-0.4, 0.42) * s, c + Vector2(0.4, 0.42) * s, ink, s * 0.08, true)
		"build", "raise", "add":
			_card(ci, c + Vector2(-0.12, 0.08) * s, s * 0.46, s * 0.62, -0.12, ink)
			Peg.draw(ci, Rect2(c + Vector2(0.0, -0.48) * s, Vector2(0.34, 0.74) * s), true, 0, false)
			if kind == "raise":
				_arrow(ci, c + Vector2(-0.4, -0.06) * s, c + Vector2(-0.4, -0.4) * s, ink, s * 0.08)
			elif kind == "add":
				ci.draw_line(c + Vector2(-0.52, -0.3) * s, c + Vector2(-0.24, -0.3) * s, ink, s * 0.09, true)
				ci.draw_line(c + Vector2(-0.38, -0.44) * s, c + Vector2(-0.38, -0.16) * s, ink, s * 0.09, true)
		"hint":
			# A kitchen lamp with its light.
			Paint.fill(ci, PackedVector2Array([c + Vector2(-0.13, -0.3) * s, c + Vector2(0.13, -0.3) * s, c + Vector2(0.34, 0.06) * s, c + Vector2(-0.34, 0.06) * s]), ink)
			ci.draw_line(c + Vector2(0, -0.48) * s, c + Vector2(0, -0.28) * s, ink, s * 0.07, true)
			ci.draw_arc(c + Vector2(0, 0.07) * s, s * 0.13, 0.0, PI, 14, Tokens.BUTTER.darkened(0.25), s * 0.12, true)
			for a in [0.5, PI / 2.0, PI - 0.5]:
				var d := Vector2(cos(a), sin(a))
				ci.draw_line(c + Vector2(0, 0.08) * s + d * s * 0.27, c + Vector2(0, 0.08) * s + d * s * 0.42, ink, s * 0.06, true)
		"turn":
			ci.draw_arc(c, s * 0.3, -PI * 0.15, PI * 1.45, 28, ink, s * 0.1, true)
			var tip := c + Vector2(cos(-PI * 0.15), sin(-PI * 0.15)) * s * 0.3
			ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.16, -0.02) * s, tip + Vector2(0.17, -0.07) * s, tip + Vector2(0.05, 0.22) * s]), ink)
		"close":
			ci.draw_line(c + Vector2(-0.26, -0.26) * s, c + Vector2(0.26, 0.26) * s, ink, s * 0.11, true)
			ci.draw_line(c + Vector2(0.26, -0.26) * s, c + Vector2(-0.26, 0.26) * s, ink, s * 0.11, true)
		"back":
			_arrow(ci, c + Vector2(0.32, 0) * s, c + Vector2(-0.22, 0) * s, ink, s * 0.11)
		"next":
			_arrow(ci, c + Vector2(-0.32, 0) * s, c + Vector2(0.22, 0) * s, ink, s * 0.11)
		"pack":
			_card(ci, c + Vector2(0.08, 0.04) * s, s * 0.46, s * 0.64, 0.14, ink)
			_card(ci, c + Vector2(-0.08, -0.02) * s, s * 0.46, s * 0.64, -0.08, ink, Tokens.ENAMEL_RED)
