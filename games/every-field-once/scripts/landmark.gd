extends Control
## The one thing every parish is known by, drawn as a small map sign: the pond of Low Meadow, the apple trees of
## Orchard End, the water mill of Mill Bottom, the long barn of Long Furlong, the standing stone of High Common and
## the wind pump of Far Acres. The parish page shows it beside the name, country.gd in the land round an open map.

var parish := 0
var pal: Dictionary = {}


func _draw() -> void:
	if not pal.is_empty():
		paint(self, parish, size / 2.0, minf(size.x, size.y) / 56.0, pal)


static func paint(item: CanvasItem, which: int, c: Vector2, u: float, pal: Dictionary) -> void:
	var ink: Color = pal["lane_edge"] if pal["ink"].get_luminance() < 0.5 else pal["ink"]
	var line := 2.0 * u
	match which:
		0:  # a pond, two rushes
			item.draw_set_transform(c + Vector2(0, 7) * u, 0.0, Vector2(1.0, 0.52))
			item.draw_circle(Vector2.ZERO, 22.0 * u, ink, true, -1.0, true)
			item.draw_circle(Vector2.ZERO, 19.0 * u, pal["hint"].lerp(pal["panel"], 0.45), true, -1.0, true)
			item.draw_set_transform(Vector2.ZERO)
			for x in [-11.0, -5.0]:
				item.draw_line(c + Vector2(x, 8) * u, c + Vector2(x - 1, -15) * u, ink, line, true)
				item.draw_line(c + Vector2(x - 1, -18) * u, c + Vector2(x - 1, -10) * u, pal["mark2"], 4.0 * u, true)
		1:  # three apple trees
			for at in [Vector2(-13, 2), Vector2(13, 2), Vector2(0, 8)]:
				item.draw_line(c + at * u, c + (at + Vector2(0, 13)) * u, ink, 3.0 * u, true)
				item.draw_circle(c + (at + Vector2(0, -6)) * u, 11.5 * u, ink, true, -1.0, true)
				item.draw_circle(c + (at + Vector2(0, -6)) * u, 9.5 * u, pal["crop3"], true, -1.0, true)
				for dot in [Vector2(-4, -8), Vector2(4, -4), Vector2(-1, -1)]:
					item.draw_circle(c + (at + dot) * u, 1.9 * u, pal["cart"], true, -1.0, true)
		2:  # a mill with its wheel
			_house(item, c + Vector2(6, 4) * u, Vector2(26, 20) * u, 12.0 * u, pal["panel"], pal["cart"], ink, line)
			var hub := c + Vector2(-13, 9) * u
			item.draw_arc(hub, 10.5 * u, 0.0, TAU, 28, ink, 2.6 * u, true)
			for k in 4:
				var way := Vector2.from_angle(PI * k / 4.0) * 12.5 * u
				item.draw_line(hub - way, hub + way, ink, 1.8 * u, true)
		3:  # a long barn
			_house(item, c + Vector2(0, 5) * u, Vector2(46, 15) * u, 13.0 * u, pal["cart"], pal["mark2"], ink, line)
			item.draw_rect(Rect2(c + Vector2(-5, 3) * u, Vector2(10, 17) * u), ink)
		4:  # a standing stone on a rise
			item.draw_colored_polygon(PackedVector2Array([c + Vector2(-25, 19) * u, c + Vector2(-10, 9) * u, c + Vector2(9, 8) * u, c + Vector2(25, 19) * u]), pal["mark0"])
			var stone := PackedVector2Array([c + Vector2(-8, 12) * u, c + Vector2(-7, -14) * u, c + Vector2(0, -20) * u, c + Vector2(7, -11) * u, c + Vector2(8, 12) * u])
			item.draw_colored_polygon(stone, pal["panel"].lerp(pal["soft"], 0.3))
			stone.append(stone[0])
			item.draw_polyline(stone, ink, line, true)
		_:  # a wind pump
			for x in [-9.0, 9.0]:
				item.draw_line(c + Vector2(x, 21) * u, c + Vector2(0, -8) * u, ink, line, true)
			for y in [5.0, 13.0]:
				item.draw_line(c + Vector2(-y * 0.4 - 2.0, y) * u, c + Vector2(y * 0.4 + 2.0, y) * u, ink, 1.5 * u, true)
			for k in 8:
				var a := Vector2.from_angle(TAU * k / 8.0)
				item.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8) * u + a * 3.0 * u, c + Vector2(0, -8) * u + a.rotated(0.22) * 14.0 * u, c + Vector2(0, -8) * u + a.rotated(-0.22) * 14.0 * u]), pal["cart"])
			item.draw_circle(c + Vector2(0, -8) * u, 3.0 * u, ink, true, -1.0, true)


static func _house(item: CanvasItem, c: Vector2, dims: Vector2, rise: float, wall: Color, roof: Color, ink: Color, line: float) -> void:
	var r := Rect2(c - dims / 2.0 + Vector2(0, dims.y * 0.25), dims)
	item.draw_rect(r, wall)
	item.draw_rect(r, ink, false, line)
	var top := PackedVector2Array([r.position + Vector2(-3, 0), r.position + Vector2(dims.x * 0.16, -rise), r.position + Vector2(dims.x * 0.84, -rise), r.position + Vector2(dims.x + 3, 0)])
	item.draw_colored_polygon(top, roof)
	top.append(top[0])
	item.draw_polyline(top, ink, line, true)
