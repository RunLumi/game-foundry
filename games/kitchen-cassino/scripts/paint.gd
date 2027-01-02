extends RefCounted
## Small drawing helpers shared by the things on the table: suit shapes, paper with torn
## edges, masking tape, wood grain. Everything is drawn in code; nothing is a picture file.


static func ellipse(c: Vector2, rx: float, ry: float, n: int = 20) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in n:
		var t := TAU * i / float(n)
		pts.append(c + Vector2(cos(t) * rx, sin(t) * ry))
	return pts


static func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> PackedVector2Array:
	return PackedVector2Array([a, b, c, d])


## A line of width `w` as a filled shape, so it scales with the thing it belongs to.
static func stroke(a: Vector2, b: Vector2, w: float) -> PackedVector2Array:
	var n := (b - a).orthogonal().normalized() * w * 0.5
	return PackedVector2Array([a + n, b + n, b - n, a - n])


## The outlines of one suit (0 clubs, 1 diamonds, 2 hearts, 3 spades), `h` high, on `c`.
## Each entry is a filled polygon. `flip` turns it upside down (the lower half of a card).
static func suit_shapes(suit: int, c: Vector2, h: float, flip: bool = false) -> Array:
	var r := h * 0.5
	var out: Array = []
	match suit:
		1:
			out.append(_curved_diamond(r))
		2:
			out.append(_heart(r, false))
		3:
			out.append(_heart(r * 0.94, true, Vector2(0, -0.1 * r)))
			out.append(_stem(r))
		0:
			out.append(ellipse(Vector2(0, -0.5) * r, 0.44 * r, 0.44 * r, 18))
			out.append(ellipse(Vector2(-0.5, 0.18) * r, 0.44 * r, 0.44 * r, 18))
			out.append(ellipse(Vector2(0.5, 0.18) * r, 0.44 * r, 0.44 * r, 18))
			out.append(ellipse(Vector2(0, 0.02) * r, 0.22 * r, 0.22 * r, 10))
			out.append(_stem(r))
	for i in out.size():
		var pts: PackedVector2Array = out[i]
		for k in pts.size():
			pts[k] = c + (pts[k] * -1.0 if flip else pts[k])
		out[i] = pts
	return out


static func _curved_diamond(r: float) -> PackedVector2Array:
	var tips := [Vector2(0, -r), Vector2(r * 0.76, 0), Vector2(0, r), Vector2(-r * 0.76, 0)]
	var pts := PackedVector2Array()
	for i in 4:
		var a: Vector2 = tips[i]
		var b: Vector2 = tips[(i + 1) % 4]
		var mid := (a + b) * 0.5 * 0.84
		for k in 5:
			var t := k / 5.0
			pts.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	return pts


static func _heart(r: float, upside_down: bool, shift: Vector2 = Vector2.ZERO) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 30:
		var t := TAU * i / 30.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		var p := Vector2(x, -(y + 2.5)) * (r / 14.6)
		if upside_down:
			p.y = -p.y
		pts.append(p + shift)
	return pts


static func _stem(r: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.08, 0.12) * r, Vector2(0.08, 0.12) * r, Vector2(0.4, 1.0) * r, Vector2(-0.4, 1.0) * r])


static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color, smooth: bool = true) -> void:
	ci.draw_colored_polygon(pts, col)
	if smooth:
		var loop := pts.duplicate()
		loop.append(pts[0])
		ci.draw_polyline(loop, col, 1.0, true)


static func outline(ci: CanvasItem, pts: PackedVector2Array, col: Color, w: float = 1.0) -> void:
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, col, w, true)


static func draw_suit(ci: CanvasItem, suit: int, c: Vector2, h: float, col: Color, flip: bool = false) -> void:
	for pts in suit_shapes(suit, c, h, flip):
		fill(ci, pts, col)


## A rectangle of paper whose top and/or bottom were torn off a pad.
static func torn_paper(rect: Rect2, torn_top: bool, torn_bottom: bool, tooth: float = 5.0, seed_value: int = 3) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts := PackedVector2Array()
	var steps := maxi(4, int(rect.size.x / 11.0))
	for i in steps + 1:
		var x := rect.position.x + rect.size.x * i / float(steps)
		var y := rect.position.y + (rng.randf_range(0.0, tooth) if torn_top else 0.0)
		pts.append(Vector2(x, y))
	for i in steps + 1:
		var x := rect.end.x - rect.size.x * i / float(steps)
		var y := rect.end.y - (rng.randf_range(0.0, tooth) if torn_bottom else 0.0)
		pts.append(Vector2(x, y))
	return pts


static func paper(ci: CanvasItem, rect: Rect2, col: Color, torn_top: bool = false, torn_bottom: bool = false,
		seed_value: int = 3) -> void:
	var pts := torn_paper(rect, torn_top, torn_bottom, 5.0, seed_value)
	var shadow := pts.duplicate()
	for i in shadow.size():
		shadow[i] += Vector2(2, 4)
	ci.draw_colored_polygon(shadow, Color(0, 0, 0, 0.22))
	fill(ci, pts, col)


## A short strip of masking tape, a little skewed.
static func tape(ci: CanvasItem, c: Vector2, w: float, h: float, angle: float) -> void:
	var pts := PackedVector2Array([Vector2(-w / 2, -h / 2), Vector2(w / 2, -h / 2), Vector2(w / 2 - 3, 0),
		Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2), Vector2(-w / 2 + 3, 0)])
	var xf := Transform2D(angle, c)
	for i in pts.size():
		pts[i] = xf * pts[i]
	ci.draw_colored_polygon(pts, Color(0.93, 0.86, 0.66, 0.82))


## Wooden board with grain, for the drawer and the peg rail.
static func wood(ci: CanvasItem, rect: Rect2, base: Color, seed_value: int = 5) -> void:
	ci.draw_rect(rect, base)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var lines := int(rect.size.y / 9.0)
	for i in lines:
		var y := rect.position.y + 4.0 + i * 9.0 + rng.randf_range(-2.0, 2.0)
		var pts := PackedVector2Array()
		var phase := rng.randf() * TAU
		for k in 13:
			var x := rect.position.x + rect.size.x * k / 12.0
			pts.append(Vector2(x, clampf(y + sin(phase + k * 0.7) * 1.8, rect.position.y, rect.end.y)))
		ci.draw_polyline(pts, Color(base.darkened(0.3), 0.35), 1.0, true)


## Text centred on `c`, squeezed to `max_w` when it is wider.
static func text_centred(ci: CanvasItem, font: Font, c: Vector2, text: String, size: int, col: Color, max_w: float = 0.0) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var squeeze := 1.0 if max_w <= 0.0 or w <= max_w else max_w / w
	var base := (font.get_ascent(size) - font.get_descent(size)) / 2.0
	ci.draw_set_transform(c, 0.0, Vector2(squeeze, 1.0))
	ci.draw_string(font, Vector2(-w / 2.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	ci.draw_set_transform(Vector2.ZERO)
