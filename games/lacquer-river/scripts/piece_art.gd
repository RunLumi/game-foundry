extends RefCounted
## Paints one piece: a lacquer disc. Side 0 (you) is cinnabar with eight scallops and a gold line;
## side 1 is black, round, with a double rim. Pictures, letters or Chinese characters stand upright
## on both. Everything is drawn in a fixed space 200 units across and scaled by the transform, so
## an outline that can be filled once can be filled at every size. `ci` is any CanvasItem.
## v = type | side << 4. See DESIGN.md › Visual system.

const LETTERS := ["", "G", "A", "E", "H", "R", "C", "S"]
const CHINESE := [["", "帥", "仕", "相", "傌", "俥", "炮", "兵"], ["", "將", "士", "象", "馬", "車", "砲", "卒"]]
const RIM_STEPS := 96
const PICTURE := 1.1  # the pictures were drawn a little small

const HELMET_CREST := [Vector2(-4, -34), Vector2(-15, -48), Vector2(-8, -64), Vector2(14, -66), Vector2(36, -54), Vector2(16, -51), Vector2(5, -36)]
const HELMET_CHEEK := [Vector2(-40, 24), Vector2(-15, 24), Vector2(-19, 54), Vector2(-33, 46)]
const TRUNK := [Vector2(-11, 10), Vector2(11, 10), Vector2(9, 38), Vector2(16, 48), Vector2(27, 42), Vector2(35, 52), Vector2(20, 65), Vector2(1, 60), Vector2(-8, 44)]
const HORSE := [Vector2(-6, -64), Vector2(6, -47), Vector2(26, -36), Vector2(42, -12), Vector2(47, 18), Vector2(44, 54), Vector2(-22, 54), Vector2(-15, 32), Vector2(2, 12), Vector2(4, 1), Vector2(-14, 9), Vector2(-28, 24), Vector2(-42, 22), Vector2(-50, 7), Vector2(-40, -10), Vector2(-26, -30), Vector2(-16, -46)]
const BARREL := [Vector2(-54, 16), Vector2(-60, 0), Vector2(-48, -11), Vector2(37, -52), Vector2(43, -58), Vector2(58, -30), Vector2(50, -27), Vector2(-38, 22)]
const SPEARHEAD := [Vector2(34, -68), Vector2(46, -42), Vector2(34, -30), Vector2(22, -42)]

static var _rims := {}


## Every outline that is filled, for the test that each can be cut into triangles.
static func outlines() -> Array:
	return [HELMET_CREST, HELMET_CHEEK, TRUNK, HORSE, BARREL, SPEARHEAD, rim(true, 100.0), rim(false, 100.0), _dome(), _fan(), _oval(Vector2.ZERO, 28.0, 34.0)]


## The outline of a disc: eight scallops, or a plain circle.
static func rim(scalloped: bool, r: float) -> PackedVector2Array:
	var key := "%s %d" % [scalloped, int(r)]
	if _rims.has(key):
		return _rims[key]
	var out := PackedVector2Array()
	for i in RIM_STEPS:
		var a := TAU * i / RIM_STEPS
		var k := 0.91 + 0.09 * absf(cos(a * 4.0)) if scalloped else 0.97
		out.append(Vector2(cos(a), sin(a)) * r * k)
	_rims[key] = out
	return out


static func _dome() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		out.append(Vector2(0, 10) + Vector2(cos(a) * 37.0, sin(a) * 46.0))
	return out


static func _fan() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 17:
		var a := deg_to_rad(-158.0 + 136.0 * i / 16.0)
		out.append(Vector2(0, 42) + Vector2(cos(a), sin(a)) * 88.0 * Vector2(0.72, 1.12))
	for i in 9:
		var a := deg_to_rad(-22.0 - 136.0 * i / 8.0)
		out.append(Vector2(0, 42) + Vector2(cos(a), sin(a)) * 26.0)
	return out


