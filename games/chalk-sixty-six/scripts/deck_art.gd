extends RefCounted
## The printed deck of Chalk Sixty-Six, drawn by code: twenty faces (ace, ten, king, queen, jack
## in four suits) and one back. Each face has its index in two corners, the ace one large pip,
## the ten its ten pips, and the three courts a mirrored half figure: the jack with the tavern's
## piece of chalk, the queen with a flower, the king with a sceptre. The figures are this game's
## own drawings. Cards are ints 0..19: suit * 5 + rank, ranks J Q K 10 A from low to high.
const Chalk = preload("res://scripts/chalk.gd")

## Index letters are the international ones; they are not translated (a deck is printed once).
const RANK_INDEX := ["J", "Q", "K", "10", "A"]
const RANK_KEY := ["jack", "queen", "king", "ten", "ace"]
## The engine's suit numbers, in its own order (Rules.SUIT_NAMES is checked against this in tests).
const SUIT_KEY := ["hearts", "diamonds", "spades", "clubs"]
const SKIN := Color("#F0CFAE")
const GOLD := Color("#D9A93A")
const HAIR := [Color("#6B4423"), Color("#C9902F"), Color("#3A3A3F"), Color("#8C8C90")]

static var _shapes := {}
## A turn and shift put under everything a face draws (see draw_turned).
static var _base := Transform2D.IDENTITY


static func _at(ci: CanvasItem, origin: Vector2, turn: float = 0.0) -> void:
	ci.draw_set_transform_matrix(_base * Transform2D(turn, origin))


## A face drawn turned by `turn` round its middle at `centre`: the trump card under the pack.
static func draw_turned(ci: CanvasItem, centre: Vector2, size: Vector2, turn: float, card: int, four_colour: bool = false) -> void:
	_base = Transform2D(turn, centre)
	_at(ci, Vector2.ZERO)
	draw_face(ci, Rect2(-size * 0.5, size), card, four_colour)
	_base = Transform2D.IDENTITY
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


static func suit_of(card: int) -> int:
	return card / 5


static func rank_of(card: int) -> int:
	return card % 5


static func suit_ink(suit: int, four_colour: bool) -> Color:
	match SUIT_KEY[suit]:
		"hearts":
			return Chalk.CARD_RED
		"diamonds":
			return Chalk.CARD_BLUE if four_colour else Chalk.CARD_RED
		"clubs":
			return Chalk.CARD_GREEN if four_colour else Chalk.PAPER_INK
	return Chalk.PAPER_INK


## What a face is made of, in words: the tests compare these to be sure no two faces are alike
## and that every face carries its index twice.
static func plan(card: int) -> Dictionary:
	var rank := rank_of(card)
	var out := {"index": RANK_INDEX[rank], "suit": SUIT_KEY[suit_of(card)], "corners": 2, "pips": [], "court": ""}
	if rank == 4:
		out["pips"] = [Vector2(0.5, 0.5)]
	elif rank == 3:
		out["pips"] = ten_pips()
	else:
		out["court"] = RANK_KEY[rank]
	return out


## The ten's pips in the unit square of the pip field: four and four down the sides, two on the
## middle line, as on a printed ten.
static func ten_pips() -> Array:
	var out: Array = []
	for x in [0.0, 1.0]:
		for y in [0.06, 0.355, 0.645, 0.94]:
			out.append(Vector2(x, y))
	out.append(Vector2(0.5, 0.21))
	out.append(Vector2(0.5, 0.79))
	return out


## Where the corner index sits: the rectangle (in card units, 0..1) that must stay visible when
## cards overlap in a fan.
static func index_zone() -> Rect2:
	return Rect2(0.03, 0.025, 0.27, 0.34)


# --- drawing -------------------------------------------------------------------------------

