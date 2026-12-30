extends RefCounted
## Drawing for board.gd: the gold field, the ruled lines, the river with the taken pieces afloat,
## the pieces, and every mark. Static only; `b` is the board Control, which provides unit, origin,
## edge, pal, host, skip, anim, fall, at() and river(). See DESIGN.md › Visual system.

const R = preload("res://scripts/rules.gd")
const PieceArt = preload("res://scripts/piece_art.gd")

const DISC := 0.90  # a piece across, in units
const AFLOAT := 0.56  # a taken piece across
const STACK := 0.24  # the step between two taken pieces of a kind
const HALF_RIVER := 4.25  # the most one side's taken pieces may fill, in units
## Taken pieces in the order they lie from the bank: the heavy ones first.
const ORDER := [5, 6, 4, 3, 2, 7]
const TILE := Vector2i(256, 64)
static var _tiles := {}


static func paint(b) -> void:
	_field(b)
	_ruling(b)
	_water(b)
	_afloat(b)
	_last_move(b)
	_blocked(b)
	_pieces(b)
	_targets(b)
	_check(b)
	_marks(b)
	_motion(b)


# ── field and river ─────────────────────────────────────────────────────────
static func _field(b) -> void:
	var pal: Dictionary = b.pal
	b.draw_rect(Rect2(Vector2.ZERO, b.size), pal["field_edge"])
	var inner: Rect2 = Rect2(Vector2.ZERO, b.size).grow(-b.edge)
	b.draw_texture_rect(_tile(pal["field"]), inner, true)
	var pts := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	b.draw_polygon(pts, PackedColorArray([Color(1, 1, 1, 0.20), Color(1, 1, 1, 0.05), Color(0, 0, 0, 0.10), Color(1, 1, 1, 0.03)]))
	b.draw_rect(inner.grow(-2.5), Color(pal["line"], 0.5), false, 1.0)