static func _oval(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out


## Draws one piece centred on `c`, `w` across. Options: lift (0..1), alpha, font (for letters and
## characters; without one the picture is drawn), plain (no shadow, for pieces afloat).
static func paint(ci: CanvasItem, pal: Dictionary, v: int, c: Vector2, w: float, faces: String, opts := {}) -> void:
	var t := v & 15
	var alpha := clampf(float(opts.get("alpha", 1.0)), 0.0, 1.0)
	if t < 1 or t > 7 or w <= 0.0 or alpha <= 0.0:
		return
	var side := (v >> 4) & 1
	var lift := clampf(float(opts.get("lift", 0.0)), 0.0, 1.0)
	var k := w / 200.0 * (1.0 + 0.10 * lift)
	if not bool(opts.get("plain", false)):
		for layer in [[1.10, 0.07], [1.03, 0.16]]:
			ci.draw_set_transform(c + Vector2(0.03, 0.06 + 0.07 * lift) * w, 0.0, Vector2(k, k) * layer[0])
			ci.draw_colored_polygon(rim(side == 0, 100.0), Color(0, 0, 0, layer[1] * alpha))
	ci.draw_set_transform(c, 0.0, Vector2(k, k))
	_disc(ci, pal, side, alpha)
	var body := Color(pal["cinnabar"] if side == 0 else pal["black"], alpha)
	var ink := Color(pal["cinnabar_ink"] if side == 0 else pal["black_ink"], alpha)
	var font: Font = opts.get("font", null)
	if faces == "pictures" or font == null:
		ci.draw_set_transform(c, 0.0, Vector2(k, k) * PICTURE)
		_picture(ci, t, ink, body)
	else:
		_glyph(ci, font, LETTERS[t] if faces == "letters" else CHINESE[side][t], ink, 104 if faces == "letters" else 112)
	ci.draw_set_transform(Vector2.ZERO)


## The lacquer body, lighter towards the upper left, and its rim lines.
static func _disc(ci: CanvasItem, pal: Dictionary, side: int, alpha: float) -> void:
	var base: Color = pal["cinnabar"] if side == 0 else pal["black"]
	var ink: Color = pal["cinnabar_ink"] if side == 0 else pal["black_ink"]
	var pts := rim(side == 0, 100.0)
	var cols := PackedColorArray()
	for p in pts:
		var f := clampf(-(p.x + p.y) / 140.0, -1.0, 1.0)
		cols.append(Color(base.lightened(0.20 * f) if f > 0.0 else base.darkened(-0.32 * f), alpha))
	ci.draw_polygon(pts, cols)
	ci.draw_circle(Vector2.ZERO, 82.0, Color(base, alpha), true, -1.0, true)
	if side == 0:
		ci.draw_polyline(_closed(rim(true, 86.0)), Color(ink, 0.75 * alpha), 3.4, true)
	else:
		ci.draw_arc(Vector2.ZERO, 92.0, 0.0, TAU, 64, Color(ink, 0.8 * alpha), 3.0, true)
		ci.draw_arc(Vector2.ZERO, 84.0, 0.0, TAU, 64, Color(ink, 0.8 * alpha), 2.6, true)
	ci.draw_arc(Vector2.ZERO, 74.0, deg_to_rad(198), deg_to_rad(252), 16, Color(1, 1, 1, 0.22 * alpha), 6.0, true)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := pts.duplicate()
	out.append(pts[0])
	return out


static func _glyph(ci: CanvasItem, font: Font, text: String, ink: Color, px: int) -> void:
	var dims := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px)
	var base := (font.get_ascent(px) - font.get_descent(px)) / 2.0
	if text.unicode_at(0) < 128:
		base = px * 0.32  # capitals sit on their own middle, not on the line's
	ci.draw_string(font, Vector2(-dims.x / 2.0, base), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)


static func _fill(ci: CanvasItem, pts: Array, ink: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array(pts), ink)


static func _mirror(pts: Array) -> Array:
	return pts.map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y))


