extends RefCounted
## Paints one piece: a five-sided coat, drawn in its own local frame so that the stitches, the
## emblem and the letters turn with it. Static only; `ci` is any CanvasItem. v = type | side<<4,
## side 0 points up (you), side 1 points down. Turned over = type + 8: the lining is the face and
## the owner's cloth is a wide border with a light hairline between. See DESIGN.md › Visual system.

const SLICES := 20  # of the crescent
const R = preload("res://scripts/rules.gd")
## Emblems and letters are a quarter larger than the first drawing, so they lead at 38 px.
const EMB := 1.25
const SIZE := {1: 0.86, 2: 0.92, 3: 0.92, 4: 0.96, 5: 0.96, 6: 1.0, 7: 1.0, 8: 1.0}
const LETTERS := ["", "P", "L", "N", "S", "G", "B", "R", "K"]
const KANJI := ["", "歩", "香", "桂", "銀", "金", "角", "飛", "王"]
const KANJI_TURNED := ["", "と", "杏", "圭", "全", "", "馬", "龍", ""]
## Coat outline in units of its width, side 0 (pointed up).
const COAT := [Vector2(0.0, -0.62), Vector2(0.47, -0.30), Vector2(0.52, 0.60), Vector2(-0.52, 0.60), Vector2(-0.47, -0.30)]
const SHADOW_OFF := Vector2(0.03, 0.06)

## The stitched moves of a piece from the rules: all of them, or only the new ones once turned.
static var fills := 0  # emblem outlines drawn, and those that could not be
static var misses := 0


static func stitch_moves(raw: int) -> Array:
	var now: Array = R.steps(raw)
	if raw < 9:
		return now
	var old: Array = R.steps(raw - 8)
	var out := []
	for m in now:
		if not _has(old, m):
			out.append(m)
	return out


static func _has(list: Array, m: Array) -> bool:
	for q in list:
		if q[0] == m[0] and q[1] == m[1]:
			return true
	return false


## Draws one piece. `c` is the centre, `w` the width of a full-size coat. Options: alpha, lift
## (0..1), spin (radians added), mix (0..1, cloth blended toward the other side), flip (-1..1,
## horizontal scale for turning over), font (letters and Japanese faces; falls back to letters).
static func paint(ci: CanvasItem, pal: Dictionary, v: int, c: Vector2, w: float, faces: String,
		stitches: bool, opts := {}) -> void:
	var raw := v & 15
	var turned := raw >= 9
	var base := raw - 8 if turned else raw
	if base < 1 or base > 8 or w <= 0.0:
		return
	var alpha := clampf(float(opts.get("alpha", 1.0)), 0.0, 1.0)
	if alpha <= 0.0:
		return
	var lift := clampf(float(opts.get("lift", 0.0)), 0.0, 1.0)
	var flip := clampf(float(opts.get("flip", 1.0)), -1.0, 1.0)
	var mix := clampf(float(opts.get("mix", 0.0)), 0.0, 1.0)
	var side := (v >> 4) & 1
	var wk := w * float(SIZE[base])
	var t := _tones(pal, side, mix, alpha)
	t["wk"] = wk
	t["w"] = w
	t["raw"] = raw
	if side == 1:
		t["edge"] = Color(pal["charcoal_ink"], (0.5 if w < 52.0 else 0.35) * alpha)
	t["alpha"] = alpha
	t["side"] = side
	var pts := _scale(_units(COAT), wk)
	var k := 1.0 + 0.08 * lift
	var sx := k * (flip if absf(flip) > 0.03 else 0.03)
	var rot := float(opts.get("spin", 0.0)) + (PI if side == 1 else 0.0)
	var main := Transform2D(rot, Vector2(sx, k), 0.0, c)
	ci.draw_set_transform_matrix(Transform2D(rot, Vector2(sx, k), 0.0, c + wk * SHADOW_OFF * (1.0 + 1.2 * lift)))
	_shadow(ci, pts, lift, alpha)
	ci.draw_set_transform_matrix(main)
	_coat(ci, t, pts, base, turned, faces, opts.get("font", null), stitches)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


