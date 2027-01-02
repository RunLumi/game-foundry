extends RefCounted
## The printed deck, drawn in code for this game. A face is a list of drawing operations
## (a "plan"), so tests/test_card_deck.gd can check what is on each card without a screen.
##
## Standard layout: rank and suit in two corners, the usual pip places for 2 to 10, one large
## ace, and mirrored court figures (drawn here, point-symmetric like a real deck). The frame
## of a court card is notched around the two indices so the figures stay large on a phone.

const Tokens = preload("res://scripts/theme.gd")
const Paint = preload("res://scripts/paint.gd")
const Rules = preload("res://scripts/rules.gd")

const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
## Where the pips of 2..10 go: x 0 left column, 0.5 middle, 1 right; y 0 top .. 1 bottom.
const PIPS := {
	2: [Vector2(0.5, 0.0), Vector2(0.5, 1.0)],
	3: [Vector2(0.5, 0.0), Vector2(0.5, 0.5), Vector2(0.5, 1.0)],
	4: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)],
	5: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.5), Vector2(0, 1), Vector2(1, 1)],
	6: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 1), Vector2(1, 1)],
	7: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.25), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0, 1), Vector2(1, 1)],
	8: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.25), Vector2(0, 0.5), Vector2(1, 0.5), Vector2(0.5, 0.75), Vector2(0, 1), Vector2(1, 1)],
	9: [Vector2(0, 0), Vector2(1, 0), Vector2(0, 0.333), Vector2(1, 0.333), Vector2(0.5, 0.5), Vector2(0, 0.667), Vector2(1, 0.667), Vector2(0, 1), Vector2(1, 1)],
	10: [Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 0.167), Vector2(0, 0.333), Vector2(1, 0.333), Vector2(0, 0.667), Vector2(1, 0.667), Vector2(0.5, 0.833), Vector2(0, 1), Vector2(1, 1)],
}

const SKIN := Color("#F0C49C")
const GOLD := Color("#E3AE33")
const STEEL := Color("#B9C2C8")
const ROBE := {10: Color("#2F6B4B"), 11: Color("#2C5A87"), 12: Color("#A8332A")}
const HAIR := {10: Color("#B4621F"), 11: Color("#4E2C16"), 12: Color("#D5D0C4")}
const COURT_GROUND := Color("#F9ECC2")

static var _cache := {}


static func rank_text(card: int) -> String:
	return RANKS[Rules.rank(card)]


static func ink_of(card: int, four: bool) -> Color:
	match Rules.suit(card):
		0:
			return Tokens.SUIT_GREEN if four else Tokens.INK
		1:
			return Tokens.SUIT_BLUE if four else Tokens.ENAMEL_RED
		2:
			return Tokens.ENAMEL_RED
	return Tokens.INK


static func radius(sz: Vector2) -> int:
	return int(round(sz.x * 0.1))


static func index_size(sz: Vector2) -> int:
	var k := 0.38 if Tokens.large else 0.34
	return int(clampf(round(sz.x * k), 17.0, 36.0))


static func plan(card: int, sz: Vector2, four: bool) -> Array:
	var key := "%d:%d:%d:%d:%d" % [card, int(sz.x), int(sz.y), int(four), int(Tokens.large)]
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 600:
		_cache.clear()
	var ops: Array = []
	var col := ink_of(card, four)
	var suit := Rules.suit(card)
	var r := Rules.rank(card)
	var fs := index_size(sz)
	var colw := sz.x * 0.26
	var ix := sz.x * 0.03 + colw / 2.0
	var rank_c := Vector2(ix, sz.y * 0.025 + fs * 0.56)
	var suit_h := fs * 0.6
	var suit_c := Vector2(ix, rank_c.y + fs * 0.56 + suit_h * 0.5)
	if r >= 10:
		_court(ops, r, suit, col, sz, suit_c.y + suit_h * 0.5 + 3.0, sz.x * 0.03 + colw + sz.x * 0.025)
	elif r == 0:
		_ace(ops, suit, col, sz)
	else:
		var pip := minf(sz.x * 0.165, sz.y * 0.13)
		for p in PIPS[r + 1]:
			var at := Vector2(sz.x * lerpf(0.39, 0.61, p.x), sz.y * lerpf(0.16, 0.84, p.y))
			for pts in Paint.suit_shapes(suit, at, pip, p.y > 0.55):
				ops.append({"op": "poly", "pts": pts, "color": col, "part": "pip", "pip": at})
	# The two indices, the second one turned about the middle of the card.
	for turned in [false, true]:
		var a := _turn(rank_c, sz) if turned else rank_c
		var b := _turn(suit_c, sz) if turned else suit_c
		ops.append({"op": "text", "pos": a, "text": RANKS[r], "size": fs, "color": col, "max": colw, "turned": turned, "part": "index"})
		for pts in Paint.suit_shapes(suit, b, suit_h, turned):
			ops.append({"op": "poly", "pts": pts, "color": col, "part": "index_suit"})
	_cache[key] = ops
	return ops


