extends RefCounted
## Drawing for board.gd: blue-grey flannel with a stitched edge, chalk ruling with a hand-drawn
## wobble, crosses at the turning zones, the coats, and every mark. Static only; `b` is the board
## Control, which provides n, unit, origin, edge, pal, host, skip_sq, anim, fly and at().
## See DESIGN.md › Visual system and › Motion.

const R = preload("res://scripts/rules.gd")
const PieceArt = preload("res://scripts/piece_art.gd")

const TILE := 128
const COAT_SCALE := 0.84
const CHALK_ALPHA := 0.45
## Rows at each end of the board that are the turning zone, by board size.
const ZONE_ROWS := {5: 1, 9: 3}
static var _tiles := {}


static func paint(b) -> void:
	_ground(b)
	_ruling(b)
	_zone_crosses(b)
	_last_move(b)
	_targets(b)
	_pieces(b)
	_check(b)
	_marks(b)
	_motion(b)


## Flannel: a fine diagonal twill and fibre noise, tiled once per colour; a soft light from the
## upper left; a stitched line round the cloth.
static func _ground(b) -> void:
	var pal: Dictionary = b.pal
	b.draw_rect(Rect2(Vector2.ZERO, b.size), pal["cloth_edge"])
	var inner := Rect2(Vector2(b.edge, b.edge), b.size - Vector2(b.edge, b.edge) * 2.0)
	b.draw_texture_rect(_tile(pal), inner, true)
	var pts := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	b.draw_polygon(pts, PackedColorArray([Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.04), Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.05)]))
	_dashed_rect(b, inner.grow(-b.edge * 0.5), Color(pal["chalk"], 0.22), 1.0, 4.0, 3.0)


