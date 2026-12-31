extends SceneTree
## Draws the figure pieces ("whimsies") from simple parts and writes scripts/figures.gd: one outline
## each, centred on its middle, area 1. Run: godot --headless --path games/whimwood --script res://tools/make_figures.gd

var bad := 0


func ell(cx: float, cy: float, rx: float, ry: float, deg: float = 0.0, a0: float = 0.0, a1: float = 360.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var full := is_equal_approx(a1 - a0, 360.0)
	var n := 48
	for i in (n if full else n + 1):
		var a := deg_to_rad(lerpf(a0, a1, float(i) / n))
		out.append(Vector2(cx, cy) + Vector2(cos(a) * rx, sin(a) * ry).rotated(deg_to_rad(deg)))
	return out


func pol(v: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(0, v.size(), 2):
		out.append(Vector2(v[i], v[i + 1]))
	return out


## A thick line through points.
func bar(v: Array, w: float) -> PackedVector2Array:
	return Geometry2D.offset_polyline(pol(v), w / 2.0, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)[0]


func biggest(list: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p in list:
		if not Geometry2D.is_polygon_clockwise(p) and absf(area(p)) > absf(area(best)):
			best = p
	return best


func area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return a / 2.0


func plus(parts: Array, minus: Array = []) -> PackedVector2Array:
	var got: PackedVector2Array = parts[0]
	for i in range(1, parts.size()):
		var m := Geometry2D.merge_polygons(got, parts[i])
		if m.filter(func(p: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(p)).size() > 1:
			push_error("part %d does not touch" % i)
			bad += 1
		got = biggest(m)
	for p in minus:
		got = biggest(Geometry2D.clip_polygons(got, p))
	return got


func figures() -> Dictionary:
	var star := PackedVector2Array()
	for i in 10:
		star.append(Vector2.UP.rotated(TAU * i / 10.0) * (52.0 if i % 2 == 0 else 25.0))
	return {
		"teapot": plus([ell(0, 6, 34, 27), pol([-20, -14, 20, -14, 15, -26, -15, -26]), ell(0, -29, 7, 7), bar([26, 10, 42, 0, 54, -20], 13), ell(-36, 2, 17, 19), pol([-20, 26, 20, 26, 24, 37, -24, 37])]),
		"fish": plus([ell(8, 0, 40, 23), pol([-22, 0, -56, -25, -47, 0, -56, 25]), pol([-6, -18, 14, -36, 24, -16]), pol([0, 18, 6, 33, 18, 18])]),
		"key": plus([ell(-32, 0, 23, 23), bar([-20, 0, 50, 0], 13), pol([24, 0, 24, 23, 34, 23, 34, 0]), pol([41, 0, 41, 27, 54, 27, 54, 0])]),
		"duck": plus([ell(2, 14, 38, 23), ell(-26, -17, 17, 16), bar([-24, -6, -18, 10], 22), pol([-38, -20, -56, -13, -38, -8]), pol([26, 6, 52, -10, 38, 22])]),
		"leaf": plus([pol(_leaf()), bar([0, 40, 5, 58], 9)]),
		"cup": plus([pol([-34, -24, 30, -24, 25, 14, 14, 27, -18, 27, -29, 14]), ell(34, -5, 17, 16), pol([-40, 24, 36, 24, 26, 36, -30, 36])]),
		"umbrella": plus([ell(0, 4, 50, 46, 0, 180, 360), bar([0, 0, 0, 42, 6, 50, 15, 50, 21, 41], 10), bar([0, -40, 0, -52], 8)], [ell(-33, 6, 13, 9), ell(33, 6, 13, 9)]),
		"snail": plus([ell(8, -8, 30, 29), pol([-52, 30, -40, 13, 30, 13, 56, 30]), ell(-38, 6, 12, 23, -12), bar([-42, -8, -50, -28], 8), bar([-34, -8, -30, -30], 8)]),
		"bell": plus([pol(_bell()), ell(0, 40, 11, 10), ell(0, -44, 10, 10)]),
		"bird": plus([ell(0, 2, 32, 21, 12), ell(-30, -18, 16, 15), pol([-42, -24, -60, -15, -42, -9]), pol([22, 0, 60, 4, 54, 18, 20, 20]), pol([-8, -10, 26, -44, 28, 2]), bar([-2, 18, -6, 38], 8), bar([10, 18, 12, 38], 8)]),
		"heart": pol(_heart()),
		"cat": plus([ell(0, 22, 26, 30), ell(-4, -20, 21, 18), pol([-24, -20, -23, -48, -5, -34]), pol([14, -20, 16, -48, -3, -34]), pol([-26, 52, 28, 52, 28, 34, -26, 34]), bar([20, 44, 42, 38, 46, 16, 38, 2], 12)]),
		"moon": plus([ell(0, 0, 46, 46)], [ell(24, -8, 36, 37)]),
		"mushroom": plus([ell(0, -4, 46, 38, 0, 180, 360), ell(0, -4, 46, 10), pol([-13, 0, 13, 0, 19, 40, -19, 40])]),
		"boat": plus([pol([-52, 14, 54, 14, 34, 40, -34, 40]), bar([0, 20, 0, -50], 8), pol([4, -48, 44, 6, 4, 6]), pol([-4, -34, -34, 6, -4, 6]), pol([-8, 0, 8, 0, 8, 20, -8, 20])]),
		"anchor": plus([bar([0, -30, 0, 40], 13), ell(0, -38, 14, 14), bar([-24, -14, 24, -14], 12), bar([-42, 10, -34, 30, -14, 42, 0, 45, 14, 42, 34, 30, 42, 10], 14), pol([-56, 18, -42, -8, -30, 18]), pol([56, 18, 42, -8, 30, 18])]),
		"star": star,
		"pear": plus([ell(0, 20, 31, 28), ell(1, -10, 18, 24), bar([1, -26, 6, -46], 8), ell(20, -40, 15, 8, -18)]),
		"hare": plus([ell(8, 20, 34, 24), ell(-24, -4, 17, 15), ell(-22, -34, 8, 25, -6), ell(-8, -31, 8, 24, 16), ell(42, 14, 11, 11), pol([-28, 28, -34, 44, 44, 44, 38, 26]), bar([-14, 6, -4, 16], 20)]),
		"butterfly": plus([ell(0, 0, 8, 36), ell(-27, -16, 27, 20, 28), ell(27, -16, 27, 20, -28), ell(-21, 19, 20, 17, -24), ell(21, 19, 20, 17, 24)]),
		"acorn": plus([ell(0, -14, 33, 19), pol(_nut()), bar([0, -28, 7, -48], 10)]),
		"house": plus([pol([-34, -8, 34, -8, 34, 42, -34, 42]), pol([-48, -4, 0, -48, 48, -4]), pol([14, -20, 14, -48, 28, -48, 28, -20])]),
	}


func _leaf() -> Array:
	var out := []
	for i in 21:
		var t := i / 20.0
		out.append_array([sin(PI * pow(t, 0.8)) * 33.0 * (1.0 - 0.1 * float(i % 3)), lerpf(-52.0, 44.0, t)])
	for i in range(19, 0, -1):
		var t := i / 20.0
		out.append_array([-sin(PI * pow(t, 0.8)) * 33.0 * (1.0 - 0.1 * float(i % 3)), lerpf(-52.0, 44.0, t)])
	return out


func _bell() -> Array:
	return [-14, -38, 14, -38, 25, -22, 28, 6, 40, 26, 40, 35, -40, 35, -40, 26, -28, 6, -25, -22]


func _heart() -> Array:
	var out := []
	for i in 60:
		var a := TAU * i / 60.0
		out.append_array([46.0 * pow(sin(a), 3), -2.9 * (13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))])
	return out


func _nut() -> Array:
	return [-28, -10, 28, -10, 26, 14, 14, 32, 0, 46, -14, 32, -26, 14]


func _init() -> void:
	var out := {}
	var all := figures()
	for k in all:
		var p: PackedVector2Array = all[k]
		if Geometry2D.is_polygon_clockwise(p):
			p.reverse()
		# Round every corner the way a thin saw does: out and in again, both ways.
		for step: float in [-2.2, 4.4, -2.2]:
			p = biggest(Geometry2D.offset_polygon(p, step, Geometry2D.JOIN_ROUND))
		var box := Rect2(p[0], Vector2.ZERO)
		for q in p:
			box = box.expand(q)
		var s := 1.0 / sqrt(area(p))
		var flat := []
		var last := Vector2.INF
		for q in p:
			var w := (q - box.get_center()) * s
			if w.distance_to(last) > 0.016:
				flat.append_array([snappedf(w.x, 0.0001), snappedf(w.y, 0.0001)])
				last = w
		out[k] = flat
	var f := FileAccess.open("res://scripts/figures.gd", FileAccess.WRITE)
	f.store_string("extends RefCounted\n## Outlines of the figure pieces, made by tools/make_figures.gd: x, y, x, y ... round the middle, area 1.\n\nconst OUTLINES := {\n")
	for k in out:
		f.store_string("\t\"%s\": %s,\n" % [k, JSON.stringify(out[k])])
	f.store_string("}\n")
	f.close()
	print("figures=%d problems=%d" % [out.size(), bad])
	quit(1 if bad > 0 else 0)