static func _turn(p: Vector2, sz: Vector2) -> Vector2:
	return sz - p


static func _ace(ops: Array, suit: int, col: Color, sz: Vector2) -> void:
	var c := sz / 2.0
	var h := minf(sz.x * 0.5, sz.y * 0.36)
	if suit == 3:
		ops.append({"op": "line", "pts": _closed(Paint.ellipse(c, sz.x * 0.35, sz.x * 0.35, 40)), "color": col, "w": 1.2, "part": "ace"})
		for i in 16:
			var t := TAU * i / 16.0
			ops.append({"op": "poly", "pts": Paint.ellipse(c + Vector2(cos(t), sin(t)) * sz.x * 0.31, sz.x * 0.018, sz.x * 0.018, 8), "color": col, "part": "ace"})
		h *= 0.86
	for pts in Paint.suit_shapes(suit, c, h):
		ops.append({"op": "poly", "pts": pts, "color": col, "part": "ace"})


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	pts.append(pts[0])
	return pts


## The two figures. `top` collects the upper one; the lower is the same shapes turned about.
static func _court(ops: Array, r: int, suit: int, col: Color, sz: Vector2, notch_y: float, notch_x: float) -> void:
	var mx := sz.x * 0.07
	var my := sz.y * 0.05
	var ny := minf(notch_y, sz.y * 0.47)
	var nx := minf(notch_x, sz.x * 0.42)
	var frame := PackedVector2Array([Vector2(nx, my), Vector2(sz.x - mx, my), Vector2(sz.x - mx, sz.y - ny),
		Vector2(sz.x - nx, sz.y - ny), Vector2(sz.x - nx, sz.y - my), Vector2(mx, sz.y - my), Vector2(mx, ny), Vector2(nx, ny)])
	ops.append({"op": "poly", "pts": frame, "color": COURT_GROUND, "part": "frame"})
	var box := Rect2(nx, my, sz.x - mx - nx, sz.y / 2.0 - my)
	var top: Array = []
	_figure(top, r, box)
	var pip_at := Vector2(0.14, 0.15) if r == 12 else Vector2(0.86, 0.36)
	for pts in Paint.suit_shapes(suit, box.position + pip_at * box.size, box.size.x * 0.22):
		top.append({"op": "poly", "pts": pts, "color": col})
	for half in 2:
		for src in top:
			var op: Dictionary = src.duplicate()
			var pts := PackedVector2Array(src["pts"])
			if half == 1:
				for i in pts.size():
					pts[i] = _turn(pts[i], sz)
			op["pts"] = pts
			op["part"] = "court"
			op["half"] = half
			ops.append(op)
	# The sash that divides the halves, and the frame line.
	var mid := sz.y / 2.0
	ops.append({"op": "poly", "pts": Paint.quad(Vector2(mx, mid - sz.y * 0.018), Vector2(sz.x - mx, mid - sz.y * 0.018),
		Vector2(sz.x - mx, mid + sz.y * 0.018), Vector2(mx, mid + sz.y * 0.018)), "color": Tokens.BUTTER, "part": "sash"})
	for dy in [-0.018, 0.018]:
		ops.append({"op": "line", "pts": PackedVector2Array([Vector2(mx, mid + sz.y * dy), Vector2(sz.x - mx, mid + sz.y * dy)]), "color": Tokens.INK, "w": 1.0, "part": "sash"})
	ops.append({"op": "line", "pts": _closed(PackedVector2Array(frame)), "color": col, "w": 1.4, "part": "frame"})


