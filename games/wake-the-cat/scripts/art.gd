extends RefCounted
## Everything in a room, cut from paper: flat shapes with a thin dark edge. `c` is the middle of the square, `s` its
## side. `lit` goes from 0 (in the dark) to 1 (in the light). No picture files, so it is sharp at every size.

const EDGE := Color("#2B1830")
const GINGER := Color("#F08A3C")
const STRIPE := Color("#C95F1F")
const CREAM := Color("#FFE9CC")
const PINK := Color("#F2A0A0")
const LEAF := Color("#5DA06A")
const PETALS := [Color("#FF7E6B"), Color("#FFC2D4"), Color("#FFE07A")]
const POT := Color("#C8643F")
const WOOD := Color("#B98252")
const WOOD_DARK := Color("#8A5A36")
const CLOTH := Color("#7FB3C8")
const SILVER := Color("#EAF4FA")
const BRASS := Color("#F0BE55")
const IRON := Color("#8D93A8")
const DARK := Color("#4A4470")  # what the dark does to a colour


static var fine := 28  # points of an oval; the pictures outside the game use more


static func dim(color: Color, lit: float) -> Color:
	return color.lerp(color * Color(0.62, 0.60, 0.86), 1.0 - lit)


static func oval(c: Vector2, rx: float, ry: float, turn: float = 0.0, from: float = 0.0, to: float = TAU) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := fine
	for i in n:
		var a := from + (to - from) * i / float(n if is_equal_approx(to - from, TAU) else n - 1)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry).rotated(turn))
	return pts


## A line with round ends.
static func pen(ci: CanvasItem, pts: PackedVector2Array, color: Color, w: float) -> void:
	ci.draw_polyline(pts, color, w, true)
	for p in [pts[0], pts[-1]]:
		ci.draw_circle(p, w * 0.5, color, true, -1.0, true)


