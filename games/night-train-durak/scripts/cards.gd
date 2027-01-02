extends RefCounted
## The deck, drawn in code at the size shown (DESIGN.md, Cards): index in two corners, the usual
## pip patterns for 6 to 10, a large ace, this game's own court figures (courts.gd) and a back
## woven like seat cloth. card = suit * 9 + rank; suits 0 clubs, 1 diamonds, 2 hearts, 3 spades;
## ranks 0..8 = 6 7 8 9 10 J Q K A.
const Pal = preload("res://scripts/palette.gd")
const Fonts = preload("res://scripts/fonts.gd")
const Courts = preload("res://scripts/courts.gd")
const Display = preload("res://scripts/kit/display.gd")

const RANKS := ["6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const ASPECT := 1.4
## Pip places for 6..10 as [column, row]: columns -1 left, 0 centre, 1 right; rows 0 top .. 1 bottom.
const LAYOUTS := {
	0: [[-1, 0.0], [1, 0.0], [-1, 0.5], [1, 0.5], [-1, 1.0], [1, 1.0]],
	1: [[-1, 0.0], [1, 0.0], [-1, 0.5], [1, 0.5], [-1, 1.0], [1, 1.0], [0, 0.25]],
	2: [[-1, 0.0], [1, 0.0], [-1, 0.5], [1, 0.5], [-1, 1.0], [1, 1.0], [0, 0.25], [0, 0.75]],
	3: [[-1, 0.0], [1, 0.0], [-1, 0.3333], [1, 0.3333], [-1, 0.6667], [1, 0.6667], [-1, 1.0], [1, 1.0], [0, 0.5]],
	4: [[-1, 0.0], [1, 0.0], [-1, 0.3333], [1, 0.3333], [-1, 0.6667], [1, 0.6667], [-1, 1.0], [1, 1.0], [0, 0.1667], [0, 0.8333]],
}

static var _heart := PackedVector2Array()


static func suit_of(card: int) -> int:
	return clampi(card / 9, 0, 3)


static func rank_of(card: int) -> int:
	return posmod(card, 9)


static func ink(suit: int, four: bool) -> Color:
	var hc: bool = Display.high_contrast
	if suit == 2 or (suit == 1 and not four):
		return Pal.HC_RED if hc else Pal.CARD_RED
	if suit == 1:
		return Pal.HC_BLUE if hc else Pal.CARD_BLUE
	if suit == 0 and four:
		return Pal.HC_GREEN if hc else Pal.CARD_GREEN
	return Pal.HC_BLACK if hc else Pal.CARD_BLACK


## The card's paper: rounded, thin edge, a soft shadow when `lift` > 0.
static func paper(ci: CanvasItem, r: Rect2, fill: Color, lift: float = 1.0) -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(int(maxf(3.0, r.size.x * 0.085)))
	box.border_color = Pal.HC_BLACK if Display.high_contrast else Pal.CARD_EDGE
	box.set_border_width_all(1)
	box.anti_aliasing = true
	if lift > 0.0:
		box.shadow_color = Color(0, 0, 0, 0.22)
		box.shadow_size = int(2.0 + lift)
		box.shadow_offset = Vector2(0, lift)
	ci.draw_style_box(box, r)


## `base` is the transform the caller draws in (a slanted card passes its rotation): the
## turned index is drawn relative to it.
static func face(ci: CanvasItem, r: Rect2, card: int, four: bool = false, lift: float = 1.0, base: Transform2D = Transform2D.IDENTITY) -> void:
	ci.draw_set_transform_matrix(base)
	paper(ci, r, Pal.CARD, lift)
	var suit := suit_of(card)
	var rank := rank_of(card)
	var col := ink(suit, four)
	var w := r.size.x
	if w < 40.0:
		_mini(ci, r, rank, suit, col)
		return
	if rank <= 4:
		_pips(ci, r, rank, suit, col)
	elif rank == 8:
		_ace(ci, r, suit, col)
	else:
		Courts.draw(ci, _frame(r), rank, suit, col)
	_index(ci, r, rank, suit, col, false, rank >= 5 and rank <= 7, base)
	_index(ci, r, rank, suit, col, true, rank >= 5 and rank <= 7, base)
	ci.draw_set_transform_matrix(base)


## The corner of a card `w` wide that its index (rank over suit mark) needs: across and down from the corner.
static func index_size(w: float, court: bool = false) -> Vector2:
	var px := int(round(w * 0.27))
	var col_w := w * (0.165 if court else 0.205)
	return Vector2(w * 0.04 + col_w, w * 0.03 + px * 1.2 + w * 0.09 + w * (0.15 if court else 0.17) * 0.5)


## A face too small for a corner index: the rank over one pip.
static func _mini(ci: CanvasItem, r: Rect2, rank: int, suit: int, col: Color) -> void:
	var f := Fonts.display(600)
	var px := int(clampf(r.size.x * 0.5, 11.0, 20.0))
	var text: String = RANKS[rank]
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var mid := r.position.x + r.size.x * 0.5
	ci.draw_string(f, Vector2(mid - tw * 0.5, r.position.y + r.size.y * 0.1 + f.get_ascent(px)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	pip(ci, suit, Vector2(mid, r.position.y + r.size.y * 0.72), r.size.x * 0.42, col)


static func _index(ci: CanvasItem, r: Rect2, rank: int, suit: int, col: Color, turned: bool, court: bool = false, base: Transform2D = Transform2D.IDENTITY) -> void:
	var w := r.size.x
	var f := Fonts.display(600)
	var px := int(round(w * 0.27))
	var text: String = RANKS[rank]
	var tw := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var col_w := w * (0.165 if court else 0.205)
	# The index column, drawn from the card's own corner; the turned one is rotated about the centre.
	ci.draw_set_transform_matrix(base * (Transform2D(PI, r.position + r.size) if turned else Transform2D(0.0, r.position)))
	var x := w * 0.04 + (col_w - tw) * 0.5
	ci.draw_string(f, Vector2(x, w * 0.03 + f.get_ascent(px) * 0.92), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
	pip(ci, suit, Vector2(w * 0.04 + col_w * 0.5, w * 0.03 + px * 1.2 + w * 0.09), w * (0.15 if court else 0.17), col)


static func _pips(ci: CanvasItem, r: Rect2, rank: int, suit: int, col: Color) -> void:
	var w := r.size.x
	var h := r.size.y
	var s := w * (0.2 if rank <= 2 else 0.18)
	var top := r.position.y + h * 0.2
	var span := h * 0.6
	for place in LAYOUTS[rank]:
		var row: float = place[1]
		var c := Vector2(r.position.x + w * (0.5 + 0.165 * int(place[0])), top + span * row)
		pip(ci, suit, c, s, col, row > 0.5)


static func _ace(ci: CanvasItem, r: Rect2, suit: int, col: Color) -> void:
	var c := r.get_center()
	var s := r.size.x * 0.42
	if suit == 3:
		# The ace of spades carries the carriage lamp: two fine rings.
		ci.draw_arc(c, s * 0.74, 0.0, TAU, 48, col, maxf(1.0, s * 0.035), true)
		ci.draw_arc(c, s * 0.64, 0.0, TAU, 48, col, maxf(0.75, s * 0.014), true)
		s *= 0.74
	pip(ci, suit, c, s, col)


static func _frame(r: Rect2) -> Rect2:
	var fw := r.size.x * 0.59
	var fh := fw * 1.8
	return Rect2(r.position + (r.size - Vector2(fw, fh)) * 0.5, Vector2(fw, fh))


## One suit mark, `s` across, centred on `c`; `turned` draws it upside down.
static func pip(ci: CanvasItem, suit: int, c: Vector2, s: float, col: Color, turned: bool = false) -> void:
	var k := -1.0 if turned else 1.0
	match suit:
		2:
			_fill(ci, _mapped(_heart_points(), c, Vector2(s, s * k)), col)
		3:
			_fill(ci, _mapped(_heart_points(), c + Vector2(0, -0.1 * s * k), Vector2(s, -0.8 * s * k)), col)
			_fill(ci, _mapped(_stem(), c, Vector2(s, s * k)), col)
		1:
			var pts := PackedVector2Array()
			for p in [Vector2(0, -0.5), Vector2(0.17, -0.235), Vector2(0.38, 0), Vector2(0.17, 0.235), Vector2(0, 0.5),
					Vector2(-0.17, 0.235), Vector2(-0.38, 0), Vector2(-0.17, -0.235)]:
				pts.append(c + Vector2(p.x, p.y * k) * s)
			_fill(ci, pts, col)
		_:
			var rr := s * 0.235
			ci.draw_circle(c + Vector2(0, -0.255 * k) * s, rr, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(-0.255, 0.07 * k) * s, rr, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(0.255, 0.07 * k) * s, rr, col, true, -1.0, true)
			ci.draw_circle(c + Vector2(0, -0.02 * k) * s, rr * 0.6, col, true, -1.0, true)
			_fill(ci, _mapped(_stem(), c, Vector2(s, s * k)), col)


static func _stem() -> PackedVector2Array:
	return PackedVector2Array([Vector2(-0.035, 0.05), Vector2(0.035, 0.05), Vector2(0.07, 0.34), Vector2(0.19, 0.5),
		Vector2(-0.19, 0.5), Vector2(-0.07, 0.34)])


static func _heart_points() -> PackedVector2Array:
	if _heart.is_empty():
		for i in 36:
			var t := TAU * float(i) / 36.0
			var x := 16.0 * pow(sin(t), 3.0)
			var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
			_heart.append(Vector2(x / 33.0, -(y + 2.55) / 29.0))
	return _heart


static func _mapped(unit: PackedVector2Array, c: Vector2, s: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(unit.size())
	for i in unit.size():
		out[i] = c + unit[i] * s
	return out


static func _fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	ci.draw_colored_polygon(pts, col)
	var loop := pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop, col, 1.0, true)


## The back: oxblood seat cloth in a basket weave, a paper margin and a small lamp.
static func back(ci: CanvasItem, r: Rect2, lift: float = 1.0) -> void:
	paper(ci, r, Pal.CARD, lift)
	var w := r.size.x
	var m := maxf(2.0, w * 0.07)
	var inner := r.grow(-m)
	var cloth := StyleBoxFlat.new()
	cloth.bg_color = Pal.LEATHER
	cloth.set_corner_radius_all(int(maxf(2.0, w * 0.05)))
	cloth.anti_aliasing = true
	ci.draw_style_box(cloth, inner)
	if w < 26.0:
		return
	var cols := 6
	var cell := inner.size.x / cols
	var rows := int(round(inner.size.y / cell))
	var ch := inner.size.y / rows
	var light := Pal.LEATHER_LIGHT.lightened(0.18)
	var dark := Pal.LEATHER_DARK
	var lw := maxf(1.0, cell * 0.13)
	for j in rows:
		for i in cols:
			var o := inner.position + Vector2(i * cell, j * ch)
			for t in 3:
				var q := (t + 0.5) / 3.0
				if (i + j) % 2 == 0:
					ci.draw_line(o + Vector2(cell * 0.1, ch * q), o + Vector2(cell * 0.9, ch * q), light, lw)
				else:
					ci.draw_line(o + Vector2(cell * q, ch * 0.1), o + Vector2(cell * q, ch * 0.9), dark, lw)
	var c := r.get_center()
	ci.draw_circle(c, w * 0.17, Pal.LEATHER_DARK, true, -1.0, true)
	ci.draw_circle(c, w * 0.125, Pal.LAMP, true, -1.0, true)
	ci.draw_arc(c, w * 0.17, 0.0, TAU, 32, Pal.CARD, maxf(1.0, w * 0.02), true)


## An empty place: a dashed outline the size of a card.
static func place(ci: CanvasItem, r: Rect2, col: Color) -> void:
	var rad := r.size.x * 0.085
	var pts := PackedVector2Array()
	for corner in 4:
		var cx := r.position.x + (rad if corner in [0, 3] else r.size.x - rad)
		var cy := r.position.y + (rad if corner < 2 else r.size.y - rad)
		var from := PI + corner * PI * 0.5
		for i in 5:
			var a := from + PI * 0.5 * i / 4.0
			pts.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * rad)
	pts.append(pts[0])
	var run := 0.0
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var length := a.distance_to(b)
		var at := 0.0
		while at < length:
			var on := fposmod(run + at, 9.0) < 5.0
			var step := minf(length - at, (5.0 - fposmod(run + at, 9.0)) if on else (9.0 - fposmod(run + at, 9.0)))
			step = maxf(step, 0.25)
			if on:
				ci.draw_line(a.lerp(b, at / length), a.lerp(b, minf(1.0, (at + step) / length)), col, 1.5, true)
			at += step
		run += length