static func _figure(ops: Array, r: int, box: Rect2) -> void:
	var robe: Color = ROBE[r]
	var hair: Color = HAIR[r]
	var ink := Tokens.INK
	var red := Tokens.ENAMEL_RED
	var white := Tokens.CARD_WHITE
	# Body.
	_shape(ops, box, [0.0, 1.0, 0.03, 0.8, 0.22, 0.63, 0.78, 0.63, 0.97, 0.8, 1.0, 1.0], robe, ink)
	_shape(ops, box, [0.4, 0.66, 0.6, 0.66, 0.65, 1.0, 0.35, 1.0], Tokens.BUTTER, ink)
	for y in [0.77, 0.9]:
		_dot(ops, box, 0.5, y, 0.035, red if r != 12 else Tokens.ENAMEL_BLUE)
	_bar(ops, box, Vector2(0.09, 0.8), Vector2(0.3, 0.99), 0.07, white)
	_bar(ops, box, Vector2(0.91, 0.8), Vector2(0.7, 0.99), 0.07, white)
	# Hair behind the head.
	if r == 11:
		_shape(ops, box, [0.33, 0.18, 0.67, 0.18, 0.79, 0.4, 0.74, 0.62, 0.63, 0.65, 0.6, 0.45, 0.4, 0.45, 0.37, 0.65, 0.26, 0.62, 0.21, 0.4], hair, ink)
	elif r == 10:
		_shape(ops, box, [0.32, 0.18, 0.68, 0.18, 0.76, 0.5, 0.64, 0.52, 0.36, 0.52, 0.24, 0.5], hair, ink)
	else:
		_shape(ops, box, [0.3, 0.2, 0.7, 0.2, 0.76, 0.46, 0.24, 0.46], hair, ink)
	# Neck, face, features.
	_shape(ops, box, [0.43, 0.5, 0.57, 0.5, 0.58, 0.66, 0.42, 0.66], SKIN, ink)
	_oval(ops, box, Vector2(0.5, 0.36), Vector2(0.17, 0.2), SKIN, ink)
	for x in [0.43, 0.57]:
		_dot(ops, box, x, 0.33, 0.028, ink)
		_line(ops, box, [x - 0.05, 0.28, x + 0.04, 0.27], ink, 0.8)
	_line(ops, box, [0.5, 0.34, 0.475, 0.41, 0.51, 0.42], ink, 0.8)
	_shape(ops, box, [0.3, 0.64, 0.4, 0.6, 0.5, 0.69, 0.6, 0.6, 0.7, 0.64, 0.59, 0.75, 0.5, 0.72, 0.41, 0.75], white, ink)
	if r == 12:
		_shape(ops, box, [0.33, 0.4, 0.43, 0.46, 0.5, 0.44, 0.57, 0.46, 0.67, 0.4, 0.64, 0.6, 0.5, 0.7, 0.36, 0.6], hair, ink)
		_line(ops, box, [0.39, 0.475, 0.46, 0.45, 0.5, 0.465, 0.54, 0.45, 0.61, 0.475], ink, 1.0)
		_line(ops, box, [0.43, 0.56, 0.46, 0.62], ink, 0.7)
		_line(ops, box, [0.57, 0.56, 0.54, 0.62], ink, 0.7)
		_shape(ops, box, [0.3, 0.22, 0.27, 0.02, 0.39, 0.11, 0.5, 0.0, 0.61, 0.11, 0.73, 0.02, 0.7, 0.22], GOLD, ink)
		for x in [0.38, 0.5, 0.62]:
			_dot(ops, box, x, 0.17, 0.032, red if x == 0.5 else Tokens.ENAMEL_BLUE)
		# Sword, held upright.
		_bar(ops, box, Vector2(0.9, 0.78), Vector2(0.9, 0.12), 0.075, STEEL, ink)
		_shape(ops, box, [0.86, 0.13, 0.9, 0.02, 0.94, 0.13], STEEL, ink)
		_bar(ops, box, Vector2(0.8, 0.76), Vector2(1.0, 0.76), 0.06, GOLD, ink)
		_bar(ops, box, Vector2(0.9, 0.78), Vector2(0.9, 0.94), 0.055, Color("#6B3E1F"), ink)
		_dot(ops, box, 0.89, 0.85, 0.07, SKIN, ink)
	elif r == 11:
		_shape(ops, box, [0.44, 0.47, 0.48, 0.45, 0.5, 0.465, 0.52, 0.45, 0.56, 0.47, 0.5, 0.505], red)
		for x in [0.33, 0.67]:
			_dot(ops, box, x, 0.47, 0.03, GOLD, ink)
		_shape(ops, box, [0.34, 0.22, 0.33, 0.07, 0.42, 0.14, 0.5, 0.04, 0.58, 0.14, 0.67, 0.07, 0.66, 0.22], GOLD, ink)
		for p in [Vector2(0.33, 0.06), Vector2(0.5, 0.03), Vector2(0.67, 0.06)]:
			_dot(ops, box, p.x, p.y, 0.032, white, ink)
		# A tulip.
		_bar(ops, box, Vector2(0.14, 0.98), Vector2(0.13, 0.46), 0.04, Color("#3E7A3A"))
		_shape(ops, box, [0.13, 0.8, 0.02, 0.62, 0.12, 0.68], Color("#3E7A3A"), ink)
		_shape(ops, box, [0.03, 0.32, 0.08, 0.4, 0.13, 0.29, 0.18, 0.4, 0.23, 0.32, 0.22, 0.46, 0.13, 0.52, 0.04, 0.46], Color("#C4412F"), ink)
		_dot(ops, box, 0.14, 0.76, 0.065, SKIN, ink)
	else:
		_line(ops, box, [0.45, 0.47, 0.5, 0.49, 0.56, 0.465], ink, 1.0)
		_shape(ops, box, [0.26, 0.25, 0.29, 0.1, 0.47, 0.04, 0.72, 0.07, 0.79, 0.21, 0.72, 0.25, 0.5, 0.2], red, ink)
		_shape(ops, box, [0.69, 0.12, 0.84, 0.01, 0.99, 0.02, 0.9, 0.09, 0.73, 0.17], Tokens.BUTTER, ink)
		_line(ops, box, [0.71, 0.15, 0.94, 0.035], ink, 0.8)
		# A halberd.
		_bar(ops, box, Vector2(0.13, 1.0), Vector2(0.11, 0.1), 0.05, Color("#7A4A22"), ink)
		_shape(ops, box, [0.12, 0.12, 0.25, 0.15, 0.27, 0.24, 0.22, 0.33, 0.12, 0.28], STEEL, ink)
		_shape(ops, box, [0.08, 0.13, 0.11, 0.01, 0.15, 0.13], STEEL, ink)
		_dot(ops, box, 0.125, 0.72, 0.065, SKIN, ink)


