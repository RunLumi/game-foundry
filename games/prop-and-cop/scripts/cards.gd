extends RefCounted
## Draws playing cards: index in two corners, the usual pattern of pips, a large ace, court figures that stand on
## their heads at the other end, and a patterned back. Everything is drawn at the size it is shown, so it is sharp
## on every screen. The figures are this game's own (art/).

const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")
const COURTS = preload("res://assets/courts.png")

const RATIO := 1.56  # height over width
const RANKS := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
## Which of the four figures of a sheet belongs to clubs, diamonds, hearts and spades.
const WHO := [1, 2, 3, 0]
## Where the pips stand, in parts of the field between the corners; those below the middle stand on their heads.
const COLS := [0.0, 0.5, 1.0]
const PIPS := {
	2: [[1, 0.0], [1, 1.0]], 3: [[1, 0.0], [1, 0.5], [1, 1.0]],
	4: [[0, 0.0], [2, 0.0], [0, 1.0], [2, 1.0]], 5: [[0, 0.0], [2, 0.0], [1, 0.5], [0, 1.0], [2, 1.0]],
	6: [[0, 0.0], [2, 0.0], [0, 0.5], [2, 0.5], [0, 1.0], [2, 1.0]],
	7: [[0, 0.0], [2, 0.0], [1, 0.25], [0, 0.5], [2, 0.5], [0, 1.0], [2, 1.0]],
	8: [[0, 0.0], [2, 0.0], [1, 0.25], [0, 0.5], [2, 0.5], [1, 0.75], [0, 1.0], [2, 1.0]],
	9: [[0, 0.0], [2, 0.0], [0, 0.333], [2, 0.333], [1, 0.5], [0, 0.667], [2, 0.667], [0, 1.0], [2, 1.0]],
	10: [[0, 0.0], [2, 0.0], [1, 0.167], [0, 0.333], [2, 0.333], [0, 0.667], [2, 0.667], [1, 0.833], [0, 1.0], [2, 1.0]],
}

static var four_colors := false
static var _shapes: Array = []


static func ink(suit: int) -> Color:
	if Display.high_contrast:
		return (Palette.FOUR_STRONG if four_colors else Palette.TWO_STRONG)[suit]
	return (Palette.FOUR if four_colors else Palette.TWO)[suit]


## The outline of a suit in a square from -0.5 to 0.5.
static func _shape(suit: int) -> PackedVector2Array:
	if _shapes.is_empty():
		_shapes = [_club(), _diamond(), _heart(), _spade()]
	return _shapes[suit]


static func _curve(points: Array) -> PackedVector2Array:
	var c := Curve2D.new()
	c.bake_interval = 0.02
	for p in points:
		c.add_point(p[0], p[1] if p.size() > 1 else Vector2.ZERO, p[2] if p.size() > 2 else Vector2.ZERO)
	return c.get_baked_points()


static func _heart() -> PackedVector2Array:
	return _closed(_curve([[Vector2(0, -0.25), Vector2(), Vector2(-0.08, -0.25)], [Vector2(-0.47, -0.16), Vector2(0.0, -0.36), Vector2(0.0, 0.24)],
		[Vector2(0, 0.49), Vector2(-0.10, -0.16), Vector2(0.10, -0.16)], [Vector2(0.47, -0.16), Vector2(0.0, 0.24), Vector2(0.0, -0.36)], [Vector2(0, -0.25), Vector2(0.08, -0.25), Vector2()]]))


static func _spade() -> PackedVector2Array:
	return _closed(_curve([[Vector2(0, -0.5), Vector2(), Vector2(0.08, 0.2)], [Vector2(0.46, 0.1), Vector2(0.0, -0.2), Vector2(0.0, 0.3)],
		[Vector2(0.06, 0.2), Vector2(0.1, 0.16), Vector2(0.02, 0.16)], [Vector2(0.2, 0.49), Vector2(-0.12, 0.0), Vector2()], [Vector2(-0.2, 0.49), Vector2(), Vector2(0.12, 0.0)],
		[Vector2(-0.06, 0.2), Vector2(-0.02, 0.16), Vector2(-0.1, 0.16)], [Vector2(-0.46, 0.1), Vector2(0.0, 0.3), Vector2(0.0, -0.2)], [Vector2(0, -0.5), Vector2(-0.08, 0.2), Vector2()]]))


