extends RefCounted
## Everything drawn by hand that appears in more than one place: dabs of paint, the note on a square that
## stays empty, the signs on the keys, and how far a board is.

const P = preload("res://scripts/palette.gd")
const PEN := 3.0


## A dab of paint that fills its square; no two neighbours look quite alike.
static func dab(on: CanvasItem, box: Rect2, cell: int, ink: Color = P.DAB) -> void:
	var u := box.size.x
	var style := StyleBoxFlat.new()
	style.bg_color = ink
	for corner in 4:
		style.set_corner_radius(corner, int(u * (0.10 + 0.07 * ((cell * 7 + corner * 5) % 4))))
	on.draw_style_box(style, box.grow(-maxf(0.5, u * 0.035)))
	if u < 17.0:
		return
	var lift := 0.1 * ((cell * 3) % 3)
	for stripe in 2:
		var y := box.position.y + u * (0.27 + lift + 0.28 * stripe)
		var from := box.position.x + u * (0.2 + 0.08 * ((cell + stripe) % 3))
		on.draw_line(Vector2(from, y), Vector2(box.end.x - u * (0.2 + 0.1 * ((cell + stripe * 2) % 2)), y - u * 0.03),
			ink.lightened(0.16) if stripe == 0 else ink.darkened(0.12), maxf(1.5, u * 0.07), true)


## "Stays empty": a small cross in pencil; `faint` for squares that explain themselves.
static func note(on: CanvasItem, c: Vector2, u: float, faint: bool = false, ink: Color = P.NOTE) -> void:
	if faint:
		on.draw_circle(c, maxf(1.5, u * 0.07), Color(ink, 0.55), true, -1.0, true)
		return
	var r := u * 0.19
	for d in [Vector2(1, 1), Vector2(1, -1)]:
		on.draw_line(c - d * r, c + d * r, ink, maxf(2.0, u * 0.08), true)


static func tick(on: CanvasItem, c: Vector2, u: float, ink: Color) -> void:
	on.draw_polyline(PackedVector2Array([c + Vector2(-0.45, 0.02) * u, c + Vector2(-0.12, 0.36) * u, c + Vector2(0.46, -0.34) * u]), ink, 2.5, true)


## "done" a filled disc with a tick, "begun" half a disc, "open" a ring.
static func mark(on: CanvasItem, kind: String, c: Vector2, r: float) -> void:
	if kind == "done":
		on.draw_circle(c, r, P.LEAD, true, -1.0, true)
		tick(on, c, r * 1.1, P.ON_LEAD)
		return
	on.draw_circle(c, r, P.PAPER_CARD, true, -1.0, true)
	on.draw_arc(c, r - 1.0, 0.0, TAU, 32, P.MUTED, 2.0, true)
	if kind == "begun":
		var half := PackedVector2Array()
		for i in 17:
			half.append(c + Vector2.from_angle(PI * (0.5 + i / 16.0)) * (r - 1.0))
		on.draw_colored_polygon(half, P.LEAD)


static func sign(on: CanvasItem, kind: String, c: Vector2, r: float, ink: Color) -> void:
	match kind:
		"brush":
			on.draw_line(c + Vector2(0.85, -0.85) * r, c + Vector2(-0.1, 0.1) * r, ink, PEN * 1.3, true)
			on.draw_colored_polygon(PackedVector2Array([c + Vector2(-0.3, -0.15) * r, c + Vector2(0.15, 0.3) * r, c + Vector2(-0.3, 0.8) * r, c + Vector2(-0.95, 0.95) * r, c + Vector2(-0.75, 0.3) * r]), ink)
		"note":
			for d in [Vector2(1, 1), Vector2(1, -1)]:
				on.draw_line(c - d * r * 0.55, c + d * r * 0.55, ink, PEN * 1.2, true)
			on.draw_rect(Rect2(c - Vector2.ONE * r * 0.98, Vector2.ONE * r * 1.96), ink, false, 2.0)
		"closer":
			on.draw_arc(c + Vector2(-0.18, -0.18) * r, r * 0.62, 0.0, TAU, 32, ink, PEN, true)
			on.draw_line(c + Vector2(0.28, 0.28) * r, c + Vector2(0.92, 0.92) * r, ink, PEN * 1.4, true)
			on.draw_line(c + Vector2(-0.48, -0.18) * r, c + Vector2(0.12, -0.18) * r, ink, PEN * 0.8, true)
			on.draw_line(c + Vector2(-0.18, -0.48) * r, c + Vector2(-0.18, 0.12) * r, ink, PEN * 0.8, true)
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