## Colours for the owner's side, blended toward the other side by `mix`, with alpha applied.
static func _tones(pal: Dictionary, side: int, mix: float, alpha: float) -> Dictionary:
	var own_cloth: Color = pal["camel"] if side == 0 else pal["charcoal"]
	var other_cloth: Color = pal["charcoal"] if side == 0 else pal["camel"]
	var own_ink: Color = pal["camel_ink"] if side == 0 else pal["charcoal_ink"]
	var other_ink: Color = pal["charcoal_ink"] if side == 0 else pal["camel_ink"]
	var cloth := own_cloth.lerp(other_cloth, mix)
	var ink := own_ink.lerp(other_ink, mix)
	# The seam is dark on camel and light on charcoal, so each coat's edge shows in greyscale too.
	var edge: Color = Color(pal["camel_ink"], 0.7) if side == 0 else Color(pal["charcoal_ink"], 0.35)
	return {
		"cloth": Color(cloth, alpha), "ink": Color(ink, alpha), "edge": Color(edge.r, edge.g, edge.b, edge.a * alpha),
		"lining": Color(pal["lining"], alpha), "lining_ink": Color(pal["lining_ink"], alpha),
	}


static func _units(units: Array) -> PackedVector2Array:
	return PackedVector2Array(units)


static func _scale(pts: PackedVector2Array, s: float, off := Vector2.ZERO) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p * s + off)
	return out


## Soft contact shadow: three layers, the nearest the strongest; more when lifted.
static func _shadow(ci: CanvasItem, pts: PackedVector2Array, lift: float, alpha: float) -> void:
	var layers := [[1.12, 0.05], [1.06, 0.09], [1.0, 0.16]]
	for layer in layers:
		var col := Color(0, 0, 0, layer[1] * alpha * (1.0 + 0.7 * lift))
		ci.draw_colored_polygon(_scale(pts, layer[0]), col)


## The coat itself, a felt body lighter at the top left, with a seam and a highlight edge.
static func _coat(ci: CanvasItem, t: Dictionary, pts: PackedVector2Array, base: int, turned: bool,
		faces: String, font, stitches: bool) -> void:
	var wk: float = t["wk"]
	_body(ci, t, pts, base)
	if turned:
		_lining(ci, t, pts)
	if not turned and float(t["w"]) >= 52.0:
		_running(ci, t, pts)
		_speckle(ci, t, pts, base)
	var moves := stitch_moves(int(t["raw"]))
	if stitches and not moves.is_empty():
		_stitches(ci, t, pts, base, turned, moves)
	var ink: Color = t["lining_ink"] if turned else t["ink"]
	_emblem(ci, t, base, turned, faces, font, ink, wk)


static func _body(ci: CanvasItem, t: Dictionary, pts: PackedVector2Array, base: int) -> void:
	var wk: float = t["wk"]
	var cols := PackedColorArray()
	for p in pts:
		var f := clampf(-(p.x + p.y) / wk, -1.0, 1.0)
		cols.append(_shade(t["cloth"], f))
	ci.draw_polygon(pts, cols)
	var rng := RandomNumberGenerator.new()
	rng.seed = base * 131 + int(t["side"]) * 17 + 5
	for i in 9:
		var p := Vector2(rng.randf_range(-0.45, 0.45), rng.randf_range(-0.55, 0.55)) * wk
		if Geometry2D.is_point_in_polygon(p, pts):
			var q := p + Vector2.from_angle(rng.randf() * TAU) * wk * 0.12
			ci.draw_line(p, q, Color(1, 1, 1, 0.07 * float(t["alpha"])), 1.0, true)
	var seam := _closed(pts)
	ci.draw_polyline(seam, t["edge"], maxf(1.0, wk * 0.03), true)
	var light := Color(1, 1, 1, 0.22 * float(t["alpha"]))
	ci.draw_line(pts[0], pts[4], light, maxf(1.0, wk * 0.03), true)
	ci.draw_line(pts[4], pts[3], light, maxf(1.0, wk * 0.03), true)


