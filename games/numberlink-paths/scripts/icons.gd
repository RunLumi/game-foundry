extends RefCounted
## Small signs drawn by hand: the cross on a square that will not do, the tick of a board that is done
## and the signs on the keys. The same in the town, in the books and in the "?" sheet.

const P = preload("res://scripts/palette.gd")
const PEN := 3.0


static func tick(on: CanvasItem, c: Vector2, u: float, ink: Color) -> void:
	on.draw_polyline(PackedVector2Array([c + Vector2(-0.45, 0.02) * u, c + Vector2(-0.12, 0.36) * u, c + Vector2(0.46, -0.34) * u]), ink, 2.5, true)


static func cross(on: CanvasItem, c: Vector2, u: float, ink: Color, size: float = 0.15) -> void:
	var r := u * size
	for d in [Vector2(1, 1), Vector2(1, -1)]:
		on.draw_line(c - d * r, c + d * r, ink, maxf(2.0, u * 0.065 * size / 0.15), true)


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