static func _diamond() -> PackedVector2Array:
	return _closed(_curve([[Vector2(0, -0.5), Vector2(), Vector2(0.06, 0.14)], [Vector2(0.38, 0), Vector2(-0.14, -0.1), Vector2(-0.14, 0.1)], [Vector2(0, 0.5), Vector2(0.06, -0.14), Vector2(-0.06, -0.14)],
		[Vector2(-0.38, 0), Vector2(0.14, 0.1), Vector2(0.14, -0.1)], [Vector2(0, -0.5), Vector2(-0.06, 0.14), Vector2()]]))


static func _club() -> PackedVector2Array:
	var out := PackedVector2Array()
	# Three leaves and a foot, walked round as one outline.
	for leaf in [[Vector2(-0.235, 0.1), 0.225, 62.0, 318.0], [Vector2(0, -0.255), 0.235, 148.0, 392.0], [Vector2(0.235, 0.1), 0.225, 222.0, 478.0]]:
		for k in 15:
			var a := deg_to_rad(lerpf(leaf[2], leaf[3], k / 14.0))
			out.append(leaf[0] + Vector2(cos(a), sin(a)) * leaf[1])
	out.append_array(PackedVector2Array([Vector2(0.05, 0.22), Vector2(0.09, 0.38), Vector2(0.2, 0.49), Vector2(-0.2, 0.49), Vector2(-0.09, 0.38), Vector2(-0.05, 0.22)]))
	return out


static func _closed(p: PackedVector2Array) -> PackedVector2Array:
	while p.size() > 1 and p[0].distance_to(p[-1]) < 0.012:
		p.remove_at(p.size() - 1)
	return p


static func pip(ci: CanvasItem, suit: int, at: Vector2, size: float, tint: Color, down: bool = false) -> void:
	var pts := PackedVector2Array()
	for p in _shape(suit):
		pts.append(at + (-p if down else p) * size)
	ci.draw_colored_polygon(pts, tint)
	pts.append(pts[0])
	ci.draw_polyline(pts, tint, maxf(0.6, size * 0.03), true)


static func _round(ci: CanvasItem, r: Rect2, fill: Color, edge: Color, wide: float, corner: float, drop: bool) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(int(corner))
	s.corner_detail = 10
	s.border_color = edge
	s.set_border_width_all(int(ceilf(wide)))
	s.anti_aliasing = true
	if drop:
		s.shadow_color = Color(0, 0, 0, 0.32)
		s.shadow_size = 3
		s.shadow_offset = Vector2(0, 2)
	ci.draw_style_box(s, r)


## `glow`: a ring around the card (the winner, a hint); clear for none. `dim`: it may not be played now.
static func draw(ci: CanvasItem, r: Rect2, card: int, font: Font, glow: Color = Color.TRANSPARENT, dim: bool = false, drop: bool = true) -> void:
	var w := r.size.x
	if w < 8.0:
		return  # the page has no size yet
	var suit := card / 13
	var rank := card % 13
	var tint := ink(suit)
	var corner := maxf(4.0, w * 0.09)
	if glow.a > 0.0:
		_round(ci, r.grow(4.0), glow, Palette.NAVY, 1.0, corner + 4.0, false)
	_round(ci, r, Palette.CARD, Palette.CARD_EDGE, 1.0, corner, drop)
	if rank >= 9 and rank <= 11:
		_court(ci, r, rank - 9, WHO[suit], tint)
	elif rank == 12:
		pip(ci, suit, r.get_center(), w * 0.35, tint)
	else:
		_field(ci, r, rank + 2, suit, tint)
	_corners(ci, r, suit, RANKS[rank], font, tint)
	if dim:
		_round(ci, r, Color(0.45, 0.43, 0.38, 0.42), Color(0, 0, 0, 0), 0.0, corner, false)