static func _shade(col: Color, f: float) -> Color:
	if f >= 0.0:
		return col.lightened(0.12 * f)
	return col.darkened(-0.10 * f)


static func _closed(pts: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array(pts)
	out.append(pts[0])
	return out


## Turned over: the lining inside a wide cloth border, a light hairline, and a collar notch.
static func _lining(ci: CanvasItem, t: Dictionary, pts: PackedVector2Array) -> void:
	var wk: float = t["wk"]
	ci.draw_colored_polygon(_scale(pts, 0.84), Color(t["lining_ink"], 0.85 * float(t["alpha"])))
	ci.draw_colored_polygon(_scale(pts, 0.8), t["lining"])
	var notch := PackedVector2Array([Vector2(0, -0.496 * wk), Vector2(0.09 * wk, -0.34 * wk), Vector2(-0.09 * wk, -0.34 * wk)])
	ci.draw_colored_polygon(notch, t["cloth"])


## The stitches sit near the edge in each direction the piece moves: a dot for a step, an arrow
## for a slide, two ticks at the front corners for a knight's jump.
static func _stitches(ci: CanvasItem, t: Dictionary, pts: PackedVector2Array, base: int, turned: bool, moves: Array) -> void:
	var wk: float = t["wk"]
	var inset := wk * (0.06 if turned else 0.16)
	var big := 1.3 if (int(t["side"]) == 0 and float(t["w"]) >= 52.0) else 1.0
	var ink: Color = t["ink"]  # the stitches lie on the owner's cloth, border or not
	var knight := base == 3 and not turned
	for m in moves:
		var d := Vector2(m[0], m[1]).normalized()
		var at := _edge_point(pts, d) - d * inset
		if knight:
			ci.draw_line(at - d * wk * 0.08, at + d * wk * 0.08, ink, maxf(1.6, wk * 0.07), true)
		elif m[2]:
			_arrow(ci, ink, at, d, wk * big)
		else:
			ci.draw_circle(at, maxf(1.6, wk * 0.06) * big, ink)


## Pale running stitches just inside the edge, from 52 px up (as on the reference coat).
static func _running(ci: CanvasItem, t: Dictionary, pts: PackedVector2Array) -> void:
	var wk: float = t["wk"]
	var col := Color((t["cloth"] as Color).lightened(0.5), 0.7 * float(t["alpha"]))
	var inner := _scale(pts, 0.93)
	for i in inner.size():
		ci.draw_dashed_line(inner[i], inner[(i + 1) % inner.size()], col, maxf(1.0, wk * 0.02), wk * 0.05, true, true)


## A very light fibre speckle on the felt, from 52 px up.
static func _speckle(ci: CanvasItem, t: Dictionary, pts: PackedVector2Array, base: int) -> void:
	var wk: float = t["wk"]
	var rng := RandomNumberGenerator.new()
	rng.seed = base * 977 + int(t["side"]) * 31 + 11
	var alpha := float(t["alpha"])
	for i in 70:
		var p := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.6, 0.6)) * wk
		if Geometry2D.is_point_in_polygon(p, pts):
			var col := Color(1, 1, 1, 0.07 * alpha) if rng.randf() < 0.5 else Color(0, 0, 0, 0.07 * alpha)
			ci.draw_rect(Rect2(p, Vector2.ONE), col)


static func _arrow(ci: CanvasItem, col: Color, at: Vector2, d: Vector2, wk: float) -> void:
	var n := Vector2(-d.y, d.x)
	var tip := at + d * wk * 0.09
	var back := at - d * wk * 0.07
	ci.draw_colored_polygon(PackedVector2Array([tip, back + n * wk * 0.08, back - n * wk * 0.08]), col)


