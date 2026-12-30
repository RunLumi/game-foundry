extends RefCounted
## Every piece of furniture, drawn from above in the units of one floor square. Our own drawings;
## nothing is loaded. Each kind (rules.gd) has its own silhouette, and pieces of one kind that share
## a room get different `variant`s, so two sofas are never mistaken for each other.

const GAP := 0.045  # floor left free round a piece, in squares
const BLACK := Color("#15161A")
const IVORY := Color("#F6F0E0")
const FELT := Color("#A8372A")
const BRASS := Color("#D9B25A")
const MUSTARD := Color("#D59A2A")
const TERRACOTTA := Color("#B9603C")
const GREEN := Color("#3F7A4E")
const WALNUT := Color("#7A4E30")
const WALNUT_DARK := Color("#5C3820")
const OAK := Color("#93623C")
const MOSS := Color("#5C7D54")
const PLUM := Color("#7B4A63")
const BLUE := Color("#5F86A3")
const LINEN := Color("#F1ECE0")
const BRICK := Color("#BB5B3C")
const SPINES := [Color("#A8372A"), Color("#E0C27A"), Color("#2F5D73"), Color("#EDE4D0"), Color("#4F6F4A"), Color("#C77B3B"), Color("#6A4A6E")]

static var _boxes := {}


## A filled rounded rectangle, smooth at the edges.
static func rr(ci: CanvasItem, r: Rect2, c: Color, radius: float, edge := Color(0, 0, 0, 0), w := 0) -> void:
	var key := [c, int(radius), edge, w]
	var s: StyleBoxFlat = _boxes.get(key)
	if s == null:
		s = StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(int(radius))
		s.corner_detail = 8
		s.border_color = edge
		s.set_border_width_all(w)
		_boxes[key] = s
	ci.draw_style_box(s, r)


## Paints a piece whose anchor square starts at `o`; `u` is the side of a square. `lift` 0..1 raises
## it: the shadow falls further away.
static func paint(ci: CanvasItem, kind: int, variant: int, o: Vector2, u: float, lift := 0.0) -> void:
	var sh := Vector2(0.035, 0.055) * u * (1.0 + lift * 2.2)
	match kind:
		0:
			_piano(ci, o, u, sh)
		1:
			match variant % 4:
				0: _armchair(ci, o, u, sh)
				1: _plant(ci, o, u, sh)
				2: _stool(ci, o, u, sh)
				_: _lamp(ci, o, u, sh)
		2:
			match variant % 3:
				0: _sofa(ci, o, u, sh, MOSS)
				1: _gramophone(ci, o, u, sh)
				_: _table(ci, o, u, sh, Vector2(2, 1))
		3:
			match variant % 3:
				0: _bed(ci, o, u, sh)
				1: _bookcase(ci, o, u, sh, 2.0)
				_: _table(ci, o, u, sh, Vector2(1, 2))
		4:
			_table(ci, o, u, sh, Vector2(3, 1)) if variant % 2 == 0 else _sofa(ci, o, u, sh, PLUM, 3.0)
		5:
			_bookcase(ci, o, u, sh, 3.0) if variant % 2 == 0 else _table(ci, o, u, sh, Vector2(1, 3))
		_:
			_corner(ci, kind, o, u, sh, BRICK if variant % 2 == 0 else BLUE)


static func _area(o: Vector2, u: float, w: float, h: float) -> Rect2:
	return Rect2(o + Vector2(GAP, GAP) * u, Vector2(w - 2.0 * GAP, h - 2.0 * GAP) * u)


static func _shadow(ci: CanvasItem, r: Rect2, radius: float, sh: Vector2) -> void:
	rr(ci, Rect2(r.position + sh * 1.25, r.size), Color(0.12, 0.07, 0.02, 0.16), radius)
	rr(ci, Rect2(r.position + sh * 0.7, r.size), Color(0.12, 0.07, 0.02, 0.26), radius)


