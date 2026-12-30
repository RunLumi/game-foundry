extends Control
## A climbing vine on a walnut rail. Each result is a sage leaf, newest on the right, growing in
## from the left. Flag 1 (upper bonus) adds a blossom above the stem; flag 2 (Yatzy) adds a
## paper lantern on a thread below it. One bird sits on the rail per milestone.
## All variation comes from a hash of the result index, so the same input always draws the same.

const P = preload("res://scripts/palette.gd")
const Milestones = preload("res://scripts/milestones.gd")

const FLAG_BLOSSOM := 1
const FLAG_LANTERN := 2
const SLOT_PX := 14.5
const MIN_ITEMS := 6
const MAX_ITEMS := 40
const GROW_S := 0.6
const STEM_SEGMENTS := 48

var results: Array = []
var games := 0
var grow := 1.0:
	set(v):
		grow = v
		queue_redraw()


func setup(list: Array, total_games: int, animate: bool, a11y: String) -> void:
	results = list.duplicate()
	games = maxi(total_games, 0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	accessibility_name = a11y
	grow = 1.0
	if animate and not results.is_empty():
		grow = 0.0
		_animate_in.call_deferred()
	queue_redraw()


## How many of the newest results fit this size.
func shown_count() -> int:
	return mini(results.size(), fit_count(size))


static func fit_count(sz: Vector2) -> int:
	var g := _frame(sz)
	var span: float = g["x1"] - g["xi0"]
	return clampi(int(floorf(span / SLOT_PX)), MIN_ITEMS, MAX_ITEMS)


## Anchor points on the stem for the first n items (never more than fit).
static func layout_points(sz: Vector2, n: int) -> Array:
	var out: Array = []
	var g := _frame(sz)
	var span: float = g["x1"] - g["xi0"]
	if span <= 0.0:
		return out
	var fit := fit_count(sz)
	for i in mini(maxi(n, 0), fit):
		out.append(_anchor(sz, g, i, fit))
	return out


static func _frame(sz: Vector2) -> Dictionary:
	var h := sz.y
	var pad := maxf(4.0, h * 0.05)
	var rail_h := maxf(4.0, h * 0.07)
	var rail_y := h * 0.86
	var pot_w := h * 0.26
	return {
		"pad": pad,
		"rail_h": rail_h,
		"rail_top": rail_y - rail_h * 0.5,
		"pot_w": pot_w,
		"pot_h": h * 0.2,
		"x0": pad + pot_w * 0.5,  # stem starts at the pot's centre
		"xi0": pad + pot_w + h * 0.04,  # items start just right of the pot
		"x1": sz.x - pad - h * 0.2,  # room for the last leaf
	}


static func _anchor(sz: Vector2, g: Dictionary, i: int, fit: int) -> Vector2:
	var x0: float = g["x0"]
	var x1: float = g["x1"]
	var xi0: float = g["xi0"]
	var x := xi0 + (float(i) + 0.5) * (x1 - xi0) / float(fit)
	return Vector2(x, _stem_y(sz, g, (x - x0) / (x1 - x0)))


## Stem height at t (0 at the pot, 1 at the tip): a gentle arc that rises out of the pot.
static func _stem_y(sz: Vector2, g: Dictionary, t: float) -> float:
	var h := sz.y
	var base_y := h * 0.44 + h * 0.05 * sin(t * TAU * 0.9) - h * 0.03 * t
	var pot_top: float = g["rail_top"] - g["pot_h"]
	return lerpf(pot_top + h * 0.02, base_y, smoothstep(0.0, 0.15, t))


static func _hash(i: int, salt: int) -> float:
	var v := sin(float(i) * 12.9898 + float(salt) * 78.233) * 43758.5453
	return v - floorf(v)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


static func _ellipse(c: Vector2, rx: float, ry: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for j in n:
		var a := TAU * float(j) / float(n)
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


static func _tint(k: int) -> Color:
	match posmod(k, 6):
		0:
			return P.TERRACOTTA
		1:
			return P.SUN_DEEP
		2:
			return P.SAGE
		3:
			return P.PENCIL
		4:
			return P.TRAY
	return P.TERRA_DEEP


func _animate_in() -> void:
	if not is_inside_tree():
		grow = 1.0
		return
	var tw := create_tween()
	tw.tween_property(self, "grow", 1.0, GROW_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	if size.x < 60.0 or size.y < 30.0:
		return
	var g := _frame(size)
	_draw_rail(g)
	_draw_pot(g)
	var fit := fit_count(size)
	var shown := mini(results.size(), fit)
	if shown == 0:
		_draw_sprout(g)
	else:
		_draw_vine(g, fit, shown)
	_draw_birds(g)


func _draw_rail(g: Dictionary) -> void:
	var pad: float = g["pad"]
	var rh: float = g["rail_h"]
	var top: float = g["rail_top"]
	var rect := Rect2(pad, top, size.x - pad * 2.0, rh)
	var sb := StyleBoxFlat.new()
	sb.bg_color = P.TRAY
	sb.set_corner_radius_all(int(rh * 0.5))
	draw_style_box(sb, rect)
	draw_line(Vector2(rect.position.x + rh, top + rh * 0.28), Vector2(rect.end.x - rh, top + rh * 0.28), P.TRAY.lightened(0.2), 1.0, true)
	for f in [0.31, 0.64, 0.82]:
		var gx: float = rect.position.x + rect.size.x * f
		draw_line(Vector2(gx, top + rh * 0.62), Vector2(gx + rect.size.x * 0.05, top + rh * 0.62), P.TRAY_EDGE, 1.0, true)
	draw_rect(rect, P.INK, false, 1.5)


func _draw_pot(g: Dictionary) -> void:
	var x: float = float(g["pad"]) + 1.0
	var pw: float = g["pot_w"]
	var ph: float = g["pot_h"]
	var bottom: float = g["rail_top"]
	var top := bottom - ph
	var rim := maxf(2.0, ph * 0.22)
	var body := PackedVector2Array([
		Vector2(x + pw * 0.08, top + rim),
		Vector2(x + pw * 0.92, top + rim),
		Vector2(x + pw * 0.8, bottom),
		Vector2(x + pw * 0.2, bottom),
	])
	draw_colored_polygon(body, P.TERRACOTTA)
	draw_polyline(_closed(body), P.INK, 1.5, true)
	var rim_rect := Rect2(x, top, pw, rim)
	draw_rect(rim_rect, P.TERRACOTTA.lightened(0.12))
	draw_rect(rim_rect, P.INK, false, 1.5)
	# soil just under the rim, so the stem reads as planted
	draw_rect(Rect2(x + pw * 0.14, top + rim * 0.35, pw * 0.72, rim * 0.5), P.TRAY_EDGE)


## No results yet: a tiny sprout with two leaves.
func _draw_sprout(g: Dictionary) -> void:
	var h := size.y
	var base := Vector2(g["x0"], _stem_y(size, g, 0.0))
	var stem := PackedVector2Array()
	for k in 11:
		var t := float(k) / 10.0
		stem.append(base + Vector2(sin(t * PI * 0.5) * h * 0.04, -h * 0.24 * t))
	draw_polyline(stem, P.INK, 4.0, true)
	draw_polyline(stem, P.SAGE.darkened(0.2), 2.2, true)
	_draw_leaf(base + Vector2(0, -h * 0.1), -1, 1000, 0.8)
	_draw_leaf(base + Vector2(0, -h * 0.17), 1, 1001, 0.7)


func _draw_vine(g: Dictionary, fit: int, shown: int) -> void:
	var x0: float = g["x0"]
	var x1: float = g["x1"]
	var xi0: float = g["xi0"]
	var slot := (x1 - xi0) / float(fit)
	var xe := minf(x1, xi0 + (float(shown) + 0.3) * slot)
	var stem := PackedVector2Array()
	for k in STEM_SEGMENTS + 1:
		var x := lerpf(x0, xe, float(k) / float(STEM_SEGMENTS))
		stem.append(Vector2(x, _stem_y(size, g, (x - x0) / (x1 - x0))))
	draw_polyline(stem, P.INK, 4.0, true)
	draw_polyline(stem, P.SAGE.darkened(0.2), 2.2, true)
	if xe < x1 - 0.5:
		_draw_tendril(stem[stem.size() - 1])

	var first := results.size() - shown
	# leaves first, then blossoms, then lanterns, so the flowers sit on top
	for pass_no in 3:
		for i in shown:
			var idx := first + i
			var v := int(results[idx])
			var base := _anchor(size, g, i, fit)
			var k := grow if i == shown - 1 else 1.0
			if pass_no == 0:
				_draw_leaf(base, -1 if i % 2 == 0 else 1, idx, k)
			elif pass_no == 1 and (v & FLAG_BLOSSOM) != 0:
				_draw_blossom(base, idx, k)
			elif pass_no == 2 and (v & FLAG_LANTERN) != 0:
				_draw_lantern(base, k)


## A curling tendril at the growing tip: one turn and a bit, drawn like the stem.
func _draw_tendril(tip: Vector2) -> void:
	var r0 := size.y * 0.07
	var c := tip + Vector2(0, r0)
	var pts := PackedVector2Array()
	var n := 28
	for k in n + 1:
		var t := float(k) / float(n)
		var a := -PI * 0.5 + t * TAU * 1.25
		pts.append(c + Vector2(cos(a), sin(a)) * r0 * (1.0 - 0.7 * t))
	draw_polyline(pts, P.INK, 2.6, true)
	draw_polyline(pts, P.SAGE.darkened(0.2), 1.2, true)


## One pointed leaf from a stem point. side -1 grows up, 1 grows down.
func _draw_leaf(base: Vector2, side: int, idx: int, k: float) -> void:
	var h1 := _hash(idx, 1)
	var h2 := _hash(idx, 2)
	var ang := float(side) * (0.3 + 0.45 * h1)
	var dir := Vector2.from_angle(ang)
	var nrm := dir.orthogonal()
	var ln := size.y * 0.27 * (0.72 + 0.5 * h2) * k
	var wd := ln * (0.18 + 0.07 * h1)
	var bend := (h2 - 0.5) * 0.4 * ln
	var n := 12
	var centre := PackedVector2Array()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var hi := PackedVector2Array()
	for j in n + 1:
		var s := float(j) / float(n)
		var c := base + dir * ln * s + nrm * bend * sin(PI * s)
		var w := wd * sin(PI * pow(s, 0.85))
		centre.append(c)
		left.append(c + nrm * w)
		right.append(c - nrm * w)
		hi.append(c + nrm * w * 0.45)
	var poly := left.duplicate()
	for j in range(right.size() - 1, -1, -1):
		poly.append(right[j])
	draw_colored_polygon(poly, P.SAGE.lightened(0.05 * (h1 - 0.5)))
	# lighter half, for the painted look
	var lit := hi.duplicate()
	for j in range(centre.size() - 1, -1, -1):
		lit.append(centre[j])
	draw_colored_polygon(lit, P.SAGE.lightened(0.2))
	draw_polyline(_closed(poly), P.INK, 1.5, true)
	draw_polyline(centre, P.SAGE.darkened(0.4), 1.0, true)


## Five round petals, alternating ivory and sun, with a terracotta centre, above the stem.
func _draw_blossom(base: Vector2, idx: int, k: float) -> void:
	var rr := size.y * 0.12 * k * (0.94 + 0.12 * _hash(idx, 3))
	var c := base + Vector2(0, -rr * 0.95)
	var rot := (_hash(idx, 4) - 0.5) * 0.5
	for p in 5:
		var a := rot + TAU * float(p) / 5.0 - PI * 0.5
		var pc := c + Vector2.from_angle(a) * rr * 0.58
		draw_circle(pc, rr * 0.5, P.IVORY if p % 2 == 0 else P.SUN)
	for p in 5:
		var a2 := rot + TAU * float(p) / 5.0 - PI * 0.5
		draw_arc(c + Vector2.from_angle(a2) * rr * 0.58, rr * 0.5, 0.0, TAU, 16, P.INK, 1.5, true)
	draw_circle(c, rr * 0.3, P.TERRACOTTA)
	draw_arc(c, rr * 0.3, 0.0, TAU, 12, P.INK, 1.0, true)


## A paper lantern on a thread below the stem: sun body, two ribs, dark caps.
func _draw_lantern(base: Vector2, k: float) -> void:
	var h := size.y
	var lw := h * 0.15 * k
	var lh := h * 0.14 * k
	var th := h * 0.05 * k
	var top := base + Vector2(0, th)
	draw_line(base, top, P.INK, 1.0, true)
	var c := top + Vector2(0, lh * 0.56)
	draw_circle(c, lw * 0.95, Color(P.SUN, 0.16), true, -1.0, true)
	# a rounded paper body: a wide ellipse with flattened sides
	var body := _ellipse(c, lw * 0.5, lh * 0.5, 18)
	draw_colored_polygon(body, P.SUN)
	draw_polyline(_closed(body), P.INK, 1.5, true)
	for sx in [-0.36, 0.0, 0.36]:
		var rx: float = c.x + lw * sx
		draw_line(Vector2(rx, c.y - lh * 0.44), Vector2(rx, c.y + lh * 0.44), P.SUN_DEEP, 1.0, true)
	var cap_w := lw * 0.64
	var cap_h := lh * 0.1
	draw_rect(Rect2(c.x - cap_w * 0.5, c.y - lh * 0.5 - cap_h, cap_w, cap_h), P.TRAY_EDGE)
	draw_rect(Rect2(c.x - cap_w * 0.5, c.y + lh * 0.5, cap_w, cap_h), P.TRAY_EDGE)
	draw_line(Vector2(c.x, c.y + lh * 0.5 + cap_h), Vector2(c.x, c.y + lh * 0.5 + cap_h + lh * 0.12), P.TRAY_EDGE, 1.0, true)


func _draw_birds(g: Dictionary) -> void:
	var count := mini(Milestones.birds(games), 6)
	if count <= 0:
		return
	var b := size.y * 0.18
	var lo: float = float(g["pad"]) + float(g["pot_w"]) + b
	var hi: float = g["x1"]
	var top: float = g["rail_top"]
	for k in count:
		var cx := lerpf(lo, hi, float(k + 1) / float(count + 1))
		_draw_bird(Vector2(cx, top), b, 1.0 if k % 2 == 0 else -1.0, k)


## A small bird sitting on the rail. f is the facing (1 right, -1 left).
func _draw_bird(base: Vector2, b: float, f: float, k: int) -> void:
	var tint := _tint(k)
	var rx := b * 0.4
	var ry := b * 0.26
	var bc := Vector2(base.x, base.y - ry)
	var body := _ellipse(bc, rx, ry, 14)
	var tail := PackedVector2Array([
		Vector2(bc.x - f * rx * 0.7, bc.y - ry * 0.1),
		Vector2(bc.x - f * b * 0.62, bc.y - b * 0.2),
		Vector2(bc.x - f * b * 0.5, bc.y + b * 0.04),
	])
	var hc := Vector2(bc.x + f * rx * 0.72, bc.y - ry * 0.95)
	var hr := b * 0.2
	var beak := PackedVector2Array([
		Vector2(hc.x + f * hr * 0.8, hc.y - hr * 0.25),
		Vector2(hc.x + f * (hr * 0.8 + b * 0.16), hc.y + hr * 0.02),
		Vector2(hc.x + f * hr * 0.8, hc.y + hr * 0.3),
	])
	draw_colored_polygon(tail, tint.darkened(0.12))
	draw_colored_polygon(body, tint)
	draw_polyline(_closed(body), P.INK, 1.0, true)
	draw_colored_polygon(_ellipse(bc + Vector2(-f * rx * 0.1, -ry * 0.1), rx * 0.55, ry * 0.6, 12), tint.darkened(0.25))
	draw_circle(hc, hr, tint.lightened(0.12))
	draw_arc(hc, hr, 0.0, TAU, 14, P.INK, 1.0, true)
	draw_colored_polygon(beak, P.SUN_DEEP)
	draw_circle(hc + Vector2(f * hr * 0.3, -hr * 0.25), maxf(0.8, b * 0.06), P.INK)
