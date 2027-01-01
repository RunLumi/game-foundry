extends RefCounted
## Everything drawn by hand: clay and glazed tiles, their relief, the signs on the keys. The same
## on the board, in the row of ten, in the books and in the "?" sheet.

const P = preload("res://scripts/palette.gd")
const PEN := 3.0


## One square of a cage. `open` says for top, right, bottom, left whether the cage goes on there.
static func tile(on: CanvasItem, r: Rect2, open: Array, fill: Color, gap: float, radius: float) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.corner_radius_top_left = 0 if open[0] or open[3] else int(radius)
	box.corner_radius_top_right = 0 if open[0] or open[1] else int(radius)
	box.corner_radius_bottom_right = 0 if open[2] or open[1] else int(radius)
	box.corner_radius_bottom_left = 0 if open[2] or open[3] else int(radius)
	var from := r.position + Vector2(0.0 if open[3] else gap, 0.0 if open[0] else gap)
	var to := r.end - Vector2(0.0 if open[1] else gap, 0.0 if open[2] else gap)
	on.draw_style_box(box, Rect2(from, to - from))


## An inner corner: the cage goes on at both sides, but not across the corner.
static func inner_corner(on: CanvasItem, r: Rect2, right: bool, below: bool, gap: float) -> void:
	on.draw_rect(Rect2(Vector2(r.end.x - gap if right else r.position.x, r.end.y - gap if below else r.position.y), Vector2(gap, gap)), P.GROUT)


## Grains in dry clay, always the same for the same square.
static func grain(on: CanvasItem, r: Rect2, seed: int) -> void:
	for i in 7:
		var x := fposmod(sin(seed * 12.9898 + i * 78.233) * 43758.5453, 1.0)
		var y := fposmod(sin(seed * 39.3467 + i * 11.135) * 24634.6345, 1.0)
		on.draw_circle(r.position + Vector2(0.1 + 0.8 * x, 0.1 + 0.8 * y) * r.size, 0.8 + 0.5 * y, Color(P.CLAY_GRAIN, 0.55))


## The raised pattern of a glaze; each glaze has its own, so fired cages differ without color.
static func relief(on: CanvasItem, c: Vector2, u: float, kind: int, ink: Color) -> void:
	var w := maxf(1.2, u * 0.07)
	match kind % 6:
		0:  # leaves
			for k in 4:
				var a := TAU * k / 4.0 + PI / 4.0
				var tip := c + Vector2.from_angle(a) * u
				var side := Vector2.from_angle(a).orthogonal() * u * 0.32
				var mid := c.lerp(tip, 0.55)
				on.draw_polyline(PackedVector2Array([c, mid + side, tip, mid - side, c]), ink, w, true)
		1:  # sun
			on.draw_arc(c, u * 0.45, 0, TAU, 28, ink, w, true)
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0)
				on.draw_line(c + d * u * 0.62, c + d * u * 0.98, ink, w, true)
		2:  # waves
			for k in 3:
				var line := PackedVector2Array()
				for i in 17:
					line.append(c + Vector2((i / 8.0 - 1.0) * u, (k - 1) * u * 0.55 + sin(i * PI / 4.0) * u * 0.16))
				on.draw_polyline(line, ink, w, true)
		3:  # rosette
			for k in 6:
				on.draw_arc(c + Vector2.from_angle(TAU * k / 6.0) * u * 0.5, u * 0.42, 0, TAU, 20, ink, w, true)
		4:  # lozenge
			for s in [1.0, 0.55]:
				on.draw_polyline(PackedVector2Array([c + Vector2(0, -u * s), c + Vector2(u * s, 0), c + Vector2(0, u * s), c + Vector2(-u * s, 0), c + Vector2(0, -u * s)]), ink, w, true)
		_:  # star
			var star := PackedVector2Array()
			for k in 17:
				star.append(c + Vector2.from_angle(TAU * k / 16.0) * u * (0.95 if k % 2 == 0 else 0.5))
			on.draw_polyline(star, ink, w, true)


