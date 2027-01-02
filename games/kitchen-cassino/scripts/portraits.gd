extends RefCounted
## The three relatives, drawn as they would sit across the table: Nan with her bun and round
## glasses, Uncle Ray in his flat cap, Great-aunt Dot with white curls, half glasses and pearls.
## `who` is the level 0..2.

const Tokens = preload("res://scripts/theme.gd")
const Paint = preload("res://scripts/paint.gd")

const GROUND := [Color("#E7C9A9"), Color("#BFD0D6"), Color("#DCC6DA")]


static func draw(ci: CanvasItem, who: int, c: Vector2, r: float) -> void:
	var ink := Tokens.INK
	var at := func(x: float, y: float) -> Vector2:
		return c + Vector2(x, y) * r
	var blob := func(x: float, y: float, rx: float, ry: float, col: Color, edge: bool) -> void:
		var pts := Paint.ellipse(at.call(x, y), rx * r, ry * r, 22)
		Paint.fill(ci, pts, col)
		if edge:
			Paint.outline(ci, pts, Color(ink, 0.7), 1.0)
	var poly := func(list: Array, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in range(0, list.size(), 2):
			pts.append(at.call(list[i], list[i + 1]))
		Paint.fill(ci, pts, col)
		Paint.outline(ci, pts, Color(ink, 0.7), 1.0)
	var line := func(list: Array, col: Color, w: float) -> void:
		var pts := PackedVector2Array()
		for i in range(0, list.size(), 2):
			pts.append(at.call(list[i], list[i + 1]))
		ci.draw_polyline(pts, col, maxf(1.0, w * r), true)
	blob.call(0.0, 0.0, 1.0, 1.0, GROUND[clampi(who, 0, 2)], false)
	var skin: Color = [Color("#F2C8A2"), Color("#D9A177"), Color("#EFC4A6")][clampi(who, 0, 2)]
	# Shoulders, kept inside the round frame.
	var cloth: Color = [Color("#B85C6B"), Color("#3F6C8C"), Color("#4B5C94")][clampi(who, 0, 2)]
	poly.call([-0.7, 0.71, -0.4, 0.42, 0.4, 0.42, 0.7, 0.71, 0.4, 0.91, 0.0, 0.99, -0.4, 0.91], cloth)
	# Hair behind.
	if who == 0:
		blob.call(0.0, -0.62, 0.28, 0.24, Color("#B9BEC2"), true)
		blob.call(0.0, -0.18, 0.52, 0.5, Color("#C9CDD0"), true)
	elif who == 2:
		for p in [[-0.4, -0.38], [-0.14, -0.55], [0.16, -0.55], [0.42, -0.38], [-0.5, -0.08], [0.5, -0.08], [-0.44, 0.2], [0.44, 0.2]]:
			blob.call(p[0], p[1], 0.22, 0.22, Color("#E9E7E1"), true)
	poly.call([-0.13, 0.22, 0.13, 0.22, 0.14, 0.48, -0.14, 0.48], skin)
	blob.call(0.0, -0.05, 0.4, 0.45, skin, true)
	if who == 0:
		poly.call([-0.4, -0.12, -0.34, -0.42, 0.0, -0.52, 0.34, -0.42, 0.4, -0.12, 0.2, -0.34, -0.08, -0.36], Color("#C9CDD0"))
		for x in [-0.18, 0.18]:
			ci.draw_arc(at.call(x, -0.07), 0.14 * r, 0.0, TAU, 20, ink, maxf(1.0, 0.035 * r), true)
		line.call([-0.05, -0.08, 0.05, -0.08], ink, 0.03)
		blob.call(-0.28, 0.1, 0.09, 0.06, Color(0.85, 0.35, 0.3, 0.35), false)
		blob.call(0.28, 0.1, 0.09, 0.06, Color(0.85, 0.35, 0.3, 0.35), false)
		line.call([-0.15, 0.17, -0.06, 0.23, 0.06, 0.23, 0.15, 0.17], Color("#8E3B33"), 0.04)
		line.call([-0.3, 0.5, 0.0, 0.76, 0.3, 0.5], Tokens.PAPER, 0.06)
	elif who == 1:
		poly.call([-0.46, -0.24, -0.38, -0.52, -0.06, -0.62, 0.32, -0.56, 0.46, -0.34, 0.62, -0.24, 0.42, -0.2, 0.1, -0.28], Color("#6B6250"))
		line.call([-0.3, -0.5, -0.24, -0.26], Color("#8B8270"), 0.04)
		line.call([0.06, -0.6, 0.06, -0.3], Color("#8B8270"), 0.04)
		line.call([-0.25, -0.15, -0.11, -0.17], ink, 0.045)
		line.call([0.11, -0.17, 0.25, -0.15], ink, 0.045)
		blob.call(0.0, 0.09, 0.08, 0.09, skin.darkened(0.08), false)
		poly.call([-0.3, 0.19, -0.14, 0.11, 0.0, 0.17, 0.14, 0.11, 0.3, 0.19, 0.14, 0.25, 0.0, 0.22, -0.14, 0.25], Color("#5A4636"))
		line.call([-0.1, 0.31, 0.1, 0.31], Color("#6E332B"), 0.035)
		poly.call([-0.2, 0.46, 0.0, 0.66, 0.2, 0.46], Tokens.PAPER)
		for x in [-0.5, -0.32, 0.32, 0.5]:
			line.call([x, 0.6, x * 0.82, 0.84], Color("#D8CFA8"), 0.04)
	else:
		for p in [[-0.28, -0.4], [0.0, -0.46], [0.28, -0.4]]:
			blob.call(p[0], p[1], 0.18, 0.16, Color("#E9E7E1"), true)
		for x in [-0.17, 0.17]:
			ci.draw_arc(at.call(x, -0.01), 0.14 * r, 0.0, PI, 14, Color("#6B4A12"), maxf(1.2, 0.045 * r), true)
			line.call([x - 0.15, -0.01, x + 0.15, -0.01], Color("#6B4A12"), 0.035)
			line.call([x - 0.1, -0.21, x + 0.08, -0.23], ink, 0.035)
		line.call([-0.03, -0.01, 0.03, -0.01], Color("#6B4A12"), 0.035)
		line.call([-0.13, 0.22, 0.04, 0.2, 0.15, 0.16], Color("#8E3B55"), 0.05)
		for i in 9:
			var t := lerpf(0.25, PI - 0.25, i / 8.0)
			blob.call(cos(t) * 0.34, 0.42 + sin(t) * 0.25, 0.055, 0.055, Tokens.CARD_WHITE, true)
	var eye_y := -0.07 if who != 2 else -0.11
	for x in [-0.17, 0.17]:
		ci.draw_circle(at.call(x, eye_y), maxf(1.0, 0.045 * r), ink, true, -1.0, true)
	ci.draw_arc(c, r, 0.0, TAU, 40, Color(ink, 0.75), maxf(1.0, 0.045 * r), true)