static func _at(box: Rect2, u: float, v: float) -> Vector2:
	return box.position + Vector2(u, v) * box.size


static func _shape(ops: Array, box: Rect2, uv: Array, fill: Color, edge: Variant = null) -> void:
	var pts := PackedVector2Array()
	for i in range(0, uv.size(), 2):
		pts.append(_at(box, uv[i], uv[i + 1]))
	ops.append({"op": "poly", "pts": pts, "color": fill})
	if edge != null:
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		ops.append({"op": "line", "pts": loop, "color": edge, "w": 0.8})


static func _oval(ops: Array, box: Rect2, c: Vector2, r: Vector2, fill: Color, edge: Variant = null) -> void:
	var pts := Paint.ellipse(_at(box, c.x, c.y), r.x * box.size.x, r.y * box.size.y, 20)
	ops.append({"op": "poly", "pts": pts, "color": fill})
	if edge != null:
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		ops.append({"op": "line", "pts": loop, "color": edge, "w": 0.8})


static func _dot(ops: Array, box: Rect2, u: float, v: float, r: float, fill: Color, edge: Variant = null) -> void:
	var rad := maxf(0.7, r * box.size.x)
	var pts := Paint.ellipse(_at(box, u, v), rad, rad, 10)
	ops.append({"op": "poly", "pts": pts, "color": fill})
	if edge != null:
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		ops.append({"op": "line", "pts": loop, "color": edge, "w": 0.6})


static func _bar(ops: Array, box: Rect2, a: Vector2, b: Vector2, w: float, fill: Color, edge: Variant = null) -> void:
	var pts := Paint.stroke(_at(box, a.x, a.y), _at(box, b.x, b.y), maxf(1.0, w * box.size.x))
	ops.append({"op": "poly", "pts": pts, "color": fill})
	if edge != null:
		var loop := PackedVector2Array(pts)
		loop.append(pts[0])
		ops.append({"op": "line", "pts": loop, "color": edge, "w": 0.6})


