extends Control
## Small drawings for the "?" sheet: a piece on a scrap of the gold board (drawn by piece_art.gd),
## the marks of the key (the shapes of board_art.gd) and three illustrated steps.

const PieceArt = preload("res://scripts/piece_art.gd")

## Kinds: piece (uses v), own, theirs, target, selected, last, hint, check, cover, leg, screen,
## river, step_points, step_leg, step_cannon. v is a piece value (type | side << 4).
var kind := "piece"
var v := 1
var pal: Dictionary = {}
var face := "pictures"
var font: Font = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	if pal.is_empty():
		return
	var s := minf(size.x, size.y)
	var c := size / 2.0
	draw_rect(Rect2(Vector2.ZERO, size), pal["field"])
	if kind != "piece" and not kind.begins_with("step"):
		_lines(c, s)
	match kind:
		"piece":
			_piece(c, v, s * 0.86)
		"own":
			_piece(c, 4, s * 0.86)
		"theirs":
			_piece(c, 4 | 16, s * 0.86)
		"target":
			_dot(Vector2(size.x * 0.22, c.y), s * 0.12)
			_piece(Vector2(size.x * 0.68, c.y), 7 | 16, s * 0.60)
			_arcs(Vector2(size.x * 0.68, c.y), s * 0.37, 4)
		"selected":
			_piece(c, 4, s * 0.70)
			draw_arc(c, s * 0.42, 0.0, TAU, 40, pal["mark"], 2.6, true)
		"last":
			for i in 4:
				var d := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
				draw_line(c + d * s * 0.26, c + d * s * 0.42, pal["mark"], 3.0, true)
		"hint":
			_piece(c, 4, s * 0.66)
			_arcs(c, s * 0.42, 10)
		"check":
			_piece(Vector2(s * 0.24, c.y), 5 | 16, s * 0.44)
			_piece(Vector2(size.x - s * 0.28, c.y), 1, s * 0.44)
			draw_dashed_line(Vector2(s * 0.47, c.y), Vector2(size.x - s * 0.54, c.y), pal["mark"], 2.4, 4.0)
			draw_arc(Vector2(size.x - s * 0.28, c.y), s * 0.25, 0.0, TAU, 32, pal["mark"], 2.4, true)
		"cover":
			var k := s * 0.17
			draw_line(c + Vector2(-k, -k), c + Vector2(k, k), pal["mark"], 3.4, true)
			draw_line(c + Vector2(-k, k), c + Vector2(k, -k), pal["mark"], 3.4, true)
		"leg":
			_piece(c + Vector2(s * 0.08, 0), 7 | 16, s * 0.62)
			_bar(c + Vector2(-s * 0.25, 0), s * 0.22)
		"screen":
			_leap(Vector2(size.x * 0.10, size.y * 0.80), Vector2(size.x * 0.90, size.y * 0.80), s * 0.9)
		"river":
			draw_rect(Rect2(Vector2.ZERO, size), pal["water"])
			_piece(Vector2(size.x * 0.34, c.y), 7 | 16, s * 0.52, {"plain": true})
			_piece(Vector2(size.x * 0.66, c.y), 6 | 16, s * 0.52, {"plain": true})
		"step_points":
			for y in [0.2, 0.55, 0.9]:
				draw_line(Vector2(0, size.y * y), Vector2(size.x, size.y * y), pal["line"], 1.6, true)
			for x in [0.14, 0.38, 0.62, 0.86]:
				draw_line(Vector2(size.x * x, 0), Vector2(size.x * x, size.y), pal["line"], 1.6, true)
			_piece(Vector2(size.x * 0.38, size.y * 0.55), 5, s * 0.40)
			for p in [Vector2(0.62, 0.55), Vector2(0.86, 0.55), Vector2(0.38, 0.2), Vector2(0.14, 0.55), Vector2(0.38, 0.9)]:
				_dot(size * p, s * 0.07)
		"step_leg":
			_grid()
			_piece(Vector2(size.x * 0.24, c.y), 4, s * 0.42)
			_piece(Vector2(size.x * 0.52, c.y), 7 | 16, s * 0.38)
			_bar(Vector2(size.x * 0.40, c.y), s * 0.16)
			for y in [0.18, 0.82]:
				draw_arc(Vector2(size.x * 0.82, size.y * y), s * 0.08, 0.0, TAU, 24, pal["mark"], 2.0, true)
		"step_cannon":
			_grid()
			var y := size.y * 0.66
			_piece(Vector2(size.x * 0.17, y), 6, s * 0.40)
			_piece(Vector2(size.x * 0.50, y), 7, s * 0.36)
			_piece(Vector2(size.x * 0.83, y), 5 | 16, s * 0.40)
			_leap(Vector2(size.x * 0.17, y - s * 0.16), Vector2(size.x * 0.83, y - s * 0.16), s * 0.62)


func _lines(c: Vector2, _s: float) -> void:
	draw_line(Vector2(0, c.y), Vector2(size.x, c.y), Color(pal["line"], 0.7), 1.4, true)
	draw_line(Vector2(c.x, 0), Vector2(c.x, size.y), Color(pal["line"], 0.7), 1.4, true)


func _grid() -> void:
	for y in [0.18, 0.5, 0.82]:
		draw_line(Vector2(0, size.y * y), Vector2(size.x, size.y * y), Color(pal["line"], 0.45), 1.2, true)


func _piece(at: Vector2, piece: int, width: float, extra: Dictionary = {}) -> void:
	var opts: Dictionary = {"font": font}
	opts.merge(extra)
	PieceArt.paint(self, pal, piece, at, width, face, opts)


func _dot(at: Vector2, r: float) -> void:
	draw_circle(at, r * 1.3, Color(pal["foam"], 0.85), true, -1.0, true)
	draw_circle(at, r, pal["mark"], true, -1.0, true)


func _arcs(at: Vector2, r: float, n: int) -> void:
	for i in n:
		var a := TAU * i / n
		draw_arc(at, r, a, a + TAU / n * 0.6, 8, pal["mark"], 2.6, true)


func _bar(at: Vector2, half: float) -> void:
	draw_line(at + Vector2(0, -half), at + Vector2(0, half), Color(pal["foam"], 0.85), 7.0, true)
	draw_line(at + Vector2(0, -half), at + Vector2(0, half), pal["mark"], 4.0, true)


func _leap(a: Vector2, z: Vector2, high: float) -> void:
	var top := (a + z) / 2.0 + Vector2(0, -high)
	var pts := PackedVector2Array()
	for i in 21:
		var f := i / 20.0
		pts.append(a.lerp(top, f).lerp(top.lerp(z, f), f))
	draw_polyline(pts, pal["mark"], 2.6, true)
	draw_circle(pts[10], 3.6, pal["mark"], true, -1.0, true)
