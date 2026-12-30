extends Control
## Small drawings for the "?" sheet: a piece on a scrap of blue flannel (drawn by piece_art.gd),
## the marks of the key (the shapes of board_art.gd) and three illustrated steps.

const PieceArt = preload("res://scripts/piece_art.gd")

## Kinds: piece (uses v), own, theirs, lining, dot, arrow, knight, target, selected, last, hint,
## check, cover, pocket, step_stitch, step_take, step_turn. v is a piece value (type | side << 4).
var kind := "piece"
var v := 1
var pal: Dictionary = {}
var face := "pictures"
var font: Font = null
var stitches := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	if pal.is_empty():
		return
	var s := minf(size.x, size.y)
	var c := size / 2.0
	var w := s * 0.66
	var r := Rect2(Vector2.ZERO, size)
	match kind:
		"piece":
			_scrap(r)
			_coat(c, v, w)
		"own":
			_scrap(r)
			_coat(c, 1, w)
		"theirs":
			_scrap(r)
			_coat(c, 1 | 16, w)
		"lining":
			_scrap(r)
			_coat(c, 9, w)
		"dot":
			_scrap(r)
			draw_circle(c, s * 0.1, pal["chalk"])
		"arrow":
			_scrap(r)
			_arrow(c + Vector2(-s * 0.36, 0.0), c + Vector2(s * 0.36, 0.0))
		"knight":
			_scrap(r)
			_coat(c + Vector2(-s * 0.2, s * 0.12), 4, s * 0.3)
			_tick(c + Vector2(s * 0.24, -s * 0.2))
			_tick(c + Vector2(s * 0.24, s * 0.2))
		"target":
			_scrap(r)
			draw_circle(c, s * 0.09, pal["chalk"])
			_corners(c + Vector2(s * 0.3, 0.0), s * 0.13, pal["chalk"])
		"selected":
			_scrap(r)
			_coat(c, 4, w * 0.9)
			draw_arc(c, s * 0.42, 0.0, TAU, 40, pal["chalk"], 2.0, true)
		"last":
			_scrap(r)
			_corners(c + Vector2(-s * 0.2, 0.0), s * 0.14, pal["chalk"])
			_corners(c + Vector2(s * 0.2, 0.0), s * 0.14, pal["chalk"])
		"hint":
			_scrap(r)
			_coat(c, 4, w * 0.9)
			_dashed_square(c, s * 0.42, pal["chalk"])
		"check":
			_scrap(r)
			_coat(c + Vector2(-s * 0.26, 0.0), 7 | 16, s * 0.42)
			_coat(c + Vector2(s * 0.24, 0.0), 8, s * 0.42)
			draw_dashed_line(c + Vector2(-s * 0.04, 0.0), c + Vector2(s * 0.12, 0.0), pal["chalk"], 2.0, 5.0)
			draw_arc(c + Vector2(s * 0.24, 0.0), s * 0.3, 0.0, TAU, 32, pal["chalk"], 2.0, true)
		"cover":
			_scrap(r)
			var k := s * 0.16
			draw_line(c + Vector2(-k, -k), c + Vector2(k, k), pal["chalk"], 3.0, true)
			draw_line(c + Vector2(-k, k), c + Vector2(k, -k), pal["chalk"], 3.0, true)
		"pocket":
			_pocket(r)
		"step_stitch":
			_scrap(r)
			_coat(c, 4, s * 0.62)
		"step_take":
			_scrap(r)
			_coat(Vector2(size.x * 0.24, c.y), 1 | 16, s * 0.46)
			_arrow(Vector2(size.x * 0.44, c.y), Vector2(size.x * 0.58, c.y))
			_coat(Vector2(size.x * 0.78, c.y), 1, s * 0.46)
		"step_turn":
			_scrap(r)
			var u := size.x / 3.0
			_coat(Vector2(u * 0.56, c.y), 4, s * 0.42)
			_coat(Vector2(u * 1.5, c.y), 12, s * 0.42, {"flip": 0.35})
			_coat(Vector2(u * 2.44, c.y), 12, s * 0.42)


## A coat in the same colours, stitches and face as the rest of the game.
func _coat(at: Vector2, piece: int, width: float, extra: Dictionary = {}) -> void:
	var opts: Dictionary = {"font": font}
	opts.merge(extra)
	PieceArt.paint(self, pal, piece, at, width, face, stitches, opts)


## Blue flannel with a faint weave, clipped to the scrap.
func _scrap(r: Rect2) -> void:
	draw_rect(r, pal["cloth"])
	var step := maxf(6.0, r.size.y / 6.0)
	var weave := Color(pal["chalk"], 0.06)
	var x := -r.size.y
	while x < r.size.x:
		draw_line(Vector2(x, r.size.y), Vector2(x + r.size.y, 0.0), weave, 1.0, true)
		x += step
	draw_rect(r, pal["cloth_edge"], false, 1.0)


func _pocket(r: Rect2) -> void:
	draw_rect(r, pal["panel"])
	var top := r.position.y + r.size.y * 0.3
	var bottom := r.position.y + r.size.y * 0.7
	var x := r.position.x + 4.0
	while x < r.end.x - 2.0:
		draw_circle(Vector2(x, top), 1.4, pal["soft"])
		draw_circle(Vector2(x, bottom), 1.4, pal["soft"])
		x += 6.0
	draw_line(Vector2(r.position.x, top), Vector2(r.end.x, top), pal["soft"], 1.0, true)
	draw_line(Vector2(r.position.x, bottom), Vector2(r.end.x, bottom), pal["soft"], 1.0, true)


func _arrow(from: Vector2, to: Vector2) -> void:
	var d := (to - from).normalized()
	var n := Vector2(-d.y, d.x)
	draw_line(from, to - d * 6.0, pal["chalk"], 2.0, true)
	draw_colored_polygon(PackedVector2Array([to, to - d * 8.0 + n * 5.0, to - d * 8.0 - n * 5.0]), pal["chalk"])


func _tick(at: Vector2) -> void:
	draw_line(at + Vector2(-5.0, 0.0), at + Vector2(5.0, 0.0), pal["chalk"], 2.0, true)


func _corners(at: Vector2, half: float, col: Color) -> void:
	var l := half * 0.5
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var p := at + Vector2(sx, sy) * half
			draw_line(p, p - Vector2(sx * l, 0.0), col, 2.0, true)
			draw_line(p, p - Vector2(0.0, sy * l), col, 2.0, true)


func _dashed_square(at: Vector2, half: float, col: Color) -> void:
	var a := at + Vector2(-half, -half)
	var b := at + Vector2(half, -half)
	var d := at + Vector2(half, half)
	var e := at + Vector2(-half, half)
	for pair in [[a, b], [b, d], [d, e], [e, a]]:
		draw_dashed_line(pair[0], pair[1], col, 2.0, 5.0)