## Where the ray from the centre in direction d leaves the coat.
static func _edge_point(pts: PackedVector2Array, d: Vector2) -> Vector2:
	var far := d * 1000.0
	for i in pts.size():
		var hit = Geometry2D.segment_intersects_segment(Vector2.ZERO, far, pts[i], pts[(i + 1) % pts.size()])
		if hit is Vector2:
			return hit
	return Vector2.ZERO


## The centre mark: a drawn emblem, or a letter or Japanese character when the face asks for it.
static func _emblem(ci: CanvasItem, t: Dictionary, base: int, turned: bool, faces: String, font, ink: Color, wk: float) -> void:
	var off := Vector2(0, 0.03 * wk)
	var text := _glyph_text(base, turned, faces, font)
	if text == "":
		_picture(ci, t, base, ink, off, wk * EMB)
		return
	var f: Font = font if font != null else ThemeDB.fallback_font
	var fs := int(maxf(16.0, roundf(wk * 0.52 * EMB)))
	ci.draw_string(f, Vector2(-wk * 0.5, fs * 0.35 + 0.03 * wk), text, HORIZONTAL_ALIGNMENT_CENTER, wk, fs, ink)


## The text of the centre mark, or "" for the drawn emblem. Falls back to letters when the font
## lacks the character.
static func _glyph_text(base: int, turned: bool, faces: String, font) -> String:
	if faces == "pictures":
		return ""
	if faces == "japanese" and font != null:
		var kanji: String = KANJI_TURNED[base] if turned else KANJI[base]
		if kanji != "" and font.has_char(kanji.unicode_at(0)):
			return kanji
	return LETTERS[base]


static func _picture(ci: CanvasItem, t: Dictionary, base: int, ink: Color, off: Vector2, wk: float) -> void:
	var cloth: Color = t["cloth"]
	match base:
		8:
			_poly(ci, [Vector2(-0.25, -0.2), Vector2(-0.12, 0.0), Vector2(0.0, -0.3), Vector2(0.12, 0.0),
				Vector2(0.25, -0.2), Vector2(0.22, 0.14), Vector2(-0.22, 0.14)], wk, off, ink)
			_poly(ci, [Vector2(-0.22, 0.03), Vector2(0.22, 0.03), Vector2(0.22, 0.07), Vector2(-0.22, 0.07)], wk, off, cloth)
		5:
			_sun(ci, wk, off, ink)
		4:
			_crescent(ci, wk, off, ink)
		3:
			_poly(ci, [Vector2(-0.22, 0.26), Vector2(0.2, 0.26), Vector2(0.18, 0.0), Vector2(0.14, -0.14),
				Vector2(0.12, -0.32), Vector2(0.02, -0.2), Vector2(-0.06, -0.22), Vector2(-0.2, -0.06),
				Vector2(-0.24, 0.02), Vector2(-0.2, 0.08), Vector2(-0.04, 0.1), Vector2(-0.1, 0.26)], wk, off, ink)
		2:
			_poly(ci, [Vector2(0.0, -0.34), Vector2(0.12, -0.16), Vector2(0.0, 0.0), Vector2(-0.12, -0.16)], wk, off, ink)
			_poly(ci, [Vector2(-0.035, -0.02), Vector2(0.035, -0.02), Vector2(0.035, 0.28), Vector2(-0.035, 0.28)], wk, off, ink)
		1:
			ci.draw_circle(Vector2(0, -0.14) * wk + off, 0.14 * wk, ink)
			_poly(ci, [Vector2(-0.05, 0.0), Vector2(0.05, 0.0), Vector2(0.09, 0.12), Vector2(-0.09, 0.12)], wk, off, ink)
			_poly(ci, [Vector2(-0.2, 0.12), Vector2(0.2, 0.12), Vector2(0.22, 0.24), Vector2(-0.22, 0.24)], wk, off, ink)
		7:
			_poly(ci, [Vector2(-0.17, -0.14), Vector2(0.17, -0.14), Vector2(0.17, 0.22), Vector2(-0.17, 0.22)], wk, off, ink)
			_poly(ci, [Vector2(-0.18, -0.3), Vector2(-0.06, -0.3), Vector2(-0.06, -0.14), Vector2(-0.18, -0.14)], wk, off, ink)
			_poly(ci, [Vector2(0.06, -0.3), Vector2(0.18, -0.3), Vector2(0.18, -0.14), Vector2(0.06, -0.14)], wk, off, ink)
			_poly(ci, [Vector2(-0.22, 0.22), Vector2(0.22, 0.22), Vector2(0.22, 0.28), Vector2(-0.22, 0.28)], wk, off, ink)
		6:
			_poly(ci, [Vector2(-0.12, -0.2), Vector2(-0.1, -0.28), Vector2(0.0, -0.3), Vector2(0.1, -0.28), Vector2(0.12, -0.2),
				Vector2(0.18, 0.0), Vector2(0.18, 0.2), Vector2(-0.18, 0.2), Vector2(-0.18, 0.0)], wk, off, ink)
			ci.draw_circle(Vector2(0, -0.36) * wk + off, 0.065 * wk, ink)
			ci.draw_line(Vector2(0.03, -0.22) * wk + off, Vector2(-0.07, 0.14) * wk + off, cloth, maxf(1.5, wk * 0.05), true)


