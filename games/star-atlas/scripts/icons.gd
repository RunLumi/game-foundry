extends RefCounted
## Everything drawn by hand: crowns, stars, crosses, the line between clashing queens, the signs on
## the keys. The same on the board, in the row of stars, in the books and in the "?" sheet.

const P = preload("res://scripts/palette.gd")
const PEN := 3.0


## A crown with three points, each with a pearl. `u` is the side of the square it stands in.
static func crown(on: CanvasItem, c: Vector2, u: float, grow: float = 1.0) -> void:
	var s := u * 0.36 * grow
	if s < 1.0:
		return
	var at := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * s
	var shape := PackedVector2Array([at.call(-0.82, 0.66), at.call(-0.98, -0.42), at.call(-0.44, 0.06),
		at.call(0.0, -0.8), at.call(0.44, 0.06), at.call(0.98, -0.42), at.call(0.82, 0.66)])
	on.draw_colored_polygon(shape, P.CROWN)
	var closed := shape.duplicate()
	closed.append(shape[0])
	var pen := maxf(1.5, u * 0.055)
	on.draw_polyline(closed, P.INK, pen, true)
	on.draw_line(at.call(-0.8, 0.36), at.call(0.8, 0.36), P.INK, pen * 0.7, true)
	for p in [Vector2(-0.98, -0.5), Vector2(0.0, -0.88), Vector2(0.98, -0.5)]:
		on.draw_circle(c + p * s, s * 0.17 + pen * 0.4, P.INK, true, -1.0, true)
		on.draw_circle(c + p * s, s * 0.13, P.CREAM, true, -1.0, true)


## The five-pointed star of the icon.
static func star(on: CanvasItem, c: Vector2, r: float, ink: Color) -> void:
	if r < 1.0:
		return
	var points := PackedVector2Array()
	for i in 10:
		points.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.45))
	on.draw_colored_polygon(points, ink)
	points.append(points[0])
	on.draw_polyline(points, ink, 1.0, true)


static func cross(on: CanvasItem, c: Vector2, u: float, ink: Color, size: float = 0.15) -> void:
	var r := u * size
	for d in [Vector2(1, 1), Vector2(1, -1)]:
		on.draw_line(c - d * r, c + d * r, ink, maxf(2.0, u * 0.065 * size / 0.15), true)


## A jagged line between two queens that cannot both stand.
static func clash(on: CanvasItem, from: Vector2, to: Vector2, u: float) -> void:
	var along := (to - from).normalized()
	var across := along.orthogonal() * u * 0.09
	var start := from + along * u * 0.24
	var length := start.distance_to(to - along * u * 0.24)
	var teeth := maxi(4, int(length / (u * 0.15)))
	var points := PackedVector2Array()
	for i in teeth + 1:
		points.append(start + along * length * i / teeth + across * (1.0 if i % 2 == 0 else -1.0))
	on.draw_polyline(points, P.CREAM, maxf(6.0, u * 0.17), true)
	on.draw_polyline(points, P.WARN_DEEP, maxf(3.0, u * 0.08), true)


## Fine engraving over a wash (High contrast): nine patterns, one for each wash.
static func engrave(on: CanvasItem, r: Rect2, kind: int) -> void:
	var ink := Color(P.INK, 0.34)
	var u := r.size.x
	var line := func(x0: float, y0: float, x1: float, y1: float) -> void:
		on.draw_line(r.position + Vector2(x0, y0) * u, r.position + Vector2(x1, y1) * u, ink, maxf(1.0, u * 0.025), true)
	match kind:
		0:
			for k in [0.25, 0.75]:
				line.call(0.0, k, 1.0, k)
		1:
			for k in [0.25, 0.75]:
				line.call(k, 0.0, k, 1.0)
		2:
			line.call(0.0, 0.5, 0.5, 0.0)
			line.call(0.5, 1.0, 1.0, 0.5)
		3:
			line.call(0.0, 0.5, 0.5, 1.0)
			line.call(0.5, 0.0, 1.0, 0.5)
		4:
			for x in [0.2, 0.8]:
				for y in [0.2, 0.8]:
					on.draw_circle(r.position + Vector2(x, y) * u, maxf(1.2, u * 0.04), ink, true, -1.0, true)
		5:
			line.call(0.0, 0.0, 1.0, 1.0)
			line.call(0.0, 1.0, 1.0, 0.0)
		6:
			line.call(0.5, 0.0, 0.5, 1.0)
			line.call(0.0, 0.5, 1.0, 0.5)
		7:
			on.draw_arc(r.get_center(), u * 0.4, 0.0, TAU, 28, ink, maxf(1.0, u * 0.025), true)


static func sign(on: CanvasItem, kind: String, c: Vector2, r: float, ink: Color) -> void:
	match kind:
		"undo":
			var y := c.y - r * 0.35
			on.draw_polyline(PackedVector2Array([Vector2(c.x - r * 0.75, y), Vector2(c.x + r * 0.2, y)]), ink, PEN, true)
			on.draw_arc(Vector2(c.x + r * 0.2, c.y + r * 0.15), r * 0.5, deg_to_rad(-90), deg_to_rad(90), 24, ink, PEN, true)
			on.draw_line(Vector2(c.x + r * 0.2, c.y + r * 0.65), Vector2(c.x - r * 0.45, c.y + r * 0.65), ink, PEN, true)
			_head(on, Vector2(c.x - r * 0.8, y), Vector2.LEFT, r * 0.5, ink)
		"restart":
			on.draw_arc(c, r * 0.72, deg_to_rad(-50), deg_to_rad(230), 32, ink, PEN, true)
			_head(on, c + Vector2.from_angle(deg_to_rad(-50)) * r * 0.72, Vector2.from_angle(deg_to_rad(-120)), r * 0.5, ink)
		"hint":
			on.draw_arc(c + Vector2(0, -r * 0.2), r * 0.62, deg_to_rad(125), deg_to_rad(415), 28, ink, PEN, true)
			for i in 2:
				var y := c.y + r * (0.52 + 0.3 * i)
				on.draw_line(Vector2(c.x - r * (0.34 - 0.1 * i), y), Vector2(c.x + r * (0.34 - 0.1 * i), y), ink, PEN, true)
		"menu":
			for i in 3:
				var y := c.y + r * 0.6 * (i - 1)
				on.draw_line(Vector2(c.x - r * 0.8, y), Vector2(c.x + r * 0.8, y), ink, PEN, true)


static func _head(on: CanvasItem, tip: Vector2, along: Vector2, length: float, ink: Color) -> void:
	on.draw_polyline(PackedVector2Array([tip - along.rotated(0.6) * length, tip, tip - along.rotated(-0.6) * length]), ink, PEN, true)
