extends RefCounted
## Everything drawn on the page: houses, lanterns, crosses and the signs on the keys.
## Houses and lanterns are the same on the board, in the street, on the map and in the "?" sheet.

const P = preload("res://scripts/palette.gd")
const PEN := 3.0


## A house in the square `r`. state: "none" (no number), "short", "met", "over"; `lit` turns the
## windows on whatever the number says (a finished board).
static func house(on: CanvasItem, r: Rect2, number: int, state: String, lit: bool, font: Font) -> void:
	var u := minf(r.size.x, r.size.y)
	var at := func(x: float, y: float) -> Vector2: return r.position + Vector2(x, y) * u
	var bright := lit or state == "met"
	var over := state == "over" and not lit
	var edge: Color = P.WARN if over else (P.LAMP if bright else P.EDGE)
	var outline := PackedVector2Array([at.call(0.1, 0.94), at.call(0.1, 0.36), at.call(0.5, 0.07),
		at.call(0.9, 0.36), at.call(0.9, 0.94)])
	on.draw_colored_polygon(outline, P.WARN_DEEP if over else P.HOUSE)
	var closed := outline.duplicate()
	closed.append(outline[0])
	on.draw_polyline(closed, edge, maxf(1.5, u * 0.03), true)
	on.draw_polyline(PackedVector2Array([at.call(0.03, 0.42), at.call(0.5, 0.06), at.call(0.97, 0.42)]), edge, maxf(2.0, u * 0.06), true)
	if number < 0 or font == null:
		_front(on, at, u, bright)
		return
	if bright:  # one big window with the lamp on behind the number
		on.draw_circle(at.call(0.5, 0.6), u * 0.31, Color(P.LAMP, 0.35), true, -1.0, true)
		on.draw_circle(at.call(0.5, 0.6), u * 0.265, P.WINDOW, true, -1.0, true)
	var px := int(u * (0.44 if bright else 0.5))
	var text := str(number)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	# The figures are lining: their middle is a third of the size above the baseline.
	on.draw_string(font, at.call(0.5, 0.6) + Vector2(-width * 0.5, px * 0.345), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, P.INK if bright else P.CREAM)


## No number: a door between two windows, so the square never reads as an empty number.
static func _front(on: CanvasItem, at: Callable, u: float, bright: bool) -> void:
	var pane: Color = P.WINDOW if bright else P.EDGE
	on.draw_rect(Rect2(at.call(0.42, 0.64), Vector2(0.16, 0.3) * u), P.EDGE)
	for x in [0.2, 0.64]:
		on.draw_rect(Rect2(at.call(x, 0.46), Vector2(0.16, 0.18) * u), pane, bright, -1.0 if bright else maxf(1.5, u * 0.03))


## A lantern: a glowing globe with a cap, a handle and a foot.
static func lantern(on: CanvasItem, c: Vector2, u: float, grow: float = 1.0) -> void:
	var r := u * 0.24 * grow
	on.draw_circle(c, r * 1.45, Color(P.LAMP, 0.25), true, -1.0, true)
	on.draw_circle(c, r, P.LAMP, true, -1.0, true)
	on.draw_circle(c, r * 0.55, P.FLAME, true, -1.0, true)
	var pen := maxf(2.0, u * 0.045)
	on.draw_line(c + Vector2(-r * 0.62, -r), c + Vector2(r * 0.62, -r), P.CREAM, pen * 1.3, true)
	on.draw_line(c + Vector2(-r * 0.62, r), c + Vector2(r * 0.62, r), P.CREAM, pen * 1.3, true)
	on.draw_arc(c + Vector2(0, -r * 1.05), r * 0.42, PI, TAU, 14, P.CREAM, pen * 0.8, true)


static func cross(on: CanvasItem, c: Vector2, u: float, ink: Color) -> void:
	var r := u * 0.15
	for d in [Vector2(1, 1), Vector2(1, -1)]:
		on.draw_line(c - d * r, c + d * r, ink, maxf(2.5, u * 0.07), true)


## A jagged line between two lamps that shine on each other.
static func clash(on: CanvasItem, from: Vector2, to: Vector2, u: float) -> void:
	var along := (to - from).normalized()
	var across := along.orthogonal() * u * 0.1
	var start := from + along * u * 0.3
	var length := start.distance_to(to - along * u * 0.3)
	var teeth := maxi(4, int(length / (u * 0.16)))
	var points := PackedVector2Array()
	for i in teeth + 1:
		points.append(start + along * length * i / teeth + across * (1.0 if i % 2 == 0 else -1.0))
	on.draw_polyline(points, P.WARN_DEEP, maxf(5.0, u * 0.12), true)
	on.draw_polyline(points, P.CREAM, maxf(2.0, u * 0.045), true)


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