static func _tile(pal: Dictionary) -> ImageTexture:
	var base: Color = pal["cloth"]
	var key := base.to_html()
	if _tiles.has(key):
		return _tiles[key]
	var img := Image.create(TILE, TILE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	for y in TILE:
		for x in TILE:
			var twill := sin((x + y) * TAU / 8.0) * 0.5 + 0.5
			var lum := 0.97 + 0.05 * twill + 0.03 * (rng.randf() - 0.5)
			img.set_pixel(x, y, Color(clampf(base.r * lum, 0.0, 1.0), clampf(base.g * lum, 0.0, 1.0), clampf(base.b * lum, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_tiles[key] = tex
	return tex


static func _dashed_rect(b, r: Rect2, col: Color, w: float, dash: float, gap: float) -> void:
	var a := r.position
	var c := Vector2(r.end.x, r.position.y)
	var d := r.end
	var e := Vector2(r.position.x, r.end.y)
	for pair in [[a, c], [c, d], [d, e], [e, a]]:
		b.draw_dashed_line(pair[0], pair[1], col, w, dash, true, true)


## The chalk ruling: n+1 lines each way, each a little uneven, drawn at 45 % alpha.
static func _ruling(b) -> void:
	var col := Color(b.pal["chalk"], CHALK_ALPHA)
	var w: float = maxf(1.0, b.unit * 0.025)
	for i in b.n + 1:
		_hand_line(b, b.origin + Vector2(0, i) * b.unit, b.origin + Vector2(b.n, i) * b.unit, col, w, i * 2 + 1)
		_hand_line(b, b.origin + Vector2(i, 0) * b.unit, b.origin + Vector2(i, b.n) * b.unit, col, w, i * 2 + 2)


static func _hand_line(b, a: Vector2, z: Vector2, col: Color, w: float, seed_n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_n * 977 + b.n
	var nrm := Vector2(-(z - a).normalized().y, (z - a).normalized().x)
	var segs := 6
	var pts := PackedVector2Array()
	for k in segs + 1:
		var wob := 0.0
		if k > 0 and k < segs:
			wob = rng.randf_range(-1.0, 1.0) * b.unit * 0.012
		pts.append(a.lerp(z, float(k) / segs) + nrm * wob)
	b.draw_polyline(pts, col, w, true)


## Small chalk crosses at the corners of both turning zones, and nothing else.
static func _zone_crosses(b) -> void:
	var z: int = int(ZONE_ROWS.get(b.n, 1))
	var col := Color(b.pal["chalk"], 0.7)
	for y in [0, z, b.n - z, b.n]:
		for x in [0, b.n]:
			var c: Vector2 = b.origin + Vector2(x, y) * b.unit
			var s: float = b.unit * 0.13
			b.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 1.5, true)
			b.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 1.5, true)


## Last move: a dashed corner stitch on the square it left and the one it landed on.
static func _last_move(b) -> void:
	var log: Array = b.host.st["log"]
	if log.is_empty():
		return
	var m := int(log[-1])
	var col := Color(b.pal["chalk"], 0.9)
	var from := R.from_of(m)
	if from < b.n * b.n:
		_corners(b, from, b.unit * 0.2, col, 1.5, true)
	_corners(b, R.to_of(m), b.unit * 0.2, col, 1.5, true)


## Empty targets get a dot; a capture gets corner brackets.
static func _targets(b) -> void:
	var board: PackedInt32Array = b.host.st["board"]
	var col := Color(b.pal["chalk"], 0.9)
	for p in b.host.targets:
		if board[p] == 0:
			b.draw_circle(b.at(p), b.unit * 0.12, col)
		else:
			_corners(b, p, b.unit * 0.3, col, 2.2, false)


static func _pieces(b) -> void:
	var board: PackedInt32Array = b.host.st["board"]
	var w: float = b.unit * COAT_SCALE
	for p in board.size():
		var v: int = board[p]
		if v == 0 or p == b.skip_sq:
			continue
		_coat(b, v, b.at(p), w, {"lift": 1.0 if p == b.host.sel else 0.0})
	if b.dragging:
		_coat(b, b.drag_v, b.drag_pos, w, {"lift": 1.0})


static func _coat(b, v: int, c: Vector2, w: float, opts: Dictionary) -> void:
	opts["font"] = b.host.f_face()
	PieceArt.paint(b, b.pal, v, c, w, b.host.face, b.host.stitches, opts)


## Check: a dashed chalk line from each checker to the king, and a ring round the king.
static func _check(b) -> void:
	var st: Dictionary = b.host.st
	var checkers: Array = b.host.checkers
	if checkers.is_empty():
		return
	var king: int = R.king_square(st["board"], int(st["turn"]))
	if king < 0:
		return
	var col := Color(b.pal["chalk"], 0.9)
	for c in checkers:
		b.draw_dashed_line(b.at(c), b.at(king), col, 2.0, 6.0, true, true)
	b.draw_arc(b.at(king), b.unit * 0.44, 0.0, TAU, 40, Color(b.pal["chalk"]), 2.4, true)


## Hint: dashed outline on both squares. Selection: a solid outline on the chosen square.
static func _marks(b) -> void:
	var chalk: Color = b.pal["chalk"]
	var hint: int = b.host.hint_m
	if hint >= 0:
		for p in [R.from_of(hint), R.to_of(hint)]:
			if p < b.n * b.n:
				_outline(b, p, Color(chalk, 0.95), 2.0, true)
	var sel: int = b.host.sel
	if sel >= 0 and sel < b.n * b.n:
		_outline(b, sel, Color(chalk, 0.95), 2.2, false)
	_reasons(b)


## Mate: a thin line from the edge of each covering piece to each escape square, with a cross
## there. The lines are drawn one after another as reasons_t rises from 0 to 1.
static func _reasons(b) -> void:
	var reasons: Array = b.host.reasons
	var t: float = b.host.reasons_t
	if reasons.is_empty() or t <= 0.0:
		return
	var col := Color(b.pal["chalk"], 0.85)
	var coat_r: float = b.unit * 0.45
	for k in reasons.size():
		var frac := clampf(t * reasons.size() - k, 0.0, 1.0)
		if frac <= 0.0:
			continue
		var r: Dictionary = reasons[k]
		if r["kind"] != "covered":
			continue  # off the board, or taken up by a piece of his own
		var p := int(r["p"])
		var target: Vector2 = b.at(p)
		var by: Array = r.get("by", [])
		for q in by:
			var a: Vector2 = b.at(int(q))
			var start: Vector2 = a + (target - a).normalized() * coat_r
			b.draw_line(start, start.lerp(target, frac), col, 1.2, true)
		if frac > 0.6:
			_cross_at(b, p, by, col, (frac - 0.6) / 0.4)


## A cross on an empty escape square; on an occupied one, a small cross in the corner nearest the
## covering piece at 40 % size, so it never covers an emblem.
static func _cross_at(b, p: int, by: Array, col: Color, f: float) -> void:
	var board: PackedInt32Array = b.host.st["board"]
	var c: Vector2 = b.at(p)
	var f2 := clampf(f, 0.0, 1.0)
	if board[p] == 0:
		_cross(b, c, b.unit * 0.14 * f2, col)
		return
	var toward := Vector2.RIGHT
	if not by.is_empty():
		toward = (b.at(int(by[0])) - c).normalized()
	var corner: Vector2 = c + Vector2(1.0 if toward.x >= 0.0 else -1.0, 1.0 if toward.y >= 0.0 else -1.0) * b.unit * 0.36
	_cross(b, corner, b.unit * 0.14 * 0.4 * f2, col)


static func _cross(b, c: Vector2, s: float, col: Color) -> void:
	b.draw_line(c + Vector2(-s, -s), c + Vector2(s, s), col, 1.6, true)
	b.draw_line(c + Vector2(-s, s), c + Vector2(s, -s), col, 1.6, true)


## The moving coat: it slides, then turns over (flip), or for a capture flies to the pocket.
static func _motion(b) -> void:
	var w: float = b.unit * COAT_SCALE
	if not b.anim.is_empty():
		var a: Dictionary = b.anim
		var e: float = b.slide_t * b.slide_t * (3.0 - 2.0 * b.slide_t)
		var pos: Vector2 = (a["start"] as Vector2).lerp(b.at(int(a["to"])), e)
		var flip := 1.0
		var show: int = int(a["after"])
		if a["turn"]:
			flip = absf(cos(PI * b.flip_t))
			show = int(a["before"]) if b.flip_t < 0.5 else int(a["after"])
		_coat(b, show, pos, w, {"flip": flip, "lift": sin(PI * b.slide_t) * 0.5})
	if not b.fly.is_empty():
		var f: Dictionary = b.fly
		var e2: float = b.fly_t * b.fly_t * (3.0 - 2.0 * b.fly_t)
		var pos2: Vector2 = (f["start"] as Vector2).lerp(f["end"], e2)
		_coat(b, int(f["v"]), pos2, w, {"spin": PI * b.fly_t, "mix": b.fly_t, "lift": sin(PI * b.fly_t) * 0.6})


static func _outline(b, p: int, col: Color, w: float, dashed: bool) -> void:
	var r: Rect2 = b.rect_of(p).grow(-b.unit * 0.05)
	var pts := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position]
	if dashed:
		for i in 4:
			b.draw_dashed_line(pts[i], pts[i + 1], col, w, 5.0, true, true)
	else:
		b.draw_polyline(PackedVector2Array(pts), col, w, true)


## Four L-shaped corners on a square, solid or dashed.
static func _corners(b, p: int, len: float, col: Color, w: float, dashed: bool) -> void:
	var r: Rect2 = b.rect_of(p).grow(-b.unit * 0.07)
	for cx in [r.position.x, r.end.x]:
		for cy in [r.position.y, r.end.y]:
			var c := Vector2(cx, cy)
			var hx := Vector2(-len if cx > r.position.x + 0.5 else len, 0)
			var vy := Vector2(0, -len if cy > r.position.y + 0.5 else len)
			for seg in [[c, c + hx], [c, c + vy]]:
				if dashed:
					b.draw_dashed_line(seg[0], seg[1], col, w, 3.0, true, true)
				else:
					b.draw_line(seg[0], seg[1], col, w, true)
