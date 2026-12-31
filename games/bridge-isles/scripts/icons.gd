extends RefCounted
## Everything drawn by hand: islets, bridges, parasols, buoys, the signs on the keys. The same on
## the sea, in the row of ten, in the books and in the "?" sheet.

const P = preload("res://scripts/palette.gd")
const PEN := 3.0


## A shore: a circle that is not quite round, always the same for the same seed.
static func shore(c: Vector2, r: float, seed: int, rough: float = 0.1) -> PackedVector2Array:
	var points := PackedVector2Array()
	var a := fposmod(seed * 2.399, TAU)
	var b := fposmod(seed * 1.117, TAU)
	for i in 40:
		var t := TAU * i / 40.0
		points.append(c + Vector2.from_angle(t) * r * (1.0 + rough * (0.6 * sin(t * 3.0 + a) + 0.4 * sin(t * 5.0 + b))))
	return points


static func blob(on: CanvasItem, points: PackedVector2Array, fill: Color) -> void:
	on.draw_colored_polygon(points, fill)
	var closed := points.duplicate()
	closed.append(points[0])
	on.draw_polyline(closed, fill, 1.0, true)


static func ring(on: CanvasItem, points: PackedVector2Array, ink: Color, width: float) -> void:
	var closed := points.duplicate()
	closed.append(points[0])
	on.draw_polyline(closed, ink, width, true)


## An island. `green` goes from 0 (sand) to 1 (finished): the wood grows from the middle, a house
## with a red roof and a pennant stands on the shore. `r` is the radius of the disc for the number.
static func isle(on: CanvasItem, c: Vector2, r: float, seed: int, green: float, tall: float = 1.0) -> void:
	blob(on, shore(c + Vector2(0, r * 0.16), r * 1.2, seed, 0.07), Color(P.INK, 0.35))
	blob(on, shore(c, r * 1.2, seed, 0.07), P.BEACH)
	on.draw_circle(c, r, P.SAND, true, -1.0, true)
	if green <= 0.0:
		on.draw_arc(c, r, 0.0, TAU, 40, P.WOOD_DARK, maxf(1.5, r * 0.08), true)
		return
	for i in 9:
		var spot := c + Vector2.from_angle(TAU * i / 9.0 + seed) * r * 0.98
		on.draw_circle(spot, r * 0.3 * green, P.LEAF, true, -1.0, true)
		on.draw_circle(spot + Vector2(-0.07, -0.09) * r, r * 0.17 * green, P.LEAF_LIGHT, true, -1.0, true)
	on.draw_circle(c, r * green, P.GRASS, true, -1.0, true)
	house(on, c + Vector2(r * 0.86, -r * 0.78), r * 0.95 * green * tall)


static func house(on: CanvasItem, c: Vector2, u: float) -> void:
	if u < 4.0:
		return
	var at := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * u
	on.draw_line(at.call(0.3, -0.2), at.call(0.3, -1.02), P.INK, maxf(1.2, u * 0.08), true)
	on.draw_colored_polygon(PackedVector2Array([at.call(0.3, -1.05), at.call(0.95, -0.84), at.call(0.3, -0.62)]), P.CREAM)
	on.draw_rect(Rect2(at.call(-0.36, -0.12), Vector2(0.72, 0.52) * u), P.INK, false, maxf(2.0, u * 0.14))
	on.draw_rect(Rect2(at.call(-0.36, -0.12), Vector2(0.72, 0.52) * u), P.CREAM)
	on.draw_rect(Rect2(at.call(-0.1, 0.12), Vector2(0.2, 0.28) * u), P.INK)
	var roof := PackedVector2Array([at.call(-0.56, -0.06), at.call(0.0, -0.56), at.call(0.56, -0.06)])
	ring(on, roof, P.INK, maxf(2.0, u * 0.14))
	on.draw_colored_polygon(roof, P.ROOF)


## A footbridge of planks between two handrails, seen from above. `grow` lays it plank by plank.
static func bridge(on: CanvasItem, a: Vector2, b: Vector2, width: float, grow: float = 1.0) -> void:
	var end := a.lerp(b, clampf(grow, 0.0, 1.0))
	if a.distance_to(end) < 1.0:
		return
	var along := (b - a).normalized()
	var side := along.orthogonal() * width * 0.5
	on.draw_line(a + Vector2(0, width * 0.4), end + Vector2(0, width * 0.4), Color(P.INK, 0.4), width * 1.1)
	on.draw_line(a, end, P.WOOD_DARK, width + maxf(2.5, width * 0.4))
	on.draw_line(a, end, P.WOOD, width)
	var gap := maxf(4.0, width * 0.62)
	var seams := PackedVector2Array()
	for k in range(1, int(a.distance_to(end) / gap) + 1):
		var p := a + along * gap * k
		seams.append(p - side)
		seams.append(p + side)
	if seams.size() > 1:
		on.draw_multiline(seams, P.WOOD_SEAM, maxf(1.0, width * 0.11))


static func dots(on: CanvasItem, a: Vector2, b: Vector2, ink: Color, r: float, gap: float) -> void:
	var count := int(a.distance_to(b) / gap)
	for k in range(1, count):
		on.draw_circle(a.lerp(b, float(k) / count), r, ink, true, -1.0, true)


## A buoy, striped like a real one. "0" beside a cross: no bridge; one bar: one at most.
static func buoy(on: CanvasItem, c: Vector2, r: float, most: int) -> void:
	on.draw_circle(c + Vector2(0, r * 0.2), r * 1.1, Color(P.INK, 0.4), true, -1.0, true)
	on.draw_circle(c, r, P.INK, true, -1.0, true)
	on.draw_circle(c, r * 0.86, P.CREAM, true, -1.0, true)
	for k in 4:
		var from := TAU * k / 4.0 + PI / 8.0
		on.draw_arc(c, r * 0.72, from, from + TAU / 8.0, 8, P.ROOF, r * 0.27, true)
	on.draw_circle(c, r * 0.58, P.CREAM, true, -1.0, true)
	var u := r * 0.3
	if most == 0:
		for d in [Vector2(1, 1), Vector2(1, -1)]:
			on.draw_line(c - d * u, c + d * u, P.INK, maxf(1.8, r * 0.2), true)
	else:
		on.draw_line(c - Vector2(0, u * 1.2), c + Vector2(0, u * 1.2), P.INK, maxf(2.0, r * 0.24), true)


## Somebody under a parasol, from above.
static func parasol(on: CanvasItem, c: Vector2, r: float, color: Color, turn: float) -> void:
	on.draw_circle(c + Vector2(r * 0.25, r * 0.45), r, Color(P.INK, 0.35), true, -1.0, true)
	on.draw_circle(c, r * 1.12, P.INK, true, -1.0, true)
	on.draw_circle(c, r, P.CREAM, true, -1.0, true)
	for k in 4:
		var wedge := PackedVector2Array([c])
		for j in 5:
			wedge.append(c + Vector2.from_angle(turn + TAU * (k * 2 + j / 4.0) / 8.0) * r)
		on.draw_colored_polygon(wedge, color)
	on.draw_circle(c, r * 0.16, P.INK, true, -1.0, true)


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
