extends Control
## Small drawings for the "?" sheet, made with the game's own furniture: three steps and the marks.

const Furniture = preload("res://scripts/furniture.gd")

## Kinds: step_door, step_slide, step_corner, dot, picked, hint, pillar, mat, bar.
var kind := "dot"
var pal: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _draw() -> void:
	if pal.is_empty():
		return
	draw_rect(Rect2(Vector2.ZERO, size), pal["floor"])
	var c := size / 2.0
	var u := size.y * 0.46
	match kind:
		"step_door":
			var wall := size.x * 0.10
			draw_rect(Rect2(size.x - wall, 0, wall, size.y), pal["wall"])
			draw_rect(Rect2(size.x - wall, size.y * 0.12, wall, size.y * 0.76), pal["floor_dark"])
			Furniture.paint(self, 0, 0, Vector2(4, size.y * 0.09), size.y * 0.41)
			_arrow(Vector2(size.x * 0.68, c.y), Vector2(size.x * 0.94, c.y))
		"step_slide":
			Furniture.paint(self, 2, 0, Vector2(3, c.y - u * 0.5), u)
			_arrow(Vector2(u * 2.0 + 6, c.y), Vector2(size.x - 9, c.y))
		"step_corner":
			u = size.y * 0.36
			Furniture.paint(self, 1, 0, Vector2(4, 4), u)
			Furniture.paint(self, 1, 1, Vector2(4, size.y - u - 4), u)
			var y := 4 + u * 0.5
			var x := size.x - u * 0.7
			_line(PackedVector2Array([Vector2(u + 8, y), Vector2(x, y), Vector2(x, size.y - 12)]))
			_head(Vector2(x, size.y - 9), Vector2.DOWN)
		"dot":
			draw_circle(c, 14, Color(pal["paper"], 0.95), true, -1.0, true)
			draw_circle(c, 10, pal["mark"], true, -1.0, true)
			draw_circle(c, 3.6, pal["paper"], true, -1.0, true)
		"picked", "hint":
			u = size.y * 0.74
			var o := c - Vector2.ONE * u / 2.0
			Furniture.paint(self, 1, 0, o, u, 1.0)
			var r := Rect2(o, Vector2.ONE * u)
			draw_rect(r, pal["paper"], false, 6.0)
			var p := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
			for k in 4:
				if kind == "picked":
					draw_line(p[k], p[(k + 1) % 4], pal["mark"], 3.0, true)
				else:
					draw_dashed_line(p[k], p[(k + 1) % 4], pal["mark"], 3.0, 5.0)
		"pillar":
			u = size.y * 0.7
			Furniture.rr(self, Rect2(c - Vector2.ONE * u / 2.0, Vector2.ONE * u), pal["wall"], 5, pal["wall_edge"], 1)
			for k in 4:
				var f := (k + 1) * u * 0.22
				draw_line(c - Vector2.ONE * u / 2.0 + Vector2(3, f), c - Vector2.ONE * u / 2.0 + Vector2(f, 3), pal["wall_edge"], 1.4, true)
		"mat":
			var r := Rect2(c - Vector2.ONE * size.y * 0.38, Vector2.ONE * size.y * 0.76)
			draw_rect(r, Color(Furniture.FELT, 0.24))
			for k in 4:
				var q := r.position + Vector2(k % 2, k / 2) * r.size
				var into := Vector2(1 - 2 * (k % 2), 1 - 2 * (k / 2)) * 9.0
				draw_line(q, q + Vector2(into.x, 0), Color("#6E2016"), 2.4, true)
				draw_line(q, q + Vector2(0, into.y), Color("#6E2016"), 2.4, true)
		"bar":
			draw_rect(Rect2(Vector2.ZERO, size), pal["paper"])
			for k in 5:
				draw_line(Vector2(3, c.y - 12 + k * 6), Vector2(size.x - 3, c.y - 12 + k * 6), pal["stave"], 1.0)
			for k in 3:
				var at := Vector2(size.x * (0.24 + k * 0.26), c.y + 6 - k * 6)
				draw_circle(at, 4.2, pal["note"], true, -1.0, true)
				draw_line(at + Vector2(3.6, 0), at + Vector2(3.6, -17), pal["note"], 1.5, true)


func _line(pts: PackedVector2Array) -> void:
	draw_polyline(pts, pal["paper"], 8.0, true)
	draw_polyline(pts, pal["mark"], 4.0, true)


func _head(at: Vector2, d: Vector2) -> void:
	var n := d.orthogonal() * 8.0
	draw_colored_polygon(PackedVector2Array([at + d * 5.0, at - d * 7.0 + n, at - d * 7.0 - n]), pal["mark"])


func _arrow(a: Vector2, z: Vector2) -> void:
	_line(PackedVector2Array([a, z - (z - a).normalized() * 6.0]))
	_head(z - (z - a).normalized() * 4.0, (z - a).normalized())
