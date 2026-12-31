extends Control
## The small drawings in the "?" sheet, made of the same parts as the game.

const Cut = preload("res://scripts/cut.gd")
const Look = preload("res://scripts/kit/skin.gd")

var kind := ""
var pal: Dictionary = {}


func _figure(name_: String, at: Vector2, s: float, fill: Color, line: Color, wide: float = 2.0) -> void:
	var pts := Transform2D(0.0, Vector2(s, s), 0.0, at) * Cut.outline(name_)
	draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	draw_polyline(pts, line, wide, true)


func _tray(r: Rect2) -> void:
	draw_style_box(Look.box(pal["bed"], 5, pal["tray"], 4), r)


func _arrow(a: Vector2, b: Vector2) -> void:
	var mid := (a + b) / 2.0 + (b - a).orthogonal() * 0.22
	var line := PackedVector2Array()
	for i in 13:
		var t := i / 12.0
		line.append(a.lerp(mid, t).lerp(mid.lerp(b, t), t))
	draw_polyline(line, pal["mark"] if pal["ground"].get_luminance() > 0.4 else pal["leaf"], 3.0, true)
	var way := (line[12] - line[10]).normalized()
	for turn in [2.6, -2.6]:
		draw_line(b, b + way.rotated(turn) * 10.0, pal["mark"] if pal["ground"].get_luminance() > 0.4 else pal["leaf"], 3.0, true)


func _draw() -> void:
	if pal.is_empty():
		return
	var c := size / 2.0
	var paint: Color = pal["leaf"]
	match kind:
		"step_pick":
			_tray(Rect2(6, 4, size.x - 12, 46))
			_figure("fish", Vector2(size.x * 0.66, 27), 26, Color(pal["line"], 0.35), pal["line"])
			draw_style_box(Look.box(pal["tray"], 4), Rect2(6, size.y - 30, size.x - 12, 28))
			_figure("fish", Vector2(size.x * 0.28, size.y - 17), 22, pal["brass"], pal["tray_edge"])
			_arrow(Vector2(size.x * 0.28, size.y - 32), Vector2(size.x * 0.60, 38))
		"step_back":
			_tray(Rect2(6, 4, size.x - 12, 46))
			_figure("star", Vector2(size.x * 0.32, 27), 24, Color(pal["line"], 0.35), pal["line"])
			draw_style_box(Look.box(pal["tray"], 4), Rect2(6, size.y - 30, size.x - 12, 28))
			_figure("leaf", Vector2(size.x * 0.70, size.y - 16), 17, pal["brass"], pal["tray_edge"])
			_arrow(Vector2(size.x * 0.42, 34), Vector2(size.x * 0.66, size.y - 32))
		"step_figures":
			_figure("teapot", Vector2(size.x * 0.24, size.y * 0.27), 29, pal["brass"], pal["tray_edge"])
			_figure("cat", Vector2(size.x * 0.76, size.y * 0.27), 31, paint, pal["tray_edge"])
			_figure("umbrella", Vector2(size.x * 0.24, size.y * 0.76), 29, pal["wood"], pal["tray_edge"])
			_figure("snail", Vector2(size.x * 0.76, size.y * 0.77), 28, pal["soft"], pal["tray_edge"])
		"tab_rim":
			draw_rect(Rect2(c - Vector2(12, 12), Vector2(24, 24)), Color(pal["ink"], 0.25))
			draw_polyline(PackedVector2Array([c + Vector2(-12, 12), c + Vector2(-12, -12), c + Vector2(12, -12)]), pal["ink"], 5.0)
		"tab_figures":
			_figure("bird", c, 30, pal["ink"], pal["ink"], 1.0)
		"tab_tone":
			for i in 3:
				var m := Vector2(size.x * (0.2 + 0.3 * i), c.y)
				draw_circle(m, 8.0, Color("#F6EFD9") if i < 2 else Color("#20170F"))
				if i == 1:
					var half := PackedVector2Array()
					for k in 17:
						half.append(m + Vector2.RIGHT.rotated(PI * k / 16.0) * 8.0)
					draw_colored_polygon(half, Color("#20170F"))
				draw_arc(m, 8.0, 0, TAU, 28, pal["ink"], 2.0, true)
		"marked":
			_figure("heart", c, 30, pal["bed"], pal["halo"], 6.0)
			_figure("heart", c, 30, pal["bed"], pal["mark"], 3.0)
		"star":
			draw_circle(c, 17.0, pal["tray_edge"])
			_figure("star", c, 17, pal["brass"], pal["brass"], 1.0)
		"bar":
			draw_rect(Rect2(6, c.y - 6, size.x - 12, 12), pal["tray_edge"])
			draw_rect(Rect2(8, c.y - 4, (size.x - 16) * 0.55, 8), pal["brass"])