static func draw_face(ci: CanvasItem, rect: Rect2, card: int, four_colour: bool = false, dim: bool = false) -> void:
	var w := rect.size.x
	var h := rect.size.y
	_stock(ci, rect, Chalk.PAPER if not dim else Chalk.PAPER.darkened(0.16))
	var suit := suit_of(card)
	var rank := rank_of(card)
	var ink := suit_ink(suit, four_colour)
	var font := Chalk.sans(700)
	var label: String = RANK_INDEX[rank]
	var px := int(round(w * (0.27 if rank != 3 else 0.235)))
	for corner in 2:
		# The second corner is the first turned half round the card's middle.
		_at(ci, rect.position + (Vector2.ZERO if corner == 0 else rect.size), 0.0 if corner == 0 else PI)
		var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var cx := w * 0.165
		ci.draw_string(font, Vector2(cx - tw * 0.5, h * 0.035 + font.get_ascent(px) * 0.86), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
		pip(ci, Vector2(cx, h * 0.035 + px * 0.98 + w * 0.085), w * 0.16, suit, ink)
	_at(ci, rect.position, 0.0)
	if rank == 4:
		pip(ci, Vector2(w * 0.5, h * 0.5), w * 0.5, suit, ink)
	elif rank == 3:
		var field := Rect2(w * 0.385, h * 0.13, w * 0.23, h * 0.74)
		for p: Vector2 in ten_pips():
			var at := field.position + p * field.size
			if p.y > 0.5:
				_at(ci, rect.position + at, PI)
				pip(ci, Vector2.ZERO, w * 0.15, suit, ink)
				_at(ci, rect.position, 0.0)
			else:
				pip(ci, at, w * 0.15, suit, ink)
	else:
		_court(ci, rect, rank, suit, ink)
	_at(ci, Vector2.ZERO, 0.0)


static func draw_back(ci: CanvasItem, rect: Rect2) -> void:
	_stock(ci, rect, Chalk.PAPER)
	var w := rect.size.x
	var inset := w * 0.07
	var field := rect.grow(-inset)
	var box := StyleBoxFlat.new()
	box.bg_color = Chalk.CARD_BACK
	box.set_corner_radius_all(int(w * 0.06))
	box.anti_aliasing = true
	ci.draw_style_box(box, field)
	# A fine lattice of chalk lines, clipped to the field, and a small lozenge in the middle.
	var step := w * 0.105
	var line := Color(Chalk.CARD_BACK_LINE, 0.55)
	var pad := w * 0.05
	var inner := field.grow(-pad)
	var n := int(ceil((inner.size.x + inner.size.y) / step))
	for i in range(-n, n + 1):
		for dir in [1.0, -1.0]:
			var a := Vector2(inner.position.x + i * step, inner.position.y)
			var b := a + Vector2(inner.size.y * dir, inner.size.y)
			var seg := _clip_x(a, b, inner.position.x, inner.end.x)
			if seg.size() == 2:
				ci.draw_line(seg[0], seg[1], line, maxf(1.0, w * 0.011), true)
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.border_color = Chalk.CARD_BACK_LINE
	frame.set_border_width_all(int(maxf(1.0, w * 0.02)))
	frame.set_corner_radius_all(int(w * 0.04))
	frame.anti_aliasing = true
	ci.draw_style_box(frame, inner)
	var c := rect.get_center()
	var r := w * 0.19
	_fill(ci, PackedVector2Array([c + Vector2(0, -r * 1.35), c + Vector2(r, 0), c + Vector2(0, r * 1.35), c + Vector2(-r, 0)]), Chalk.CARD_BACK)
	ci.draw_polyline(PackedVector2Array([c + Vector2(0, -r * 1.35), c + Vector2(r, 0), c + Vector2(0, r * 1.35), c + Vector2(-r, 0), c + Vector2(0, -r * 1.35)]),
		Chalk.CARD_BACK_LINE, maxf(1.0, w * 0.022), true)
	ci.draw_circle(c, w * 0.045, Chalk.CARD_BACK_LINE, true, -1.0, true)


static func _clip_x(a: Vector2, b: Vector2, x0: float, x1: float) -> Array:
	if is_equal_approx(a.x, b.x):
		return [a, b] if a.x >= x0 and a.x <= x1 else []
	var t0 := clampf((x0 - a.x) / (b.x - a.x), 0.0, 1.0)
	var t1 := clampf((x1 - a.x) / (b.x - a.x), 0.0, 1.0)
	if is_equal_approx(t0, t1):
		return []
	return [a.lerp(b, minf(t0, t1)), a.lerp(b, maxf(t0, t1))]


## Card stock: rounded corners, a thin edge, a soft shadow under it.
static func _stock(ci: CanvasItem, rect: Rect2, paper: Color) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = paper
	box.set_corner_radius_all(int(rect.size.x * 0.085))
	box.border_color = Color("#8E8A80")
	box.set_border_width_all(1)
	box.shadow_color = Color(0, 0, 0, 0.22)
	box.shadow_size = int(maxf(2.0, rect.size.x * 0.03))
	box.shadow_offset = Vector2(0, rect.size.x * 0.015)
	box.anti_aliasing = true
	box.corner_detail = 6
	ci.draw_style_box(box, rect)


static func _fill(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	ci.draw_colored_polygon(points, color)
	var closed := points.duplicate()
	closed.append(points[0])
	ci.draw_polyline(closed, color, 1.0, true)


## One suit mark, `size` wide, centred on `at`.
static func pip(ci: CanvasItem, at: Vector2, size: float, suit: int, ink: Color) -> void:
	var key: String = SUIT_KEY[suit]
	var s := size * 0.5
	match key:
		"hearts":
			_fill(ci, _placed(_shape("heart"), at, s), ink)
		"diamonds":
			_fill(ci, _placed(_shape("diamond"), at, s), ink)
		"spades":
			_fill(ci, _placed(_shape("spade"), at, s), ink)
			_fill(ci, _placed(_shape("stem"), at, s), ink)
		"clubs":
			for c: Vector2 in [Vector2(0, -0.48), Vector2(-0.5, 0.2), Vector2(0.5, 0.2)]:
				ci.draw_circle(at + c * s, s * 0.47, ink, true, -1.0, true)
			ci.draw_circle(at + Vector2(0, 0.05) * s, s * 0.3, ink, true, -1.0, true)
			_fill(ci, _placed(_shape("stem"), at, s), ink)


static func _placed(unit: PackedVector2Array, at: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(unit.size())
	for i in unit.size():
		out[i] = at + unit[i] * s
	return out


## Outlines in the square -1..1.
static func _shape(name: String) -> PackedVector2Array:
	if _shapes.has(name):
		return _shapes[name]
	var pts := PackedVector2Array()
	match name:
		"heart", "spade":
			# The classic heart curve; the spade is the same curve turned over.
			for i in 48:
				var t := TAU * i / 48.0
				var x := 16.0 * pow(sin(t), 3)
				var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
				var p := Vector2(x / 17.0, (y + 2.5) / 17.0)
				pts.append(p if name == "heart" else Vector2(p.x, -p.y * 0.95 - 0.12))
		"diamond":
			for corner: Vector2 in [Vector2(0, -1), Vector2(0.74, 0), Vector2(0, 1), Vector2(-0.74, 0)]:
				pts.append(corner)
		"stem":
			pts = PackedVector2Array([Vector2(-0.07, 0.25), Vector2(0.07, 0.25), Vector2(0.16, 0.78), Vector2(0.36, 0.98),
				Vector2(-0.36, 0.98), Vector2(-0.16, 0.78)])
	_shapes[name] = pts
	return pts


# --- the courts ----------------------------------------------------------------------------

static func _court(ci: CanvasItem, rect: Rect2, rank: int, suit: int, ink: Color) -> void:
	var w := rect.size.x
	var h := rect.size.y
	var panel := Rect2(w * 0.29, h * 0.085, w * 0.42, h * 0.83)
	var red: bool = SUIT_KEY[suit] in ["hearts", "diamonds"]
	var robe: Color = Color("#B23A2E") if red else Color("#2B4C6F")
	var trim: Color = GOLD
	var ground: Color = Color("#F6E7C6") if red else Color("#E3EADF")
	ci.draw_rect(panel, ground, true)
	for half in 2:
		# The lower half is the upper half turned round the middle of the card.
		var origin := rect.position + (panel.position if half == 0 else panel.end)
		_at(ci, origin, 0.0 if half == 0 else PI)
		_figure(ci, Vector2(panel.size.x, panel.size.y * 0.5), rank, suit, ink, robe, trim)
	_at(ci, rect.position, 0.0)
	ci.draw_line(Vector2(panel.position.x, panel.get_center().y), Vector2(panel.end.x, panel.get_center().y), Chalk.PAPER_INK, 1.0, true)
	ci.draw_rect(panel, Chalk.PAPER_INK, false, maxf(1.0, w * 0.012))


## Half a court figure in a box `b` wide and high, waist on the bottom edge.
static func _figure(ci: CanvasItem, b: Vector2, rank: int, suit: int, ink: Color, robe: Color, trim: Color) -> void:
	var line := Chalk.PAPER_INK
	var lw := maxf(1.0, b.x * 0.025)
	var p := func(x: float, y: float) -> Vector2: return Vector2(x * b.x, y * b.y)
	# Shoulders and robe.
	var body := PackedVector2Array([p.call(0.0, 1.0), p.call(0.0, 0.80), p.call(0.16, 0.66), p.call(0.38, 0.60), p.call(0.62, 0.60),
		p.call(0.84, 0.66), p.call(1.0, 0.80), p.call(1.0, 1.0)])
	_fill(ci, body, robe)
	# The front panel of the robe with its trim, different for each rank.
	var front := PackedVector2Array([p.call(0.36, 1.0), p.call(0.40, 0.62), p.call(0.60, 0.62), p.call(0.64, 1.0)])
	_fill(ci, front, trim if rank == 2 else Chalk.PAPER)
	for i in 3:
		var y := 0.70 + i * 0.105
		if rank == 2:
			ci.draw_circle(p.call(0.5, y), b.x * 0.035, robe, true, -1.0, true)
		elif rank == 1:
			ci.draw_line(p.call(0.42, y), p.call(0.58, y + 0.05), robe, lw, true)
			ci.draw_line(p.call(0.58, y), p.call(0.42, y + 0.05), robe, lw, true)
		else:
			ci.draw_line(p.call(0.5, y - 0.02), p.call(0.5, y + 0.05), robe, lw * 1.4, true)
	# Collar.
	_fill(ci, PackedVector2Array([p.call(0.30, 0.64), p.call(0.5, 0.74), p.call(0.70, 0.64), p.call(0.60, 0.58), p.call(0.40, 0.58)]), trim if rank != 2 else Chalk.PAPER)
	# Hair behind the head.
	var hair: Color = HAIR[(suit + rank) % HAIR.size()]
	var head: Vector2 = p.call(0.5, 0.39)
	var r := b.x * 0.235
	if rank == 1:
		_fill(ci, PackedVector2Array([head + Vector2(-r * 1.25, -r * 0.5), head + Vector2(r * 1.25, -r * 0.5), head + Vector2(r * 1.5, r * 1.55),
			head + Vector2(r * 0.6, r * 1.3), head + Vector2(-r * 0.6, r * 1.3), head + Vector2(-r * 1.5, r * 1.55)]), hair)
	else:
		ci.draw_circle(head + Vector2(0, -r * 0.1), r * 1.16, hair, true, -1.0, true)
	# Neck and face.
	ci.draw_rect(Rect2(head + Vector2(-r * 0.32, r * 0.6), Vector2(r * 0.64, r * 0.7)), SKIN, true)
	ci.draw_circle(head, r, SKIN, true, -1.0, true)
	ci.draw_arc(head, r, 0.0, TAU, 28, line, lw * 0.7, true)
	for side in [-1.0, 1.0]:
		ci.draw_circle(head + Vector2(side * r * 0.38, -r * 0.08), maxf(0.8, r * 0.1), line, true, -1.0, true)
	ci.draw_line(head + Vector2(0, -r * 0.02), head + Vector2(-r * 0.1, r * 0.28), line, lw * 0.7, true)
	ci.draw_arc(head + Vector2(0, r * 0.38), r * 0.26, 0.25, PI - 0.25, 8, Color("#9C3B2E"), lw * 0.8, true)
	if rank == 2:
		# The king: beard, moustache, a tall crown, a sceptre.
		_fill(ci, PackedVector2Array([head + Vector2(-r * 0.86, r * 0.3), head + Vector2(r * 0.86, r * 0.3), head + Vector2(r * 0.5, r * 1.25),
			head + Vector2(0, r * 1.55), head + Vector2(-r * 0.5, r * 1.25)]), hair)
		ci.draw_line(head + Vector2(-r * 0.5, r * 0.36), head + Vector2(r * 0.5, r * 0.36), hair.lightened(0.35), lw * 1.3, true)
		_crown(ci, head + Vector2(0, -r * 0.82), r * 1.25, r * 1.0, 5, trim, line, lw, ink)
		ci.draw_line(p.call(0.88, 0.98), p.call(0.88, 0.20), line, lw * 2.2, true)
		ci.draw_line(p.call(0.88, 0.98), p.call(0.88, 0.20), trim, lw * 1.2, true)
		ci.draw_circle(p.call(0.88, 0.17), b.x * 0.06, trim, true, -1.0, true)
		ci.draw_arc(p.call(0.88, 0.17), b.x * 0.06, 0.0, TAU, 16, line, lw * 0.7, true)
	elif rank == 1:
		# The queen: a low crown with three pearls, a flower in her hand.
		_crown(ci, head + Vector2(0, -r * 0.86), r * 1.05, r * 0.62, 3, trim, line, lw, ink)
		for i in 3:
			ci.draw_circle(head + Vector2((i - 1) * r * 0.78, -r * 1.55), r * 0.14, Chalk.PAPER, true, -1.0, true)
			ci.draw_arc(head + Vector2((i - 1) * r * 0.78, -r * 1.55), r * 0.14, 0.0, TAU, 10, line, lw * 0.6, true)
		var stem_top: Vector2 = p.call(0.13, 0.34)
		ci.draw_line(p.call(0.16, 0.96), stem_top, Chalk.CARD_GREEN, lw * 1.4, true)
		for k in 5:
			var a := TAU * k / 5.0
			ci.draw_circle(stem_top + Vector2(cos(a), sin(a)) * b.x * 0.055, b.x * 0.045, ink, true, -1.0, true)
		ci.draw_circle(stem_top, b.x * 0.035, trim, true, -1.0, true)
	else:
		# The jack: a flat cap with a feather, and the tavern's piece of chalk.
		_fill(ci, PackedVector2Array([head + Vector2(-r * 1.3, -r * 0.5), head + Vector2(-r * 1.05, -r * 1.25), head + Vector2(r * 0.7, -r * 1.45),
			head + Vector2(r * 1.35, -r * 0.55)]), robe.darkened(0.15))
		ci.draw_line(head + Vector2(-r * 1.4, -r * 0.5), head + Vector2(r * 1.45, -r * 0.5), trim, lw * 1.8, true)
		_fill(ci, PackedVector2Array([head + Vector2(r * 0.45, -r * 1.3), head + Vector2(r * 1.55, -r * 2.15), head + Vector2(r * 1.15, -r * 1.2)]), ink)
		var chalk_a: Vector2 = p.call(0.08, 0.50)
		var chalk_b: Vector2 = p.call(0.20, 0.92)
		ci.draw_line(chalk_a, chalk_b, line, lw * 3.6, false)
		ci.draw_line(chalk_a.lerp(chalk_b, 0.04), chalk_b.lerp(chalk_a, 0.04), Chalk.PAPER, lw * 2.4, false)
	# The suit on the figure's own side of the panel.
	pip(ci, p.call(0.86 if rank != 2 else 0.14, 0.13 if rank != 2 else 0.14), b.x * 0.2, suit, ink)
	ci.draw_polyline(PackedVector2Array([p.call(0.0, 0.80), p.call(0.16, 0.66), p.call(0.38, 0.60), p.call(0.62, 0.60), p.call(0.84, 0.66), p.call(1.0, 0.80)]), line, lw * 0.7, true)


static func _crown(ci: CanvasItem, base_mid: Vector2, half: float, height: float, points: int, gold: Color, line: Color, lw: float, jewel: Color) -> void:
	var pts := PackedVector2Array([base_mid + Vector2(-half, 0)])
	for i in points:
		var x := -half + (2.0 * half) * (i + 0.5) / points
		pts.append(base_mid + Vector2(-half + (2.0 * half) * i / points, -height * 0.45))
		pts.append(base_mid + Vector2(x, -height))
	pts.append(base_mid + Vector2(half, -height * 0.45))
	pts.append(base_mid + Vector2(half, 0))
	# Valleys between the points.
	var shaped := PackedVector2Array([pts[0], pts[1]])
	for i in points:
		shaped.append(pts[2 + i * 2])
		if i < points - 1:
			shaped.append(base_mid + Vector2(-half + (2.0 * half) * (i + 1) / points, -height * 0.42))
	shaped.append(pts[pts.size() - 2])
	shaped.append(pts[pts.size() - 1])
	_fill(ci, shaped, gold)
	var closed := shaped.duplicate()
	closed.append(shaped[0])
	ci.draw_polyline(closed, line, lw * 0.7, true)
	ci.draw_circle(base_mid + Vector2(0, -height * 0.25), half * 0.13, jewel, true, -1.0, true)