## One small tile for a board: glazed when done, half fired when begun, dry clay when open.
static func mark(on: CanvasItem, name: String, c: Vector2, u: float, seed: int) -> void:
	var r := Rect2(c - Vector2(u, u) * 0.5, Vector2(u, u))
	if name.begins_with("here"):
		on.draw_rect(r.grow(5.0), P.EMBER, false, 3.0)
	on.draw_rect(r.grow(1.5), P.GROUT)
	on.draw_rect(r, P.CLAY[0])
	match name.trim_prefix("here_"):
		"done":
			var glaze: Color = P.GLAZES[posmod(seed * 5 + 1, 6)]
			on.draw_rect(r, glaze)
			relief(on, c, u * 0.3, posmod(seed * 5 + 1, 6), Color(P.GROUT, 0.75))
			gloss(on, r, 1.0)
		"begun":
			on.draw_colored_polygon(PackedVector2Array([r.position + Vector2(0, u), r.end, r.position + Vector2(u, 0)]), P.HEAT)


## Light on glaze: a band across the upper left corner.
static func gloss(on: CanvasItem, r: Rect2, strength: float) -> void:
	var p := r.position
	var s := r.size.x
	on.draw_colored_polygon(PackedVector2Array([p + Vector2(s * 0.08, s * 0.08), p + Vector2(s * 0.42, s * 0.08), p + Vector2(s * 0.08, s * 0.42)]), Color(1, 1, 1, 0.42 * strength))


static func sign(on: CanvasItem, kind: String, c: Vector2, r: float, ink: Color) -> void:
	match kind:
		"undo", "restart":
			var way := 1.0 if kind == "undo" else -1.0
			var from := deg_to_rad(200.0 if kind == "undo" else -20.0)
			var arc := PackedVector2Array()
			for i in 25:
				arc.append(c + Vector2.from_angle(from + way * deg_to_rad(250.0 if kind == "undo" else 300.0) * i / 24.0) * r * 0.72)
			on.draw_polyline(arc, ink, PEN, true)
			var tip := arc[0]
			for turn in [0.75, -0.75]:
				on.draw_line(tip, tip + (arc[3] - arc[0]).normalized().rotated(turn) * r * 0.62, ink, PEN, true)
		"hint":
			on.draw_arc(c + Vector2(0, -r * 0.2), r * 0.62, deg_to_rad(125), deg_to_rad(415), 28, ink, PEN, true)
			for i in 2:
				var y := c.y + r * (0.52 + 0.3 * i)
				on.draw_line(Vector2(c.x - r * (0.34 - 0.1 * i), y), Vector2(c.x + r * (0.34 - 0.1 * i), y), ink, PEN, true)
		"menu":
			for i in 3:
				on.draw_line(c + Vector2(-r * 0.8, r * 0.6 * (i - 1)), c + Vector2(r * 0.8, r * 0.6 * (i - 1)), ink, PEN, true)
		"notes":
			var tip := c + Vector2(-r * 0.75, r * 0.75)
			var a := c + Vector2(-r * 0.62, r * 0.2)
			var b := c + Vector2(-r * 0.2, r * 0.62)
			var over := Vector2(r * 0.85, -r * 0.85)
			on.draw_polyline(PackedVector2Array([tip, a, a + over, b + over, b, tip]), ink, PEN, true)
			on.draw_line(a, b, ink, PEN, true)
		"erase":
			on.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.95, 0), c + Vector2(-r * 0.4, -r * 0.62), c + Vector2(r * 0.9, -r * 0.62), c + Vector2(r * 0.9, r * 0.62), c + Vector2(-r * 0.4, r * 0.62), c + Vector2(-r * 0.95, 0)]), ink, PEN, true)
			for d in [Vector2(1, 1), Vector2(1, -1)]:
				on.draw_line(c + Vector2(r * 0.25, 0) - d * r * 0.26, c + Vector2(r * 0.25, 0) + d * r * 0.26, ink, PEN, true)
