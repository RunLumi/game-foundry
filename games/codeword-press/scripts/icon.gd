extends Control
## The drawn marks of the page. Shapes, not letters of a font, so they look the same everywhere.

var kind := ""
var ink := Color("#EDE4D3")


func _init(which: String = "", color: Color = Color("#EDE4D3")) -> void:
	kind = which
	ink = color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func tint(color: Color) -> void:
	if ink != color:
		ink = color
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	match kind:
		"menu":
			for y in [-7, 0, 7]:
				draw_line(c + Vector2(-10, y), c + Vector2(10, y), ink, 3.0, true)
		"tick":
			_line([Vector2(-9, 0), Vector2(-3, 7), Vector2(10, -8)])
		"hint":  # a lamp
			draw_arc(c + Vector2(0, -3), 8.0, PI * 0.75, PI * 2.25, 24, ink, 2.6, true)
			_line([Vector2(-5.5, 3), Vector2(-4, 7), Vector2(4, 7), Vector2(5.5, 3)])
			draw_line(c + Vector2(-3, 11), c + Vector2(3, 11), ink, 2.6, true)
		"undo":
			draw_arc(c + Vector2(1, 2), 8.0, -PI * 0.75, PI * 0.6, 24, ink, 2.8, true)
			_line([Vector2(-12, -5), Vector2(-4.5, -4), Vector2(-5, -11.5)])
		"clear":  # an eraser key: a tab with a cross
			_line([Vector2(-13, 0), Vector2(-6, -8), Vector2(12, -8), Vector2(12, 8), Vector2(-6, 8), Vector2(-13, 0)])
			draw_line(c + Vector2(-1.5, -3.5), c + Vector2(5.5, 3.5), ink, 2.4, true)
			draw_line(c + Vector2(5.5, -3.5), c + Vector2(-1.5, 3.5), ink, 2.4, true)
		"chosen":  # the tick at the end of a chosen button
			c = Vector2(size.x - 22.0, size.y / 2.0)
			draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 5), c + Vector2(8, -6)]), ink, 3.0, true)


func _line(points: Array) -> void:
	var c := size / 2.0
	draw_polyline(PackedVector2Array(points.map(func(p: Vector2) -> Vector2: return c + p)), ink, 2.8, true)