## A sun for gold: a solid disc with eight short pointed rays.
static func _sun(ci: CanvasItem, wk: float, off: Vector2, col: Color) -> void:
	ci.draw_circle(off, 0.14 * wk, col)
	for i in 8:
		var a := TAU * i / 8.0
		var tip := off + Vector2.from_angle(a) * 0.26 * wk
		var l := off + Vector2.from_angle(a - 0.28) * 0.18 * wk
		var r := off + Vector2.from_angle(a + 0.28) * 0.18 * wk
		ci.draw_colored_polygon(PackedVector2Array([tip, l, r]), col)


static func _poly(ci: CanvasItem, units: Array, wk: float, off: Vector2, col: Color) -> void:
	var pts := PackedVector2Array()
	for u in units:
		pts.append(u * wk + off)
	fill(ci, pts, col)


## Fills an emblem's outline. An outline that cannot be cut into triangles would draw nothing and
## leave a blank coat, so it is counted for tests/test_piece_art.gd.
static func fill(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	fills += 1
	if Geometry2D.triangulate_polygon(pts).is_empty():
		misses += 1
	ci.draw_colored_polygon(pts, col)


## A crescent: the band between an outer and a smaller, higher circle, filled slice by slice, so it
## can be drawn at every size (one outline with two sharp tips could not).
static func _crescent(ci: CanvasItem, wk: float, off: Vector2, col: Color) -> void:
	var big := 0.26
	var small := 0.2
	var d := 0.12
	var y := (small * small - big * big - d * d) / (2.0 * d)
	var x := sqrt(big * big - y * y)
	var a0 := atan2(y, x)
	var a1 := atan2(y, -x) + TAU
	var s0 := atan2(y + d, x)
	var s1 := atan2(y + d, -x)
	if s1 < s0:
		s1 += TAU
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in SLICES + 1:
		var f := float(i) / SLICES
		outer.append(Vector2.from_angle(lerpf(a0, a1, f)) * big * wk + off)
		inner.append((Vector2(0, -d) + Vector2.from_angle(lerpf(s0, s1, f)) * small) * wk + off)
	for i in SLICES:
		if i == 0:
			fill(ci, PackedVector2Array([outer[0], outer[1], inner[1]]), col)
		elif i == SLICES - 1:
			fill(ci, PackedVector2Array([outer[i], outer[i + 1], inner[i]]), col)
		else:
			fill(ci, PackedVector2Array([outer[i], outer[i + 1], inner[i + 1], inner[i]]), col)