static func _line(ops: Array, box: Rect2, uv: Array, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in range(0, uv.size(), 2):
		pts.append(_at(box, uv[i], uv[i + 1]))
	ops.append({"op": "line", "pts": pts, "color": col, "w": w})


## The back: a red field in a paper margin, a fine lattice and a clothes peg in the middle.
static func back_plan(sz: Vector2) -> Array:
	var key := "back:%d:%d" % [int(sz.x), int(sz.y)]
	if _cache.has(key):
		return _cache[key]
	var ops: Array = []
	var m := maxf(2.5, sz.x * 0.08)
	var field := Rect2(Vector2(m, m), sz - Vector2(m, m) * 2.0)
	var poly := Paint.quad(field.position, Vector2(field.end.x, field.position.y), field.end, Vector2(field.position.x, field.end.y))
	ops.append({"op": "poly", "pts": poly, "color": Tokens.ENAMEL_RED, "part": "field"})
	var step := maxf(5.0, sz.x * 0.15)
	var line_col := Color(Tokens.PAPER, 0.42)
	var reach := field.size.x + field.size.y
	var d := step
	while d < reach:
		for slope in [1.0, -1.0]:
			var x0 := field.position.x if slope > 0 else field.end.x
			var a := Vector2(x0 + slope * d, field.position.y)
			var b := Vector2(x0 + slope * (d - field.size.y), field.end.y)
			for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, b]), poly):
				if seg.size() >= 2:
					ops.append({"op": "line", "pts": seg, "color": line_col, "w": 1.0, "part": "lattice"})
		d += step
	var inner := field.grow(-maxf(1.5, sz.x * 0.035))
	ops.append({"op": "line", "pts": PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end,
		Vector2(inner.position.x, inner.end.y), inner.position]), "color": Color(Tokens.PAPER, 0.85), "w": 1.0, "part": "rule"})
	var c := sz / 2.0
	ops.append({"op": "poly", "pts": Paint.ellipse(c, sz.x * 0.24, sz.x * 0.3, 28), "color": Tokens.PAPER, "part": "medallion"})
	var pw := sz.x * 0.13
	var ph := sz.x * 0.44
	for side in [-1.0, 1.0]:
		ops.append({"op": "poly", "pts": Paint.quad(c + Vector2(side * pw * 0.75, -ph / 2), c + Vector2(side * pw * 0.08, -ph / 2),
			c + Vector2(side * pw * 0.08, ph / 2), c + Vector2(side * pw * 0.45, ph / 2)), "color": Tokens.ENAMEL_RED, "part": "peg"})
	ops.append({"op": "line", "pts": PackedVector2Array([c + Vector2(-pw, ph * 0.02), c + Vector2(pw, -ph * 0.08), c + Vector2(-pw, -ph * 0.02)]),
		"color": Tokens.INK, "w": 1.0, "part": "peg"})
	_cache[key] = ops
	return ops


static func paint(ci: CanvasItem, ops: Array, at: Transform2D) -> void:
	ci.draw_set_transform_matrix(at)
	for op in ops:
		match op["op"]:
			"poly":
				Paint.fill(ci, op["pts"], op["color"])
			"line":
				ci.draw_polyline(op["pts"], op["color"], op["w"], true)
			"text":
				var font := Tokens.title_font()
				var size: int = op["size"]
				var w := font.get_string_size(op["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
				var squeeze := 1.0 if w <= op["max"] else float(op["max"]) / w
				var base := (font.get_ascent(size) - font.get_descent(size)) / 2.0
				ci.draw_set_transform_matrix(at * Transform2D(PI if op["turned"] else 0.0, op["pos"]).scaled_local(Vector2(squeeze, 1.0)))
				ci.draw_string(font, Vector2(-w / 2.0, base), op["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size, op["color"])
				ci.draw_set_transform_matrix(at)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## The card stock under a face or a back: rounded, with a thin edge and a soft shadow.
static func stock(ci: CanvasItem, rect: Rect2, shadow: float = 3.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tokens.CARD_WHITE
	sb.set_corner_radius_all(radius(rect.size))
	sb.border_color = Color(Tokens.INK, 0.3)
	sb.set_border_width_all(1)
	sb.anti_aliasing = true
	if shadow > 0.0:
		sb.shadow_color = Color(0, 0, 0, 0.24)
		sb.shadow_size = int(shadow)
		sb.shadow_offset = Vector2(0, shadow * 0.7)
	ci.draw_style_box(sb, rect)


## A card's own space: its top left corner at zero, turned `angle` about its middle.
static func space(rect: Rect2, angle: float = 0.0) -> Transform2D:
	return Transform2D(angle, rect.get_center()) * Transform2D(0.0, -rect.size / 2.0)


static func draw_face(ci: CanvasItem, rect: Rect2, card: int, four: bool, shadow: float = 3.0, angle: float = 0.0) -> void:
	var xf := space(rect, angle)
	ci.draw_set_transform_matrix(xf)
	stock(ci, Rect2(Vector2.ZERO, rect.size), shadow)
	paint(ci, plan(card, rect.size, four), xf)


static func draw_back(ci: CanvasItem, rect: Rect2, shadow: float = 2.0, angle: float = 0.0) -> void:
	var xf := space(rect, angle)
	ci.draw_set_transform_matrix(xf)
	stock(ci, Rect2(Vector2.ZERO, rect.size), shadow)
	paint(ci, back_plan(rect.size), xf)


## The butter ring around a card or a build a move would use.
static func glow(ci: CanvasItem, rect: Rect2, corner: int, width: int = 4) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Tokens.BUTTER
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(corner + width)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, rect.grow(width))