## One drawing per piece, in `ink` with details cut in `body`. All original.
static func _picture(ci: CanvasItem, t: int, ink: Color, body: Color) -> void:
	match t:
		1:  # general: a plumed helmet
			_fill(ci, HELMET_CREST, ink)
			ci.draw_colored_polygon(_dome(), ink)
			ci.draw_line(Vector2(-47, 17), Vector2(47, 17), ink, 11.0, true)
			_fill(ci, HELMET_CHEEK, ink)
			_fill(ci, _mirror(HELMET_CHEEK), ink)
			ci.draw_line(Vector2(-41, 8.5), Vector2(41, 8.5), body, 5.0, true)
			ci.draw_circle(Vector2(0, -14), 9.0, body, true, -1.0, true)
		2:  # advisor: a folding fan
			ci.draw_colored_polygon(_fan(), ink)
			for i in 6:
				var a := deg_to_rad(-138.0 + 96.0 * i / 5.0)
				var d := Vector2(cos(a) * 0.72, sin(a) * 1.12)
				ci.draw_line(Vector2(0, 42) + d * 30.0, Vector2(0, 42) + d * 92.0, body, 4.0, true)
				ci.draw_line(Vector2(0, 46), Vector2(0, 42) + d * 30.0, ink, 5.0, true)
			ci.draw_circle(Vector2(0, 48), 9.0, ink, true, -1.0, true)
		3:  # elephant: a head from the front
			for sx in [-1.0, 1.0]:
				ci.draw_colored_polygon(_oval(Vector2(sx * 38.0, -12), 26.0, 36.0), ink)
			ci.draw_colored_polygon(_oval(Vector2(0, -14), 31.0, 38.0), body)
			ci.draw_colored_polygon(_oval(Vector2(0, -14), 26.0, 34.0), ink)
			_fill(ci, TRUNK, ink)
			for sx in [-1.0, 1.0]:
				ci.draw_circle(Vector2(sx * 12.0, -14), 5.0, body, true, -1.0, true)
				ci.draw_line(Vector2(sx * 17.0, 24), Vector2(sx * 26.0, 40), ink, 7.0, true)
		4:  # horse: a head in profile
			_fill(ci, HORSE, ink)
			ci.draw_circle(Vector2(-15, -21), 5.5, body, true, -1.0, true)
			ci.draw_polyline(PackedVector2Array([Vector2(13, -30), Vector2(28, -10), Vector2(32, 14), Vector2(29, 42)]), body, 5.0, true)
			ci.draw_line(Vector2(-41, 9), Vector2(-33, 7), body, 4.0, true)
		5:  # rook: a chariot's wheel
			ci.draw_arc(Vector2.ZERO, 47.0, 0.0, TAU, 56, ink, 13.0, true)
			for i in 4:
				var d := Vector2.from_angle(PI * i / 4.0) * 44.0
				ci.draw_line(-d, d, ink, 8.0, true)
			ci.draw_circle(Vector2.ZERO, 16.0, ink, true, -1.0, true)
			ci.draw_circle(Vector2.ZERO, 6.0, body, true, -1.0, true)
		6:  # cannon: a barrel on its wheel
			_fill(ci, BARREL, ink)
			ci.draw_line(Vector2(24, -50), Vector2(39, -19), body, 5.0, true)
			ci.draw_circle(Vector2(-6, 28), 33.0, body, true, -1.0, true)
			ci.draw_arc(Vector2(-6, 28), 23.0, 0.0, TAU, 40, ink, 9.0, true)
			for i in 3:
				var d := Vector2.from_angle(PI * i / 3.0 + 0.3) * 21.0
				ci.draw_line(Vector2(-6, 28) - d, Vector2(-6, 28) + d, ink, 6.0, true)
		7:  # soldier: a shield and a spear
			ci.draw_line(Vector2(34, 58), Vector2(34, -36), ink, 8.0, true)
			_fill(ci, SPEARHEAD, ink)
			ci.draw_circle(Vector2(-10, 12), 40.0, body, true, -1.0, true)
			ci.draw_circle(Vector2(-10, 12), 35.0, ink, true, -1.0, true)
			ci.draw_arc(Vector2(-10, 12), 22.0, 0.0, TAU, 40, body, 5.0, true)
			ci.draw_circle(Vector2(-10, 12), 8.0, body, true, -1.0, true)