static func _rect(o: Vector2, u: float, x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(o + Vector2(x, y) * u, Vector2(w, h) * u)


static func _curve(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n: int, out: PackedVector2Array) -> void:
	for i in range(1, n + 1):
		out.append(a.bezier_interpolate(b, c, d, float(i) / n))


## The case of a grand piano from above, in squares: keyboard at the bottom, bass on the left.
static func piano_shape(inset := 0.0) -> PackedVector2Array:
	var l := 0.07 + inset
	var r := 1.93 - inset
	var b := 1.93 - inset
	var p := PackedVector2Array([Vector2(l, b - 0.06), Vector2(l, 0.55)])
	_curve(Vector2(l, 0.55), Vector2(l, 0.10 + inset), Vector2(0.30, 0.07 + inset), Vector2(0.58, 0.07 + inset), 10, p)
	_curve(Vector2(0.58, 0.07 + inset), Vector2(1.02 - inset * 0.5, 0.07 + inset), Vector2(1.13 - inset, 0.30), Vector2(1.20 - inset, 0.60), 10, p)
	_curve(Vector2(1.20 - inset, 0.60), Vector2(1.29 - inset, 0.95), Vector2(r, 0.88 + inset * 0.6), Vector2(r, 1.30), 12, p)
	p.append(Vector2(r, b - 0.06))
	p.append(Vector2(r - 0.05, b))
	p.append(Vector2(l + 0.05, b))
	return p


static func _poly(ci: CanvasItem, shape: PackedVector2Array, o: Vector2, u: float, c: Color, edge: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for p in shape:
		pts.append(o + p * u)
	ci.draw_colored_polygon(pts, c)
	pts.append(pts[0])
	ci.draw_polyline(pts, edge, w, true)


static func _piano(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var shape := piano_shape()
	_poly(ci, shape, o + sh * 1.5, u, Color(0.10, 0.06, 0.02, 0.20), Color(0.10, 0.06, 0.02, 0.10), u * 0.05)
	_poly(ci, shape, o + sh * 0.8, u, Color(0.10, 0.06, 0.02, 0.32), Color(0.10, 0.06, 0.02, 0.12), u * 0.03)
	_poly(ci, shape, o, u, BLACK, BLACK, maxf(1.5, u * 0.02))
	# The open case: a gold frame with strings, seen past the raised lid.
	var well := PackedVector2Array()
	_curve(Vector2(0.20, 1.22), Vector2(0.20, 0.4), Vector2(0.20, 0.20), Vector2(0.58, 0.20), 12, well)
	_curve(Vector2(0.58, 0.20), Vector2(0.94, 0.20), Vector2(1.00, 0.40), Vector2(1.07, 0.66), 10, well)
	_curve(Vector2(1.07, 0.66), Vector2(1.17, 1.06), Vector2(1.72, 0.98), Vector2(1.79, 1.22), 12, well)
	_poly(ci, well, o, u, Color("#B98A3A"), Color("#7C5A22"), maxf(1.0, u * 0.018))
	for i in 13:
		var x := 0.27 + i * 0.112
		var top := 0.26 if x < 0.60 else (0.26 + (x - 0.60) * 0.75 if x < 1.06 else 0.80 + (x - 1.06) * 0.40)
		if top < 1.16:
			ci.draw_line(o + Vector2(x, 1.20) * u, o + Vector2(x - 0.03, top + 0.03) * u, Color("#F3DDA0", 0.75), maxf(1.0, u * 0.010), true)
	ci.draw_line(o + Vector2(0.22, 0.98) * u, o + Vector2(1.30, 0.98) * u, Color("#6E4E1C", 0.7), maxf(1.0, u * 0.022), true)
	# A line of light along the case.
	var rim := piano_shape(0.055)
	var lit := PackedVector2Array()
	for i in range(3, 33):
		lit.append(o + rim[i] * u)
	ci.draw_polyline(lit, Color(1, 1, 1, 0.20), maxf(1.0, u * 0.020), true)
	# Music desk with two pages, felt, keys.
	rr(ci, _rect(o, u, 0.55, 1.26, 0.90, 0.17), Color("#2A2C33"), u * 0.03)
	rr(ci, _rect(o, u, 0.68, 1.275, 0.31, 0.135), IVORY, u * 0.01)
	rr(ci, _rect(o, u, 1.01, 1.275, 0.31, 0.135), IVORY, u * 0.01)
	for i in 3:
		for x in [0.71, 1.04]:
			ci.draw_line(o + Vector2(x, 1.305 + i * 0.036) * u, o + Vector2(x + 0.25, 1.305 + i * 0.036) * u, Color("#4B4B52", 0.8), maxf(1.0, u * 0.009))
	rr(ci, _rect(o, u, 0.16, 1.50, 1.68, 0.05), FELT, 1.0)
	rr(ci, _rect(o, u, 0.16, 1.55, 1.68, 0.27), IVORY, u * 0.012)
	var keys := 21
	var kw := 1.68 / keys
	for i in range(1, keys):
		ci.draw_line(o + Vector2(0.16 + i * kw, 1.555) * u, o + Vector2(0.16 + i * kw, 1.815) * u, Color("#A79F8C"), maxf(1.0, u * 0.008))
	for i in range(1, keys):
		if i % 7 in [1, 2, 4, 5, 6]:
			ci.draw_rect(_rect(o, u, 0.16 + i * kw - kw * 0.30, 1.55, kw * 0.60, 0.165), BLACK)


static func _armchair(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var r := _area(o, u, 1, 1)
	_shadow(ci, r, u * 0.24, sh)
	rr(ci, r, MUSTARD.darkened(0.24), u * 0.24)
	rr(ci, _rect(o, u, 0.08, 0.07, 0.84, 0.30), MUSTARD, u * 0.14)
	rr(ci, _rect(o, u, 0.07, 0.20, 0.20, 0.70), MUSTARD, u * 0.09)
	rr(ci, _rect(o, u, 0.73, 0.20, 0.20, 0.70), MUSTARD, u * 0.09)
	rr(ci, _rect(o, u, 0.26, 0.34, 0.48, 0.54), MUSTARD.lightened(0.20), u * 0.10)
	ci.draw_arc(o + Vector2(0.5, 0.60) * u, u * 0.035, 0, TAU, 16, MUSTARD.darkened(0.25), maxf(1.0, u * 0.02), true)


static func _plant(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var c := o + Vector2(0.5, 0.5) * u
	ci.draw_circle(c + sh * 1.3, u * 0.40, Color(0.12, 0.07, 0.02, 0.22), true, -1.0, true)
	ci.draw_circle(c, u * 0.33, TERRACOTTA.darkened(0.12), true, -1.0, true)
	ci.draw_circle(c, u * 0.28, Color("#3A2718"), true, -1.0, true)
	for ring in 2:
		for i in (8 if ring == 0 else 6):
			var a := TAU * i / (8.0 if ring == 0 else 6.0) + ring * 0.4 + 0.2
			var d := Vector2.from_angle(a)
			var n := d.orthogonal()
			var reach := (0.45 if ring == 0 else 0.30) * u
			var leaf := PackedVector2Array([c + d * u * 0.05])
			_curve(c + d * u * 0.05, c + d * reach * 0.4 + n * u * 0.13, c + d * reach * 0.8 + n * u * 0.10, c + d * reach, 7, leaf)
			_curve(c + d * reach, c + d * reach * 0.8 - n * u * 0.10, c + d * reach * 0.4 - n * u * 0.13, c + d * u * 0.05, 7, leaf)
			leaf.remove_at(leaf.size() - 1)
			var tone := GREEN.lightened(0.06 * (i % 3)) if ring == 0 else GREEN.lightened(0.20 + 0.05 * (i % 2))
			ci.draw_colored_polygon(leaf, tone)
			ci.draw_line(c + d * u * 0.06, c + d * reach * 0.86, GREEN.darkened(0.32), maxf(1.0, u * 0.014), true)


static func _stool(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var c := o + Vector2(0.5, 0.5) * u
	ci.draw_circle(c + sh * 1.2, u * 0.39, Color(0.12, 0.07, 0.02, 0.26), true, -1.0, true)
	ci.draw_circle(c, u * 0.41, WALNUT_DARK, true, -1.0, true)
	ci.draw_circle(c, u * 0.36, BLUE, true, -1.0, true)
	ci.draw_circle(c, u * 0.27, BLUE.lightened(0.14), true, -1.0, true)
	for i in 8:
		var d := Vector2.from_angle(TAU * i / 8.0)
		ci.draw_line(c + d * u * 0.05, c + d * u * 0.35, BLUE.darkened(0.28), maxf(1.0, u * 0.018), true)
	ci.draw_circle(c, u * 0.055, LINEN, true, -1.0, true)


static func _lamp(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var r := _area(o, u, 1, 1)
	_shadow(ci, r, u * 0.10, sh)
	rr(ci, r, WALNUT, u * 0.10)
	rr(ci, r.grow(-u * 0.06), WALNUT.lightened(0.10), u * 0.07)
	var c := o + Vector2(0.5, 0.5) * u
	ci.draw_circle(c, u * 0.33, Color("#F2D793"), true, -1.0, true)
	ci.draw_arc(c, u * 0.33, 0, TAU, 40, Color("#A97F35"), maxf(1.0, u * 0.025), true)
	for i in 16:
		var d := Vector2.from_angle(TAU * i / 16.0)
		ci.draw_line(c + d * u * 0.13, c + d * u * 0.31, Color("#C9A04C", 0.8), maxf(1.0, u * 0.012), true)
	ci.draw_circle(c, u * 0.12, Color("#FFF6D8"), true, -1.0, true)
	ci.draw_circle(c, u * 0.035, BRASS.darkened(0.3), true, -1.0, true)


static func _sofa(ci: CanvasItem, o: Vector2, u: float, sh: Vector2, c: Color, w := 2.0) -> void:
	var r := _area(o, u, w, 1)
	_shadow(ci, r, u * 0.18, sh)
	rr(ci, r, c.darkened(0.26), u * 0.18)
	rr(ci, _rect(o, u, 0.08, 0.07, w - 0.16, 0.27), c, u * 0.11)
	rr(ci, _rect(o, u, 0.07, 0.18, 0.21, 0.74), c, u * 0.09)
	rr(ci, _rect(o, u, w - 0.28, 0.18, 0.21, 0.74), c, u * 0.09)
	var seats := int(w)
	var sw := (w - 0.60) / seats
	for i in seats:
		rr(ci, _rect(o, u, 0.30 + i * sw + 0.012, 0.33, sw - 0.024, 0.57), c.lightened(0.16), u * 0.08)
	rr(ci, _rect(o, u, 0.36, 0.26, 0.30, 0.25), MUSTARD.lightened(0.10), u * 0.06)
	ci.draw_line(o + Vector2(0.40, 0.385) * u, o + Vector2(0.62, 0.385) * u, MUSTARD.darkened(0.28), maxf(1.0, u * 0.018), true)


## A sideboard with a gramophone and a short row of records.
static func _gramophone(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var r := _area(o, u, 2, 1)
	_shadow(ci, r, u * 0.06, sh)
	rr(ci, r, WALNUT_DARK, u * 0.06)
	rr(ci, r.grow(-u * 0.045), WALNUT, u * 0.04)
	for y in [0.30, 0.52, 0.74]:
		ci.draw_line(o + Vector2(0.12, y) * u, o + Vector2(1.88, y + 0.02) * u, WALNUT.darkened(0.14), maxf(1.0, u * 0.012), true)
	rr(ci, _rect(o, u, 0.16, 0.14, 0.86, 0.72), Color("#C9B58E"), u * 0.05)
	var c := o + Vector2(0.55, 0.50) * u
	ci.draw_circle(c, u * 0.31, Color("#1D1D21"), true, -1.0, true)
	for k in [0.26, 0.21, 0.16]:
		ci.draw_arc(c, u * k, 0, TAU, 40, Color("#4A4A52"), maxf(1.0, u * 0.010), true)
	ci.draw_circle(c, u * 0.10, FELT, true, -1.0, true)
	ci.draw_circle(c, u * 0.02, IVORY, true, -1.0, true)
	ci.draw_line(o + Vector2(0.93, 0.24) * u, o + Vector2(0.93, 0.56) * u, Color("#EDEDED"), maxf(1.5, u * 0.030), true)
	ci.draw_line(o + Vector2(0.93, 0.56) * u, o + Vector2(0.75, 0.66) * u, Color("#EDEDED"), maxf(1.5, u * 0.030), true)
	ci.draw_circle(o + Vector2(0.93, 0.23) * u, u * 0.05, Color("#8D8D93"), true, -1.0, true)
	for i in 8:
		rr(ci, _rect(o, u, 1.20 + i * 0.078, 0.20, 0.064, 0.60), SPINES[(i * 3 + 1) % SPINES.size()], u * 0.012)


static func _bed(ci: CanvasItem, o: Vector2, u: float, sh: Vector2) -> void:
	var r := _area(o, u, 1, 2)
	_shadow(ci, r, u * 0.09, sh)
	rr(ci, r, WALNUT, u * 0.09)
	rr(ci, _rect(o, u, 0.09, 0.13, 0.82, 1.77), LINEN, u * 0.07)
	rr(ci, _rect(o, u, 0.18, 0.18, 0.64, 0.36), Color("#D8D2C4"), u * 0.11)
	rr(ci, _rect(o, u, 0.18, 0.165, 0.64, 0.35), Color("#FFFFFF"), u * 0.11)
	rr(ci, _rect(o, u, 0.075, 0.72, 0.85, 1.20), BLUE, u * 0.07)
	rr(ci, _rect(o, u, 0.075, 0.64, 0.85, 0.22), BLUE.lightened(0.42), u * 0.05)
	for i in 4:
		var y := 1.06 + i * 0.21
		ci.draw_line(o + Vector2(0.10, y) * u, o + Vector2(0.90, y) * u, BLUE.lightened(0.22), maxf(1.0, u * 0.045))
	for x in [0.36, 0.64]:
		ci.draw_line(o + Vector2(x, 0.88) * u, o + Vector2(x, 1.90) * u, BLUE.darkened(0.16), maxf(1.0, u * 0.016))


static func _bookcase(ci: CanvasItem, o: Vector2, u: float, sh: Vector2, h: float) -> void:
	var r := _area(o, u, 1, h)
	_shadow(ci, r, u * 0.05, sh)
	rr(ci, r, WALNUT_DARK, u * 0.05)
	rr(ci, _rect(o, u, 0.10, 0.10, 0.80, h - 0.20), Color("#2F1C10"), u * 0.02)
	var y := 0.13
	var i := 0
	while y < h - 0.24:
		var t := 0.085 + 0.030 * ((i * 7) % 4)
		if i % 9 == 7:
			rr(ci, _rect(o, u, 0.28, y + 0.03, 0.40, 0.20), GREEN if i % 2 == 0 else BRASS, u * 0.09)
			y += 0.27
		else:
			var deep := 0.60 + 0.045 * ((i * 5) % 4)
			var c: Color = SPINES[(i * 3) % SPINES.size()]
			rr(ci, _rect(o, u, 0.13, y, deep, t - 0.014), c, u * 0.012)
			ci.draw_line(o + Vector2(0.20, y + 0.012) * u, o + Vector2(0.20, y + t - 0.026) * u, c.lightened(0.35), maxf(1.0, u * 0.018))
			y += t
		i += 1
	ci.draw_line(o + Vector2(0.075, h * 0.5) * u, o + Vector2(0.925, h * 0.5) * u, WALNUT, u * 0.05)


static func _table(ci: CanvasItem, o: Vector2, u: float, sh: Vector2, dims: Vector2) -> void:
	var r := _area(o, u, dims.x, dims.y)
	_shadow(ci, r, u * 0.13, sh)
	rr(ci, r, OAK.darkened(0.24), u * 0.13)
	rr(ci, r.grow(-u * 0.04), OAK, u * 0.10)
	var wide := dims.x > dims.y
	var long := maxf(dims.x, dims.y)
	for k in [0.24, 0.40, 0.60, 0.77]:
		var a := Vector2(0.12, k) if wide else Vector2(k, 0.12)
		var z := Vector2(long - 0.12, k + 0.015) if wide else Vector2(k + 0.015, long - 0.12)
		ci.draw_line(o + a * u, o + z * u, OAK.darkened(0.13), maxf(1.0, u * 0.012), true)
	for i in int(long):
		var at := 0.5 + i * (long - 1.0) / maxf(1.0, int(long) - 1.0)
		var c := o + (Vector2(at, 0.5) if wide else Vector2(0.5, at)) * u
		if long > 2.5 and i == 1:
			ci.draw_circle(c, u * 0.25, Color("#2F5D73"), true, -1.0, true)
			for f in [[-0.08, -0.05, FELT], [0.08, -0.03, MUSTARD], [0.0, 0.09, Color("#8DA34A")]]:
				ci.draw_circle(c + Vector2(f[0], f[1]) * u, u * 0.095, f[2], true, -1.0, true)
			continue
		ci.draw_circle(c + sh * 0.3, u * 0.25, Color(0.1, 0.05, 0.0, 0.25), true, -1.0, true)
		ci.draw_circle(c, u * 0.25, LINEN, true, -1.0, true)
		ci.draw_arc(c, u * 0.165, 0, TAU, 32, BLUE, maxf(1.0, u * 0.022), true)
		var side := Vector2(0, 0.32) if wide else Vector2(0.32, 0)
		ci.draw_line(c + side * u + (Vector2(-0.12, 0) if wide else Vector2(0, -0.12)) * u, c + side * u + (Vector2(0.12, 0) if wide else Vector2(0, 0.12)) * u, Color("#E9E9EC"), maxf(1.5, u * 0.028), true)


## A corner sofa: three squares, the back along the two outer sides.
static func _corner(ci: CanvasItem, kind: int, o: Vector2, u: float, sh: Vector2, c: Color) -> void:
	var gone: Vector2i = {6: Vector2i(1, 0), 7: Vector2i(1, 1), 8: Vector2i(0, 1), 9: Vector2i(0, 0)}[kind]
	var full_y := 1 - gone.y  # the row and the column that are whole
	var full_x := 1 - gone.x
	var row := Rect2(o + Vector2(GAP, full_y + GAP) * u, Vector2(2.0 - 2.0 * GAP, 1.0 - 2.0 * GAP) * u)
	var col := Rect2(o + Vector2(full_x + GAP, GAP) * u, Vector2(1.0 - 2.0 * GAP, 2.0 - 2.0 * GAP) * u)
	for part in [row, col]:
		_shadow(ci, part, u * 0.17, sh)
	for part in [row, col]:
		rr(ci, part, c.darkened(0.26), u * 0.17)
	var back_y := 0.07 if full_y == 0 else 2.0 - 0.07 - 0.25
	var back_x := 0.07 if full_x == 0 else 2.0 - 0.07 - 0.25
	rr(ci, _rect(o, u, 0.08, back_y, 1.84, 0.25), c, u * 0.10)
	rr(ci, _rect(o, u, back_x, 0.08, 0.25, 1.84), c, u * 0.10)
	var end_x := float(1 - full_x)  # the free end of the row, and of the column
	var end_y := float(1 - full_y)
	rr(ci, _rect(o, u, 0.08 if end_x == 0.0 else 1.74, full_y + 0.09, 0.18, 0.82), c, u * 0.08)
	rr(ci, _rect(o, u, full_x + 0.09, 0.08 if end_y == 0.0 else 1.74, 0.82, 0.18), c, u * 0.08)
	var seat := c.lightened(0.16)
	var sy := full_y + (0.33 if full_y == 0 else 0.10)
	var sx := full_x + (0.33 if full_x == 0 else 0.10)
	rr(ci, _rect(o, u, sx, sy, 0.57, 0.57), seat, u * 0.07)
	rr(ci, _rect(o, u, 0.28 if end_x == 0.0 else 1.00 - 0.075, sy, 0.795, 0.57), seat, u * 0.07)
	rr(ci, _rect(o, u, sx, 0.28 if end_y == 0.0 else 1.00 - 0.075, 0.57, 0.795), seat, u * 0.07)
	rr(ci, _rect(o, u, sx + 0.14, sy + 0.14, 0.29, 0.29), LINEN, u * 0.06)
	ci.draw_line(o + Vector2(sx + 0.18, sy + 0.18) * u, o + Vector2(sx + 0.39, sy + 0.39) * u, c.darkened(0.1), maxf(1.0, u * 0.022), true)