## Fine horizontal brushing in the gold, drawn once per colour.
static func _tile(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _tiles.has(key):
		return _tiles[key]
	var img := Image.create(TILE.x, TILE.y, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261230
	for y in TILE.y:
		var row := rng.randf_range(-0.022, 0.022)
		var phase := rng.randf() * TAU
		for x in TILE.x:
			var lum := 1.0 + row + 0.012 * sin(TAU * 2.0 * x / TILE.x + phase) + rng.randf_range(-0.008, 0.008)
			img.set_pixel(x, y, Color(minf(base.r * lum, 1.0), minf(base.g * lum, 1.0), minf(base.b * lum, 1.0)))
	_tiles[key] = ImageTexture.create_from_image(img)
	return _tiles[key]


static func _ruling(b) -> void:
	var col: Color = b.pal["line"]
	var w: float = maxf(1.2, b.unit * 0.034)
	for row in R.ROWS:
		b.draw_line(b.at(row * 9), b.at(row * 9 + 8), col, w, true)
	for c in 9:
		b.draw_line(b.at(c), b.at(36 + c), col, w, true)
		b.draw_line(b.at(45 + c), b.at(81 + c), col, w, true)
	for top in [0, 7]:  # the crossed palaces
		b.draw_line(b.at(top * 9 + 3), b.at(top * 9 + 23), Color(col, 0.75), w, true)
		b.draw_line(b.at(top * 9 + 5), b.at(top * 9 + 21), Color(col, 0.75), w, true)
	var frame: Rect2 = Rect2(b.at(0), b.at(89) - b.at(0)).grow(b.unit * 0.09)
	b.draw_rect(frame, col, false, w * 1.5)
	for p in [19, 25, 27, 29, 31, 33, 35, 64, 70, 54, 56, 58, 60, 62]:  # where cannons and soldiers start
		_corner_ticks(b, p, 0.10, 0.12, Color(col, 0.8), w)


## Small angle ticks round a point, left out where they would leave the board.
static func _corner_ticks(b, p: int, gap: float, len: float, col: Color, w: float) -> void:
	var c: Vector2 = b.at(p)
	for sx in [-1.0, 1.0]:
		if (p % 9 == 0 and sx < 0.0) or (p % 9 == 8 and sx > 0.0):
			continue
		for sy in [-1.0, 1.0]:
			var k: Vector2 = c + Vector2(sx, sy) * b.unit * gap
			b.draw_line(k, k + Vector2(sx * b.unit * len, 0), col, w, true)
			b.draw_line(k, k + Vector2(0, sy * b.unit * len), col, w, true)


## The river: dark water between two banks, long uneven wave strokes and a few flecks of pearl.
static func _water(b) -> void:
	var r: Rect2 = b.river()
	var u: float = b.unit
	r = Rect2(b.edge, r.position.y + u * 0.06, b.size.x - b.edge * 2.0, r.size.y - u * 0.12)
	var water: Color = b.pal["water"]
	var foam: Color = b.pal["foam"]
	b.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([water.lightened(0.10), water, water.darkened(0.18), water.darkened(0.05)]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 11:
		var y := r.position.y + r.size.y * (0.09 + 0.82 * i / 10.0)
		var x: float = r.position.x + rng.randf_range(0.0, 1.6) * u
		while x < r.end.x - u * 0.4:
			var len: float = minf(rng.randf_range(0.9, 2.3) * u, r.end.x - x)
			_wave(b, Vector2(x, y), len, u * 0.05, Color(foam, rng.randf_range(0.14, 0.30)), maxf(1.0, u * 0.03))
			x += len + rng.randf_range(0.5, 1.7) * u
	for _i in 16:
		var at := r.position + Vector2(rng.randf(), rng.randf()) * r.size
		b.draw_circle(at, u * rng.randf_range(0.012, 0.028), Color(foam, 0.5), true, -1.0, true)
	for y in [r.position.y, r.end.y]:
		b.draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), b.pal["line"], maxf(1.5, u * 0.05), true)


static func _wave(b, from: Vector2, len: float, amp: float, col: Color, w: float) -> void:
	var pts := PackedVector2Array()
	for i in 13:
		var f := i / 12.0
		pts.append(from + Vector2(len * f, sin(f * TAU * 1.25) * amp))
	b.draw_polyline(pts, col, w, true)


# ── taken pieces, afloat ────────────────────────────────────────────────────
## Where each taken piece lies: [{"v","c"}]. Black ones from the left bank, cinnabar from the right.
static func afloat(b, less: int = 0) -> Array:
	var out: Array = []
	var r: Rect2 = b.river()
	for side in 2:
		var counts: PackedInt32Array = b.host.taken_counts()[side]
		var places: Array = []
		var x := 0.0
		for t in ORDER:
			var many := int(counts[t]) - (1 if less == (t | side << 4) else 0)
			for k in many:
				places.append([t | side << 4, x])
				x += STACK if k < many - 1 else AFLOAT + 0.04
		var fit := minf(1.0, HALF_RIVER / maxf(x + 0.3, 0.01))
		for place in places:
			var dx: float = (0.42 + float(place[1]) * fit) * b.unit
			var y: float = r.get_center().y
			out.append({"v": place[0], "c": Vector2(r.position.x + dx if side == 1 else r.end.x - dx, y)})
	return out


## The place of the piece just taken: the last of its kind.
static func berth(b, v: int) -> Vector2:
	var found: Vector2 = b.river().get_center()
	for f in afloat(b):
		if f["v"] == v:
			found = f["c"]
	return found


static func _afloat(b) -> void:
	var w: float = b.unit * AFLOAT
	for f in afloat(b, int(b.fall.get("v", 0))):
		b.draw_circle(f["c"] + Vector2(0, w * 0.06), w * 0.56, Color(b.pal["foam"], 0.22), true, -1.0, true)
		_piece(b, f["v"], f["c"], w, {"plain": true})


# ── pieces and marks ────────────────────────────────────────────────────────
static func _piece(b, v: int, c: Vector2, w: float, opts: Dictionary) -> void:
	opts["font"] = b.host.f_face()
	PieceArt.paint(b, b.pal, v, c, w, b.host.face, opts)


static func _pieces(b) -> void:
	var board: PackedInt32Array = b.host.st["board"]
	var w: float = b.unit * DISC
	for p in board.size():
		if board[p] != 0 and p != b.skip:
			_piece(b, board[p], b.at(p), w, {"lift": 1.0 if p == b.host.sel else 0.0})


## A mark that may cross the gold, a piece or the water: a pale line under the dark one.
static func _mline(b, a: Vector2, z: Vector2, w: float, dash: float = 0.0) -> void:
	b.draw_line(a, z, Color(b.pal["foam"], 0.75), w + 3.0, true)
	if dash > 0.0:
		b.draw_dashed_line(a, z, b.pal["mark"], w, dash, true, true)
	else:
		b.draw_line(a, z, b.pal["mark"], w, true)


static func _ring(b, c: Vector2, r: float, w: float, dashes: int = 0) -> void:
	b.draw_arc(c, r, 0.0, TAU, 48, Color(b.pal["foam"], 0.75), w + 3.0, true)
	if dashes == 0:
		b.draw_arc(c, r, 0.0, TAU, 48, b.pal["mark"], w, true)
		return
	for i in dashes:
		var a := TAU * i / dashes
		b.draw_arc(c, r, a, a + TAU / dashes * 0.6, 8, b.pal["mark"], w, true)


## Last move: ticks round the point it left and the one it reached.
static func _last_move(b) -> void:
	var log: Array = b.host.st["log"]
	if log.is_empty():
		return
	var m := int(log[-1])
	for p in [R.from_of(m), R.to_of(m)]:
		var c: Vector2 = b.at(p)
		for i in 4:
			var d := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
			b.draw_line(c + d * b.unit * 0.50, c + d * b.unit * 0.64, b.pal["mark"], maxf(2.0, b.unit * 0.07), true)


## A dot on an empty point; on a piece that can be taken, four arcs round it.
static func _targets(b) -> void:
	var board: PackedInt32Array = b.host.st["board"]
	for p in b.host.targets:
		if board[p] == 0:
			b.draw_circle(b.at(p), b.unit * 0.17, Color(b.pal["foam"], 0.85), true, -1.0, true)
			b.draw_circle(b.at(p), b.unit * 0.13, b.pal["mark"], true, -1.0, true)
		else:
			_ring(b, b.at(p), b.unit * 0.49, maxf(2.6, b.unit * 0.075), 4)


## The points a horse or an elephant loses: hollow. The bar on the piece that blocks comes later,
## with the marks, so that it lies on top.
static func _blocked(b) -> void:
	for x in _blocks(b):
		if x["kind"] != "screen":
			for p in x["to"]:
				b.draw_arc(b.at(p), b.unit * 0.12, 0.0, TAU, 24, Color(b.pal["mark"], 0.75), 1.6, true)


static func _blocks(b) -> Array:
	return R.blocks(b.host.st["board"], b.host.sel) if b.host.sel >= 0 else []


static func _block_marks(b) -> void:
	for x in _blocks(b):
		var from: Vector2 = b.at(b.host.sel)
		var c: Vector2 = b.at(int(x["at"]))
		if x["kind"] == "screen":
			for t in x["to"]:
				if int(t) in b.host.targets:  # not when the jump would open your own general
					_leap(b, from, b.at(int(t)))
			continue
		var d: Vector2 = (c - from).normalized()
		var n: Vector2 = Vector2(-d.y, d.x) * b.unit * 0.36
		var mid: Vector2 = c - d * b.unit * 0.30
		_mline(b, mid - n, mid + n, maxf(3.0, b.unit * 0.12))


## The cannon's jump: a low arc from the cannon to the piece it can take.
static func _leap(b, a: Vector2, z: Vector2) -> void:
	var side := Vector2(1, 0) if absf(a.x - z.x) < 1.0 else Vector2(0, -1)
	if side.x > 0.0 and a.x > b.size.x * 0.5:
		side = -side
	var top: Vector2 = (a + z) / 2.0 + side * b.unit * 0.95
	var pts := PackedVector2Array()
	for i in 25:
		var f := i / 24.0
		pts.append(a.lerp(top, f).lerp(top.lerp(z, f), f))
	b.draw_polyline(pts, Color(b.pal["foam"], 0.8), maxf(2.0, b.unit * 0.06) + 3.0, true)
	b.draw_polyline(pts, b.pal["mark"], maxf(2.0, b.unit * 0.06), true)
	b.draw_circle(pts[12], b.unit * 0.10, b.pal["foam"], true, -1.0, true)
	b.draw_circle(pts[12], b.unit * 0.07, b.pal["mark"], true, -1.0, true)


## Check: a dashed line from each checker to the general, and a ring round him.
static func _check(b) -> void:
	var st: Dictionary = b.host.st
	if b.host.checkers.is_empty():
		return
	var g: int = R.general_point(st["board"], int(st["turn"]))
	if g < 0:
		return
	var z: Vector2 = b.at(g)
	for c in b.host.checkers:
		var a: Vector2 = b.at(int(c))
		var d: Vector2 = (z - a).normalized() * b.unit * 0.46
		if a.distance_to(z) > b.unit * 1.05:
			_mline(b, a + d, z - d, maxf(2.2, b.unit * 0.065), b.unit * 0.18)
	_ring(b, z, b.unit * 0.49, maxf(2.6, b.unit * 0.075))


static func _marks(b) -> void:
	var hint: int = b.host.hint_m
	if hint >= 0:
		var a: Vector2 = b.at(R.from_of(hint))
		var z: Vector2 = b.at(R.to_of(hint))
		var d: Vector2 = (z - a).normalized() * b.unit * 0.50
		_mline(b, a + d, z - d if a.distance_to(z) > b.unit * 1.1 else z, maxf(2.2, b.unit * 0.065), b.unit * 0.16)
		for c in [a, z]:
			_ring(b, c, b.unit * 0.50, maxf(2.6, b.unit * 0.075), 10)
	if b.host.sel >= 0 and not b.dragging:
		_ring(b, b.at(b.host.sel), b.unit * 0.52, maxf(2.4, b.unit * 0.065))
	_block_marks(b)
	_reasons(b)


## Checkmate: a line from each covering piece to each escape point, with a cross there, drawn one
## after another as reasons_t rises from 0 to 1.
static func _reasons(b) -> void:
	var reasons: Array = b.host.reasons
	var t: float = b.host.reasons_t
	for k in reasons.size():
		var f := clampf(t * reasons.size() - k, 0.0, 1.0)
		var r: Dictionary = reasons[k]
		if f <= 0.0 or r["kind"] != "covered":
			continue
		var z: Vector2 = b.at(int(r["p"]))
		for q in r["by"]:
			var a: Vector2 = b.at(int(q))
			var d: Vector2 = (z - a).normalized() * b.unit * 0.46
			if a.distance_to(z) > b.unit * 0.5:
				_mline(b, a + d, (a + d).lerp(z, f), maxf(1.6, b.unit * 0.045))
	for k in reasons.size():
		var r: Dictionary = reasons[k]
		if t * reasons.size() - k < 0.6 or r["kind"] != "covered":
			continue
		var c: Vector2 = b.at(int(r["p"]))
		var s: float = b.unit * 0.17
		if int(b.host.st["board"][int(r["p"])]) != 0:
			c += Vector2(0.36, -0.36) * b.unit  # never over a picture
			s *= 0.6
		_mline(b, c + Vector2(-s, -s), c + Vector2(s, s), maxf(2.6, b.unit * 0.08))
		_mline(b, c + Vector2(-s, s), c + Vector2(s, -s), maxf(2.6, b.unit * 0.08))


# ── motion ──────────────────────────────────────────────────────────────────
static func _motion(b) -> void:
	var w: float = b.unit * DISC
	if not b.fall.is_empty():
		var f: Dictionary = b.fall
		var e: float = b.fall_t * b.fall_t * (3.0 - 2.0 * b.fall_t)
		var c: Vector2 = (f["start"] as Vector2).lerp(f["end"], e)
		if b.fall_t > 0.55:
			for k in 2:
				var g := clampf((b.fall_t - 0.55 - 0.12 * k) / 0.33, 0.0, 1.0)
				b.draw_arc(f["end"], b.unit * (0.28 + 0.42 * g), 0.0, TAU, 40, Color(b.pal["foam"], 0.8 * (1.0 - g)), 2.0, true)
		_piece(b, int(f["v"]), c, lerpf(w, b.unit * AFLOAT, e), {"lift": sin(PI * b.fall_t) * 0.8})
	if not b.anim.is_empty():
		var e: float = b.slide_t * b.slide_t * (3.0 - 2.0 * b.slide_t)
		_piece(b, int(b.anim["v"]), (b.anim["start"] as Vector2).lerp(b.at(int(b.anim["to"])), e), w, {"lift": sin(PI * b.slide_t) * 0.5})
	if b.dragging:
		_piece(b, b.drag_v, b.drag_pos, w, {"lift": 1.0})
