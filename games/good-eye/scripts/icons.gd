extends RefCounted
## Drawn signs for the keys and the "?" sheet. One pen: 3 px, round, no letters except "?".

const PEN := 3.0


static func paint(on: CanvasItem, kind: String, c: Vector2, r: float, ink: Color, direction: Vector2 = Vector2.DOWN) -> void:
	match kind:
		"undo":
			_arc_arrow(on, c, r, ink, true)
		"turn_left", "turn_right":
			_turn(on, c, r, ink, kind == "turn_left")
		"move":
			_move(on, c, r, ink, direction)
		"hint":
			on.draw_arc(c + Vector2(0, -r * 0.2), r * 0.62, deg_to_rad(125), deg_to_rad(415), 28, ink, PEN, true)
			for i in 2:
				var y := c.y + r * (0.52 + 0.3 * i)
				on.draw_line(Vector2(c.x - r * (0.34 - 0.1 * i), y), Vector2(c.x + r * (0.34 - 0.1 * i), y), ink, PEN, true)
		"menu":
			for i in 3:
				var y := c.y + r * 0.6 * (i - 1)
				on.draw_line(Vector2(c.x - r * 0.8, y), Vector2(c.x + r * 0.8, y), ink, PEN, true)
		"check":
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.6, 0), c + Vector2(-r * 0.15, r * 0.45), c + Vector2(r * 0.65, -r * 0.5)]), ink, PEN, true)
		"lock":
			on.draw_rect(Rect2(c.x - r * 0.5, c.y - r * 0.05, r, r * 0.75), ink, true)
			on.draw_arc(c + Vector2(0, -r * 0.05), r * 0.32, PI, TAU, 16, ink, PEN, true)


static func _head(on: CanvasItem, tip: Vector2, along: Vector2, length: float, ink: Color) -> void:
	on.draw_polyline(PackedVector2Array([tip - along.rotated(0.6) * length, tip, tip - along.rotated(-0.6) * length]), ink, PEN, true)


static func _arc_arrow(on: CanvasItem, c: Vector2, r: float, ink: Color, left: bool) -> void:
	var side := -1.0 if left else 1.0
	var y := c.y - r * 0.35
	on.draw_polyline(PackedVector2Array([Vector2(c.x + side * r * 0.75, y), Vector2(c.x - side * r * 0.2, y)]), ink, PEN, true)
	on.draw_arc(Vector2(c.x - side * r * 0.2, c.y + r * 0.15), r * 0.5, deg_to_rad(-90), deg_to_rad(90), 24, ink, PEN, true)
	on.draw_line(Vector2(c.x - side * r * 0.2, c.y + r * 0.65), Vector2(c.x + side * r * 0.45, c.y + r * 0.65), ink, PEN, true)
	_head(on, Vector2(c.x + side * r * 0.8, y), Vector2(side, 0), r * 0.5, ink)


## The line on its handles, with an arrow round one end.
static func _turn(on: CanvasItem, c: Vector2, r: float, ink: Color, left: bool) -> void:
	on.draw_line(c - Vector2(r * 0.85, 0), c + Vector2(r * 0.85, 0), ink, PEN, true)
	on.draw_circle(c, r * 0.16, ink, true, -1.0, true)
	var start := deg_to_rad(-20.0)
	var end := deg_to_rad(-140.0)
	if not left:
		start = deg_to_rad(-160.0)
		end = deg_to_rad(-40.0)
	on.draw_arc(c, r * 0.72, start, end, 24, ink, PEN, true)
	var turn := -PI / 2.0 if left else PI / 2.0
	_head(on, c + Vector2.from_angle(end) * r * 0.72, Vector2.from_angle(end + turn * 0.85), r * 0.46, ink)


## The line with an arrow that leaves it the way the key moves it on the page.
static func _move(on: CanvasItem, c: Vector2, r: float, ink: Color, direction: Vector2) -> void:
	var d := direction.normalized()
	var base := c - d * r * 0.65
	var across := d.orthogonal() * r * 0.75
	on.draw_line(base - across, base + across, ink, PEN, true)
	on.draw_line(base + d * r * 0.3, base + d * r * 1.45, ink, PEN, true)
	_head(on, base + d * r * 1.5, d, r * 0.5, ink)