static func _corners(ci: CanvasItem, r: Rect2, suit: int, text: String, font: Font, tint: Color) -> void:
	var w := r.size.x
	var px := int(w * 0.40)
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var squeeze := minf(1.0, w * 0.35 / size)
	for flip in [false, true]:
		ci.draw_set_transform(r.end if flip else r.position, PI if flip else 0.0)
		var mid := w * 0.235
		ci.draw_set_transform_matrix(Transform2D(PI if flip else 0.0, Vector2(squeeze, 1), 0.0, r.end if flip else r.position))
		ci.draw_string(font, Vector2(mid / squeeze - size / 2.0, w * 0.385), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)
		ci.draw_set_transform(r.end if flip else r.position, PI if flip else 0.0)
		pip(ci, suit, Vector2(mid, w * 0.565), w * 0.25, tint)
	ci.draw_set_transform(Vector2.ZERO)


static func _field(ci: CanvasItem, r: Rect2, n: int, suit: int, tint: Color) -> void:
	var w := r.size.x
	var field := Rect2(r.position + Vector2(w * 0.38, w * 0.17), Vector2(w * 0.24, r.size.y - w * 0.34))
	# The corners take the left of the upper half and the right of the lower half, so the pips lean with them.
	for p in PIPS[n]:
		var lean: float = lerpf(0.115, -0.115, p[1]) * w
		pip(ci, suit, field.position + Vector2(field.size.x * COLS[p[0]] + lean, field.size.y * p[1]), w * (0.17 if n > 3 else 0.22), tint, p[1] > 0.55)


static func _court(ci: CanvasItem, r: Rect2, sheet: int, who: int, tint: Color) -> void:
	var cell := Vector2(COURTS.get_width() / 4.0, COURTS.get_height() / 3.0)
	var w := r.size.x
	# Each figure has the half of the card beside its index; the two meet at a band in the middle.
	var box := Rect2(-w * 0.085, -r.size.y / 2.0 + w * 0.045, w * 0.555, r.size.y / 2.0 - w * 0.045)
	var wide := minf(cell.x, cell.y * box.size.x / box.size.y)
	var source := Rect2(Vector2(who * cell.x + (cell.x - wide) * 0.55, sheet * cell.y), Vector2(wide, cell.y))
	for flip in [false, true]:
		ci.draw_set_transform(r.get_center(), PI if flip else 0.0)
		ci.draw_texture_rect_region(COURTS, box, source)
		ci.draw_rect(box, Color(tint, 0.8), false, maxf(0.8, w * 0.012))
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_line(Vector2(r.position.x + w * 0.03, r.get_center().y), Vector2(r.end.x - w * 0.03, r.get_center().y), Palette.GOLD, maxf(1.5, w * 0.03), true)


## The back: crossed lines in the colour of the carriage, with a wheel in the middle.
static func back(ci: CanvasItem, r: Rect2) -> void:
	var w := r.size.x
	_round(ci, r, Palette.CARD, Palette.CARD_EDGE, 1.0, maxf(3.0, w * 0.09), true)
	var inner := r.grow(-maxf(1.5, w * 0.08))
	var red: Color = Palette.DAY["main"]
	ci.draw_rect(inner, red)
	if w < 14.0:
		return  # the dealer's mark: too small for a pattern
	var gap := maxf(3.0, w * 0.14)
	var span := inner.size.x + inner.size.y
	var x := gap / 2.0
	while x < span:
		for mirror in [false, true]:
			var a := Vector2(minf(x, inner.size.x), maxf(0.0, x - inner.size.x))
			var b := Vector2(maxf(0.0, x - inner.size.y), minf(x, inner.size.y))
			if mirror:
				a.x = inner.size.x - a.x
				b.x = inner.size.x - b.x
			ci.draw_line(inner.position + a, inner.position + b, Color(Palette.GOLD, 0.75), maxf(0.7, w * 0.014), true)
		x += gap
	ci.draw_circle(r.get_center(), w * 0.22, Palette.CARD, true, -1.0, true)
	ci.draw_arc(r.get_center(), w * 0.17, 0, TAU, 32, red, maxf(1.0, w * 0.035), true)
	for k in 4:
		var v := Vector2.from_angle(k * PI / 4.0) * w * 0.17
		ci.draw_line(r.get_center() - v, r.get_center() + v, red, maxf(0.8, w * 0.02), true)
