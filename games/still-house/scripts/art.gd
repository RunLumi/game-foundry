extends RefCounted
## What lies on the plan, drawn by code: floorboards, screens, marks, the wind and a feather. No picture files,
## so it is sharp at every size.

const EDGE := Color("#1C2B33")


## Floorboards: a ground and a few joints, along or across, the same every time for the same room.
static func boards(ci: CanvasItem, r: Rect2, ground: Color, across: bool, plank: float) -> void:
	ci.draw_rect(r, ground)
	var joint := Color(0, 0, 0, 0.10)
	var n := int((r.size.y if across else r.size.x) / plank)
	for k in range(1, n):
		if across:
			ci.draw_line(r.position + Vector2(0, k * plank), r.position + Vector2(r.size.x, k * plank), joint, 1.0)
		else:
			ci.draw_line(r.position + Vector2(k * plank, 0), r.position + Vector2(k * plank, r.size.y), joint, 1.0)


## A screen seen from above: a dark lacquered panel with a lattice, a light edge and a shadow to one side.
static func screen(ci: CanvasItem, r: Rect2, fill: Color, lattice: Color, k: float = 1.0) -> void:
	var box := r.grow(-r.size.x * (0.08 + 0.30 * (1.0 - k)))
	ci.draw_rect(Rect2(box.position + Vector2(2, 3), box.size), Color(0, 0, 0, 0.30))
	ci.draw_rect(box, fill)
	var t := maxf(1.5, box.size.x * 0.045)
	for f in [1.0 / 3.0, 2.0 / 3.0]:
		ci.draw_line(box.position + Vector2(box.size.x * f, 0), box.position + Vector2(box.size.x * f, box.size.y), Color(lattice, 0.75), t)
		ci.draw_line(box.position + Vector2(0, box.size.y * f), box.position + Vector2(box.size.x, box.size.y * f), Color(lattice, 0.75), t)
	ci.draw_rect(box, lattice, false, maxf(2.0, box.size.x * 0.06))
	ci.draw_rect(box.grow(1.0), EDGE, false, 1.5)


## The player's mark "this stays open": a ring. `own` false: the faint dot the game draws beside a screen.
static func dot(ci: CanvasItem, c: Vector2, r: float, ink: Color, own: bool) -> void:
	if own:
		ci.draw_arc(c, r, 0, TAU, 28, Color(0, 0, 0, 0.55) if ink.get_luminance() > 0.5 else Color(1, 1, 1, 0.55), maxf(2.5, r * 0.38) + 3.0, true)
		ci.draw_arc(c, r, 0, TAU, 28, ink, maxf(2.5, r * 0.38), true)
	else:
		ci.draw_circle(c, r * 0.42, Color(ink, 0.42), true, -1.0, true)


## A wind from a to b: a wavy white line with a dark edge and a curl at its end. `phase` makes it drift.
static func wind(ci: CanvasItem, a: Vector2, b: Vector2, light: Color, dark: Color, phase: float, wide: float) -> void:
	var along := b - a
	var length := along.length()
	if length < 1.0:
		return
	var dir := along / length
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array()
	var n := maxi(8, int(length / 6.0))
	for i in n + 1:
		var f := float(i) / n
		var fade := minf(1.0, minf(f, 1.0 - f) * 6.0)
		pts.append(a + dir * length * f + side * sin(f * length / 22.0 - phase) * wide * 0.8 * fade)
	var end := pts[pts.size() - 1]
	for i in range(1, 9):  # the curl
		var ang := float(i) / 8.0 * PI * 1.5
		pts.append(end + dir * sin(ang) * wide * 1.8 + side * (1.0 - cos(ang)) * wide * 1.8)
	ci.draw_polyline(pts, Color(dark, 0.80), wide + 2.5, true)
	ci.draw_polyline(pts, light, wide, true)


## Lines across a square of floor that is shut in.
static func hatch(ci: CanvasItem, r: Rect2, color: Color) -> void:
	var s := r.size.x
	for k in [0.25, 0.5, 0.75]:
		ci.draw_line(r.position + Vector2(s * k, 0), r.position + Vector2(0, s * k), color, 2.0, true)
		ci.draw_line(r.position + Vector2(s, s * k), r.position + Vector2(s * k, s), color, 2.0, true)
	ci.draw_line(r.position + Vector2(s, 0), r.position + Vector2(0, s), color, 2.0, true)


## A ring round something the hint points at.
static func ring(ci: CanvasItem, c: Vector2, r: float) -> void:
	ci.draw_arc(c, r, 0, TAU, 40, EDGE, 6.0, true)
	ci.draw_arc(c, r, 0, TAU, 40, Color.WHITE, 3.0, true)


## A frame round a room or a line the hint points at.
static func band(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, EDGE, false, 7.0)
	ci.draw_rect(r, Color.WHITE, false, 3.5)


## A small feather lying at c, `r` long: what a still house lets fall. `turn` in radians.
static func feather(ci: CanvasItem, c: Vector2, r: float, turn: float) -> void:
	ci.draw_set_transform(c, turn)
	var vane := PackedVector2Array()
	for i in 13:
		var f := float(i) / 12.0
		vane.append(Vector2(lerpf(-r, r * 0.8, f), -sin(f * PI) * r * 0.34))
	for i in 13:
		var f := 1.0 - float(i) / 12.0
		vane.append(Vector2(lerpf(-r, r * 0.8, f), sin(f * PI) * r * 0.26))
	ci.draw_colored_polygon(vane, Color.WHITE)
	var closed := vane.duplicate()
	closed.append(vane[0])
	ci.draw_polyline(closed, EDGE, maxf(1.5, r * 0.09), true)
	ci.draw_line(Vector2(-r * 1.25, 0), Vector2(r * 0.8, 0), EDGE, maxf(1.5, r * 0.09), true)
	for f in [-0.5, -0.1, 0.3]:
		ci.draw_line(Vector2(r * f, 0), Vector2(r * (f + 0.18), -r * 0.2), Color(EDGE, 0.5), 1.2, true)
	ci.draw_set_transform(Vector2.ZERO)
