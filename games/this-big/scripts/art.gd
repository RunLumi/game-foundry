extends RefCounted
## Everything that is drawn by code: dice, mugs and the fish. The fish is as long as the claim, so it is
## drawn from its length: a small one is small all over, a long one keeps its head and tail and grows between.

const Palette = preload("res://scripts/palette.gd")
const Die = preload("res://scripts/kit/die_face.gd")


## A die. `ring`: a coloured frame, or transparent. A wild one shows a fish instead of its pip.
static func die(ci: CanvasItem, r: Rect2, value: int, wild: bool, ring: Color = Color.TRANSPARENT, fish_ink: Color = Color("#D9573A")) -> void:
	var s := r.size.x
	var box := StyleBoxFlat.new()
	box.bg_color = Palette.DIE
	box.set_corner_radius_all(int(s * 0.2))
	box.border_color = ring if ring.a > 0.0 else Palette.DIE_EDGE
	box.set_border_width_all(maxi(2, int(s * 0.09)) if ring.a > 0.0 else 1)
	if ring.a <= 0.0:
		box.border_width_bottom = maxi(2, int(s * 0.08))
	ci.draw_style_box(box, r)
	if wild and value == 1:
		fish(ci, Vector2(r.position.x + s * 0.16, r.get_center().y), s * 0.68, s * 0.36, fish_ink, Palette.PIP, Palette.DIE, 0.0)
		return
	for p in Die.PIPS[value]:
		ci.draw_circle(r.position + p * r.size, s * 0.092, Palette.PIP, true, -1.0, true)


## An enamel mug upside down. `up` from 0 to 1 lifts it away.
static func mug(ci: CanvasItem, r: Rect2, up: float, edge: Color) -> void:
	if up >= 1.0:
		return
	var a := 1.0 - up * up
	var rim: Color = Palette.RIM if edge == Palette.PIP else Palette.DUSK["guide"]
	var o := Vector2(0, -r.size.y * 0.9 * up)
	var w := r.size.x
	var h := r.size.y
	var c := r.position + o
	var body := PackedVector2Array([c + Vector2(w * 0.15, 3), c + Vector2(w * 0.20, 0), c + Vector2(w * 0.80, 0), c + Vector2(w * 0.85, 3), c + Vector2(w * 0.94, h * 0.93), c + Vector2(w * 0.06, h * 0.93)])
	ci.draw_arc(c + Vector2(w * 0.90, h * 0.47), h * 0.20, -PI * 0.52, PI * 0.52, 20, Color(edge, a), 6.0, true)
	ci.draw_arc(c + Vector2(w * 0.90, h * 0.47), h * 0.20, -PI * 0.52, PI * 0.52, 20, Color(Palette.ENAMEL, a), 3.0, true)
	ci.draw_colored_polygon(body, Color(Palette.ENAMEL, a))
	# Carved strokes on the shaded side, as in a print.
	for k in 4:
		var x := w * (0.70 + k * 0.05)
		ci.draw_line(c + Vector2(x, h * (0.16 + k * 0.05)), c + Vector2(x + w * 0.025, h * 0.80), Color(Palette.RIM, 0.45 * a), 1.5, true)
	var line := body.duplicate()
	line.append(body[0])
	ci.draw_polyline(line, Color(edge, a), 2.5, true)
	ci.draw_line(c + Vector2(w * 0.04, h * 0.95), c + Vector2(w * 0.96, h * 0.95), Color(rim, a), 5.0, true)


## How high a fish of this length is.
static func height(length: float, tall: float) -> float:
	return minf(tall, length * 0.56)


## A fish from its nose at the right to its tail at the left end `at`, `length` long and at most `tall` high.
static func fish(ci: CanvasItem, at: Vector2, length: float, tall: float, fill: Color, line: Color, carve: Color, ghost: float) -> void:
	if length < 3.0:
		return
	var h := height(length, tall) / 2.0
	var tail := minf(h * 1.3, length * 0.28)
	var head := minf(h * 1.7, length * 0.42)
	var back := length - head
	var top := PackedVector2Array()
	var n := 14
	for i in n + 1:  # from the root of the tail to the nose
		var t := float(i) / n
		var x := lerpf(tail * 0.8, length, t)
		var y := h
		if x < tail * 0.8 + h * 1.6:
			y = lerpf(h * 0.28, h, smoothstep(0.0, 1.0, (x - tail * 0.8) / (h * 1.6)))
		if x > back:
			y = minf(y, h * sqrt(maxf(0.0, 1.0 - pow((x - back) / head, 2.2))))
		top.append(Vector2(x, -y))
	var body := PackedVector2Array([at + Vector2(0, -h * 0.95), at + Vector2(tail * 0.45, 0) + Vector2(0, -h * 0.30)])
	for p in top:
		body.append(at + p)
	for i in range(top.size() - 2, -1, -1):
		body.append(at + Vector2(top[i].x, -top[i].y))
	body.append(at + Vector2(tail * 0.45, h * 0.30))
	body.append(at + Vector2(0, h * 0.95))
	body.append(at + Vector2(tail * 0.32, 0))
	var outline := body.duplicate()
	outline.append(body[0])
	if ghost > 0.0:
		for i in range(0, outline.size() - 1):
			ci.draw_dashed_line(outline[i], outline[i + 1], line, 2.0, 5.0, true, true)
		return
	if Geometry2D.triangulate_polygon(body).is_empty():
		return
	ci.draw_colored_polygon(body, fill)
	if h > 7.0:
		_carve(ci, at, length, h, tail, back, carve)
		var fin := PackedVector2Array([at + Vector2(back * 0.62, -h * 0.92), at + Vector2(back * 0.50 , -h * 1.45), at + Vector2(back * 0.86, -h * 0.98)])
		ci.draw_colored_polygon(fin, fill)
		ci.draw_polyline(PackedVector2Array([fin[0], fin[1], fin[2]]), line, 2.0, true)
	ci.draw_polyline(outline, line, clampf(h * 0.13, 1.2, 3.0), true)
	var eye := at + Vector2(back + head * 0.52, -h * 0.26)
	ci.draw_circle(eye, maxf(1.0, h * 0.20), carve, true, -1.0, true)
	ci.draw_circle(eye + Vector2(h * 0.05, 0), maxf(0.7, h * 0.10), line, true, -1.0, true)
	if h > 7.0:
		ci.draw_arc(at + Vector2(back + head * 0.60, h * 0.06), h * 0.36, PI * 0.10, PI * 0.62, 12, line, 2.0, true)  # a smile
		ci.draw_arc(at + Vector2(back - h * 0.35, 0), h * 0.86, -PI * 0.32, PI * 0.32, 14, line, 2.0, true)  # the gill


## Rows of scales, cut out like gouge marks.
static func _carve(ci: CanvasItem, at: Vector2, length: float, h: float, tail: float, back: float, carve: Color) -> void:
	var step := h * 0.62
	var x := tail * 0.8 + h * 1.0
	var row := 0
	while x < back - h * 0.2:
		for y in ([-0.45, 0.0, 0.45] if row % 2 == 0 else [-0.22, 0.22]):
			ci.draw_arc(at + Vector2(x, y * h), h * 0.20, -PI * 0.42, PI * 0.42, 8, Color(carve, 0.85), 1.6, true)
		x += step
		row += 1
	for y in [-0.5, 0.0, 0.5]:
		ci.draw_line(at + Vector2(tail * 0.22 + absf(y) * -tail * 0.1, y * h * 0.9), at + Vector2(tail * 0.62, y * h * 0.4), Color(carve, 0.8), 1.4, true)
