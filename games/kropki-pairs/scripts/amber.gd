extends RefCounted
## Beads, dots, silver ends and the signs on the keys: the same on the board, in the row of ten, in
## the books and in the "?" sheet. The beads are pictures made by dev/make_beads.py.

const P = preload("res://scripts/palette.gd")
const CLOUDY := [preload("res://assets/beads/raw_0.png"), preload("res://assets/beads/raw_1.png"), preload("res://assets/beads/raw_2.png")]
const CLEAR := [preload("res://assets/beads/lit_0.png"), preload("res://assets/beads/lit_1.png"), preload("res://assets/beads/lit_2.png"),
	preload("res://assets/beads/lit_3.png"), preload("res://assets/beads/lit_4.png"), preload("res://assets/beads/lit_5.png")]
const PEARL := preload("res://assets/beads/pearl.png")
const JET := preload("res://assets/beads/jet.png")
const PEN := 3.0


static var _glow: GradientTexture2D


## The light a clear bead throws on the slate.
static func _halo() -> GradientTexture2D:
	if _glow == null:
		_glow = GradientTexture2D.new()
		_glow.width = 128
		_glow.height = 128
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.gradient = Gradient.new()
		_glow.gradient.offsets = PackedFloat32Array([0.0, 0.66, 1.0])
		_glow.gradient.colors = PackedColorArray([Color(P.GOLD, 0.55), Color(P.GOLD, 0.42), Color(P.GOLD, 0.0)])
	return _glow


## One bead; `light` goes from 0, cloudy, to 1, clear. `seed` picks its looks.
static func bead(on: CanvasItem, c: Vector2, r: float, light: float, seed: int) -> void:
	var box := Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0)
	if light > 0.0:
		var wide := r * 1.36
		on.draw_texture_rect(_halo(), Rect2(c - Vector2(wide, wide), Vector2(wide, wide) * 2.0), false, Color(1, 1, 1, light))
	if light < 1.0:
		on.draw_texture_rect(CLOUDY[posmod(seed * 7, 3)], box, false)
	if light > 0.0:
		on.draw_texture_rect(CLEAR[posmod(seed * 5 + seed / 6, 6)], box, false, Color(1, 1, 1, light))


## "w" a pearl, "b" a jet.
static func dot(on: CanvasItem, kind: String, c: Vector2, r: float) -> void:
	on.draw_texture_rect(PEARL if kind == "w" else JET, Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), false)


## A dot that is not there: these two numbers would need one.
static func missing(on: CanvasItem, c: Vector2, r: float) -> void:
	for k in 6:
		on.draw_arc(c, r, TAU * k / 6.0, TAU * k / 6.0 + 0.62, 5, P.MISSING, maxf(1.6, r * 0.3), true)


## Silver ends at both sides of a bead that cannot move.
static func clasp(on: CanvasItem, c: Vector2, r: float) -> void:
	for side in [-1.0, 1.0]:
		var box := StyleBoxFlat.new()
		box.bg_color = P.SILVER
		box.border_color = P.TRAY_EDGE
		box.set_border_width_all(1)
		box.set_corner_radius_all(int(r * 0.14))
		var wide := maxf(4.0, r * 0.2)
		on.draw_style_box(box, Rect2(c + Vector2(side * r * 0.93 - wide * 0.5, -r * 0.42), Vector2(wide, r * 0.84)))


## The player's knot, in the upper right corner of a bead.
static func knot(on: CanvasItem, c: Vector2, r: float) -> void:
	on.draw_circle(c, r, P.TRAY_EDGE, true, -1.0, true)
	draw_knot(on, c, r * 0.8, P.SILVER, maxf(1.6, r * 0.2))


static func draw_knot(on: CanvasItem, c: Vector2, r: float, ink: Color, pen: float) -> void:
	for side in [-1.0, 1.0]:
		var loop := PackedVector2Array()
		for i in 15:
			var t := TAU * i / 14.0
			loop.append(c + Vector2(side * r * 0.42 * (1.0 - cos(t)), r * 0.42 * sin(t) - r * 0.18 * (1.0 - cos(t))))
		on.draw_polyline(loop, ink, pen, true)
		on.draw_line(c, c + Vector2(side * r * 0.5, r * 0.72), ink, pen, true)


## One board in the row of ten or in a book: clear when done, half clear when begun, cloudy when open.
static func mark(on: CanvasItem, name: String, c: Vector2, u: float, seed: int) -> void:
	var r := u * 0.5
	if name.begins_with("here"):
		on.draw_arc(c, r + 4.0, 0, TAU, 40, P.ACCENT, 3.0, true)
	match name.trim_prefix("here_"):
		"done":
			on.draw_texture_rect(CLEAR[posmod(seed * 5 + seed / 6, 6)], Rect2(c - Vector2(r, r), Vector2(u, u)), false)
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.42, 0), c + Vector2(-r * 0.1, r * 0.34), c + Vector2(r * 0.44, -r * 0.34)]), P.DIGIT, maxf(2.0, r * 0.2), true)
		"begun":
			on.draw_texture_rect(CLOUDY[posmod(seed, 3)], Rect2(c - Vector2(r, r), Vector2(u, u)), false)
			var half: Texture2D = CLEAR[posmod(seed * 5 + seed / 6, 6)]
			on.draw_texture_rect_region(half, Rect2(c - Vector2(r, 0), Vector2(u, r)), Rect2(0, half.get_height() * 0.5, half.get_width(), half.get_height() * 0.5))
		_:
			on.draw_texture_rect(CLOUDY[posmod(seed, 3)], Rect2(c - Vector2(r, r), Vector2(u, u)), false)


static func sign(on: CanvasItem, kind: String, c: Vector2, r: float, ink: Color) -> void:
	match kind:
		"undo":
			var arc := PackedVector2Array()
			for i in 25:
				arc.append(c + Vector2.from_angle(deg_to_rad(200.0 + 250.0 * i / 24.0)) * r * 0.72)
			on.draw_polyline(arc, ink, PEN, true)
			for turn in [0.75, -0.75]:
				on.draw_line(arc[0], arc[0] + (arc[3] - arc[0]).normalized().rotated(turn) * r * 0.62, ink, PEN, true)
		"hint":
			on.draw_arc(c + Vector2(0, -r * 0.2), r * 0.62, deg_to_rad(125), deg_to_rad(415), 28, ink, PEN, true)
			for i in 2:
				var y := c.y + r * (0.52 + 0.3 * i)
				on.draw_line(Vector2(c.x - r * (0.34 - 0.1 * i), y), Vector2(c.x + r * (0.34 - 0.1 * i), y), ink, PEN, true)
		"menu":
			for i in 3:
				on.draw_line(c + Vector2(-r * 0.8, r * 0.6 * (i - 1)), c + Vector2(r * 0.8, r * 0.6 * (i - 1)), ink, PEN, true)
		"knot":
			draw_knot(on, c - Vector2(0, r * 0.1), r * 1.05, ink, PEN)