## A smooth line through the points.
static func bent(pts: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in pts.size() - 1:
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[i + 1]
		var d: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		for k in 8:
			out.append(b.cubic_interpolate(c, a, d, k / 8.0))
	out.append(pts[-1])
	return out


static func cut(ci: CanvasItem, pts: PackedVector2Array, fill: Color, w: float, edge: Color = EDGE) -> void:
	ci.draw_colored_polygon(pts, fill)
	var ring := pts.duplicate()
	ring.append(pts[0])
	ci.draw_polyline(ring, edge, w, true)


static func slab(ci: CanvasItem, r: Rect2, fill: Color, radius: float, w: float) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(int(radius))
	b.border_color = EDGE
	b.set_border_width_all(maxi(1, roundi(w)))
	ci.draw_style_box(b, r)


static func shadow(ci: CanvasItem, c: Vector2, s: float) -> void:
	ci.draw_colored_polygon(oval(c + Vector2(0.03, 0.09) * s, 0.36 * s, 0.32 * s), Color(0.06, 0.03, 0.12, 0.28))


# ── who lives here ──────────────────────────────────────────────────────────
## Curled up in the dark; up, with open eyes, in the light. `small` is a kitten.
static func cat(ci: CanvasItem, c: Vector2, s: float, lit: float, small: bool = false) -> void:
	shadow(ci, c, s)
	var w := maxf(1.2, s * 0.028)
	var k := s * (0.84 if small else 1.0)
	var coat := dim(Color("#B4BACC") if small else GINGER, lit)
	var stripe := dim(Color("#7E849E") if small else STRIPE, lit)
	var cream := dim(CREAM, lit)
	var up := smoothstep(0.35, 1.0, lit)
	# The tail: round the body, then up in the air.
	var tail_down: Array = [Vector2(0.24, 0.10), Vector2(0.33, 0.24), Vector2(0.12, 0.37), Vector2(-0.16, 0.34)]
	var tail_up: Array = [Vector2(0.18, 0.24), Vector2(0.36, 0.20), Vector2(0.39, -0.04), Vector2(0.29, -0.22)]
	var tail: Array = []
	for i in 4:
		tail.append(c + (tail_down[i] as Vector2).lerp(tail_up[i], up) * k)
	if up >= 0.5:
		_tail(ci, tail, k, coat, stripe, w)
	cut(ci, oval(c + Vector2(0.02, 0.06 + 0.06 * up) * k, lerpf(0.36, 0.25, up) * k, lerpf(0.29, 0.27, up) * k), coat, w)
	for i in 3:
		var x := lerpf(0.06 + i * 0.10, -0.10 + i * 0.10, up)
		ci.draw_polyline(bent([c + Vector2(x, -0.17 + 0.03 * i + up * 0.14) * k, c + Vector2(x + 0.03, -0.09 + 0.03 * i + up * 0.16) * k]), stripe, w * 2.0, true)
	if up >= 0.5:
		cut(ci, oval(c + Vector2(0, 0.20) * k, 0.13 * k, 0.13 * k), cream, w * 0.5, cream)
		for side in [-1.0, 1.0]:
			cut(ci, oval(c + Vector2(side * 0.09, 0.36) * k, 0.075 * k, 0.05 * k), cream, w)
	else:
		_tail(ci, tail, k, coat, stripe, w)
	head(ci, c + Vector2(-0.13, 0.04).lerp(Vector2(0.0, -0.13), up) * k, k, w, coat, stripe, lit)


## The face alone, for a cat of size `k`; also the icon.
static func head(ci: CanvasItem, h: Vector2, k: float, w: float, coat: Color, stripe: Color, lit: float) -> void:
	var up := smoothstep(0.35, 1.0, lit)
	var cream := dim(CREAM, lit)
	for side in [-1.0, 1.0]:
		cut(ci, PackedVector2Array([h + Vector2(side * 0.05, -0.13) * k, h + Vector2(side * 0.19, -0.27) * k, h + Vector2(side * 0.20, -0.05) * k]), coat, w)
		ci.draw_colored_polygon(PackedVector2Array([h + Vector2(side * 0.09, -0.13) * k, h + Vector2(side * 0.17, -0.21) * k, h + Vector2(side * 0.175, -0.10) * k]), dim(PINK, lit))
	cut(ci, oval(h, 0.215 * k, 0.175 * k), coat, w)
	ci.draw_colored_polygon(oval(h + Vector2(0, 0.075) * k, 0.10 * k, 0.07 * k), cream)
	for i in [-1, 0, 1]:
		pen(ci, PackedVector2Array([h + Vector2(i * 0.05, -0.150 + absi(i) * 0.012) * k, h + Vector2(i * 0.042, -0.10 - absi(i) * 0.008) * k]), stripe, w * 1.6)
	for side in [-1.0, 1.0]:
		var e: Vector2 = h + Vector2(side * 0.095, -0.01) * k
		if up < 0.5:
			pen(ci, oval(e + Vector2(0, -0.01) * k, 0.045 * k, 0.03 * k, 0.0, 0.2, PI - 0.2), EDGE, w * 1.4)
		else:
			cut(ci, oval(e, 0.05 * k, 0.055 * k), Color("#C9E86A"), w)
			ci.draw_colored_polygon(oval(e, 0.02 * k, 0.045 * k), EDGE)
			ci.draw_circle(e + Vector2(0.012, -0.018) * k, 0.012 * k, Color.WHITE)
		for y in [0.05, 0.085]:
			ci.draw_line(h + Vector2(side * 0.10, y) * k, h + Vector2(side * 0.27, y + (y - 0.065) * 1.4) * k, Color(EDGE, 0.75), maxf(1.0, w * 0.6), true)
	ci.draw_colored_polygon(PackedVector2Array([h + Vector2(-0.025, 0.035) * k, h + Vector2(0.025, 0.035) * k, h + Vector2(0, 0.062) * k]), dim(Color("#C8524F"), lit))
	for side in [-1.0, 1.0]:
		pen(ci, oval(h + Vector2(side * 0.022, 0.075) * k, 0.022 * k, 0.022 * k, 0.0, 0.0, PI), EDGE, w)


static func _tail(ci: CanvasItem, pts: Array, k: float, coat: Color, stripe: Color, w: float) -> void:
	var line := bent(pts)
	ci.draw_polyline(line, EDGE, 0.115 * k + w * 2.0, true)
	ci.draw_circle(line[-1], 0.0575 * k + w, EDGE, true, -1.0, true)
	ci.draw_polyline(line, coat, 0.115 * k, true)
	ci.draw_circle(line[-1], 0.0575 * k, stripe, true, -1.0, true)


## A pot with a bud that opens in the light.
static func flowers(ci: CanvasItem, c: Vector2, s: float, lit: float, kind: int = 0) -> void:
	shadow(ci, c, s)
	var w := maxf(1.2, s * 0.028)
	var open := smoothstep(0.2, 1.0, lit)
	for side in [-1.0, 1.0]:
		cut(ci, oval(c + Vector2(side * 0.17, 0.10) * s, 0.15 * s, 0.065 * s, side * -0.5), dim(LEAF, lit), w)
	cut(ci, PackedVector2Array([c + Vector2(-0.17, 0.17) * s, c + Vector2(0.17, 0.17) * s, c + Vector2(0.12, 0.40) * s, c + Vector2(-0.12, 0.40) * s]), dim(POT, lit), w)
	slab(ci, Rect2(c + Vector2(-0.20, 0.13) * s, Vector2(0.40, 0.09) * s), dim(POT.lightened(0.12), lit), 0.03 * s, w)
	var head := c + Vector2(0, -0.10) * s
	ci.draw_line(c + Vector2(0, 0.14) * s, head, dim(LEAF.darkened(0.25), lit), w * 2.2, true)
	var petal: Color = dim(PETALS[kind % PETALS.size()], lit)
	if open < 0.5:
		cut(ci, oval(head + Vector2(0, -0.03) * s, 0.085 * s, 0.15 * s), petal, w)
		cut(ci, PackedVector2Array([head + Vector2(-0.09, 0.0) * s, head + Vector2(0, 0.13) * s, head + Vector2(0.09, 0.0) * s, head + Vector2(0, 0.05) * s]), dim(LEAF, lit), w)
		return
	for i in 7:
		var a := TAU * i / 7.0 - PI / 2.0
		cut(ci, oval(head + Vector2.from_angle(a) * 0.15 * s * open, 0.115 * s * open, 0.075 * s, a), petal, w)
	cut(ci, oval(head, 0.085 * s, 0.085 * s), Color("#FFF3C4") if kind % 3 != 2 else Color("#B5652A"), w)


## A cradle. In the light the baby is awake, and says so.
static func baby(ci: CanvasItem, c: Vector2, s: float, lit: float) -> void:
	shadow(ci, c, s)
	var w := maxf(1.2, s * 0.028)
	var hat := dim(Color("#F6D365"), 0.8)
	for x in [-0.31, 0.31]:
		ci.draw_polyline(oval(c + Vector2(x, 0.0) * s, 0.05 * s, 0.40 * s, 0.0, -PI / 2.0 if x > 0 else PI / 2.0, PI / 2.0 if x > 0 else PI * 1.5), dim(WOOD_DARK, lit), w * 2.4, true)
	slab(ci, Rect2(c + Vector2(-0.27, -0.36) * s, Vector2(0.54, 0.72) * s), dim(WOOD, lit), 0.16 * s, w)
	slab(ci, Rect2(c + Vector2(-0.21, -0.30) * s, Vector2(0.42, 0.60) * s), dim(CREAM, lit), 0.13 * s, w)
	var head := c + Vector2(0, -0.13) * s
	cut(ci, oval(head, 0.135 * s, 0.13 * s), dim(Color("#F3C39B"), lit), w)
	cut(ci, oval(head, 0.137 * s, 0.132 * s, 0.0, PI, TAU), hat, w)
	for side in [-1.0, 1.0]:
		var e: Vector2 = head + Vector2(side * 0.055, 0.025) * s
		if lit < 0.5:
			ci.draw_polyline(oval(e, 0.028 * s, 0.02 * s, 0.0, 0.1, PI - 0.1), EDGE, w, true)
		else:
			ci.draw_circle(e, 0.02 * s, EDGE, true, -1.0, true)
	if lit >= 0.5:
		cut(ci, oval(head + Vector2(0, 0.085) * s, 0.04 * s, 0.032 * s), Color("#A8332B"), w)
	cut(ci, PackedVector2Array([c + Vector2(-0.21, 0.02) * s, c + Vector2(0.21, 0.02) * s, c + Vector2(0.21, 0.20) * s, c + Vector2(0.14, 0.30) * s, c + Vector2(-0.14, 0.30) * s, c + Vector2(-0.21, 0.20) * s]), dim(CLOTH, lit), w)
	moon(ci, c + Vector2(0, 0.16) * s, 0.075 * s, dim(Color("#FFF1B8"), 0.8))


static func moon(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	var pts := oval(c, r, r, 0.0, PI * 0.32, PI * 1.68)
	var inner := oval(c + Vector2(r * 0.42, 0), r * 0.78, r * 0.78, 0.0, PI * 0.40, PI * 1.60)
	inner.reverse()
	pts.append_array(inner)
	ci.draw_colored_polygon(pts, color)


# ── what stands there ───────────────────────────────────────────────────────
static func furniture(ci: CanvasItem, c: Vector2, s: float, kind: int, lit: float) -> void:
	shadow(ci, c, s)
	var w := maxf(1.2, s * 0.028)
	match kind % 5:
		0:  # an armchair
			var seat := dim(Color("#D9705A"), lit)
			slab(ci, Rect2(c + Vector2(-0.38, -0.36) * s, Vector2(0.76, 0.70) * s), seat.darkened(0.16), 0.16 * s, w)
			for x in [-0.38, 0.22]:
				slab(ci, Rect2(c + Vector2(x, -0.16) * s, Vector2(0.16, 0.50) * s), seat, 0.07 * s, w)
			slab(ci, Rect2(c + Vector2(-0.21, -0.12) * s, Vector2(0.42, 0.42) * s), seat.lightened(0.16), 0.08 * s, w)
		1:  # a round table with a cup
			cut(ci, oval(c, 0.38 * s, 0.38 * s), dim(WOOD, lit), w)
			ci.draw_arc(c, 0.30 * s, 0, TAU, 36, dim(WOOD_DARK, lit), w, true)
			cut(ci, oval(c + Vector2(0.06, 0.02) * s, 0.15 * s, 0.15 * s), dim(CREAM, lit), w)
			cut(ci, oval(c + Vector2(0.06, 0.02) * s, 0.09 * s, 0.09 * s), dim(Color("#7A4326"), lit), w)
		2:  # a chest
			slab(ci, Rect2(c + Vector2(-0.38, -0.30) * s, Vector2(0.76, 0.60) * s), dim(Color("#5E8F80"), lit), 0.05 * s, w)
			for x in [-0.22, 0.14]:
				slab(ci, Rect2(c + Vector2(x, -0.30) * s, Vector2(0.08, 0.60) * s), dim(WOOD_DARK, lit), 0.0, w)
			slab(ci, Rect2(c + Vector2(-0.06, -0.06) * s, Vector2(0.12, 0.13) * s), dim(BRASS, lit), 0.02 * s, w)
		3:  # books, left lying
			for row in [[-0.32, 0.14, 0.62, "#C7574F", 0.05], [-0.28, -0.05, 0.54, "#E8B94F", -0.04], [-0.24, -0.24, 0.50, "#5B86B5", 0.09]]:
				var at := c + Vector2(row[0], row[1]) * s
				var wide := Vector2(row[2], 0).rotated(row[4]) * s
				var tall := Vector2(0, 0.17).rotated(row[4]) * s
				cut(ci, PackedVector2Array([at, at + wide, at + wide + tall, at + tall]), dim(Color(row[3]), lit), w)
				ci.draw_line(at + wide * 0.12 + tall * 0.1, at + wide * 0.12 + tall * 0.9, dim(CREAM, lit), w * 1.6, true)
		4:  # a basket of wool
			cut(ci, oval(c, 0.37 * s, 0.35 * s), dim(Color("#D3A567"), lit), w)
			cut(ci, oval(c, 0.29 * s, 0.27 * s), dim(WOOD_DARK, lit), w)
			for b in [[-0.10, 0.05, "#E07A8B"], [0.10, 0.07, "#6FA8B8"], [0.01, -0.10, "#F0D27A"]]:
				var m := c + Vector2(b[0], b[1]) * s
				cut(ci, oval(m, 0.125 * s, 0.125 * s), dim(Color(b[2]), lit), w)
				ci.draw_arc(m + Vector2(-0.05, 0) * s, 0.10 * s, -0.9, 0.9, 10, Color(EDGE, 0.45), w * 0.8, true)
				ci.draw_arc(m + Vector2(-0.09, 0) * s, 0.10 * s, -0.7, 0.7, 10, Color(EDGE, 0.45), w * 0.8, true)


## "/" or "\" as a hand mirror with two bright sides. `nailed` cannot be moved: iron, with two nails.
static func mirror(ci: CanvasItem, c: Vector2, s: float, turn: float, nailed: bool = false, faint: float = 1.0) -> void:
	var w := maxf(1.2, s * 0.03)
	var along := Vector2.RIGHT.rotated(turn)
	var side := along.orthogonal()
	var half := 0.40 * s
	ci.draw_line(c - along * half + Vector2(0.02, 0.07) * s, c + along * half + Vector2(0.02, 0.07) * s, Color(0.06, 0.03, 0.12, 0.30 * faint), 0.17 * s, true)
	var frame := IRON if nailed else BRASS
	for ring in [[0.095, EDGE, half + w], [0.068, frame, half], [0.034, SILVER, half * 0.86]]:
		var t: float = ring[0] * s
		var l: float = ring[2]
		var pts := PackedVector2Array([c - along * l - side * t, c + along * l - side * t, c + along * l + side * t, c - along * l + side * t])
		ci.draw_colored_polygon(pts, Color(ring[1], faint))
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(ring[1], faint), 1.0, true)
	ci.draw_line(c - along * half * 0.5, c + along * half * 0.1, Color(1, 1, 1, faint), w * 1.2, true)
	for end in [-1.0, 1.0]:
		var p: Vector2 = c + along * half * end
		if nailed:
			ci.draw_circle(p, 0.095 * s, Color(EDGE, faint), true, -1.0, true)
			ci.draw_circle(p, 0.062 * s, Color(Color("#C4C9D8"), faint), true, -1.0, true)
			for a in [0.0, PI / 2.0]:
				ci.draw_line(p - Vector2.RIGHT.rotated(a) * 0.04 * s, p + Vector2.RIGHT.rotated(a) * 0.04 * s, Color(EDGE, faint), w * 0.8, true)
		else:
			ci.draw_circle(p, 0.082 * s, Color(EDGE, faint), true, -1.0, true)
			ci.draw_circle(p, 0.055 * s, Color(frame, faint), true, -1.0, true)


## Glass: one can see through it, and it has a window frame.
static func glass(ci: CanvasItem, c: Vector2, s: float, turn: float) -> void:
	var w := maxf(1.2, s * 0.03)
	var along := Vector2.RIGHT.rotated(turn)
	var side := along.orthogonal() * 0.075 * s
	var half := along * 0.42 * s
	var pts := PackedVector2Array([c - half - side, c + half - side, c + half + side, c - half + side])
	ci.draw_colored_polygon(pts, Color(0.72, 0.95, 1.0, 0.42))
	pts.append(pts[0])
	ci.draw_polyline(pts, EDGE, w * 2.2, true)
	ci.draw_polyline(pts, Color("#BFF0FF"), w * 1.1, true)
	for k in [-0.5, 0.0, 0.5]:
		ci.draw_line(c + half * k - side, c + half * k + side, Color("#BFF0FF"), w, true)


static func turn_of(kind: int) -> float:
	return -PI / 4.0 if kind == 1 else PI / 4.0
