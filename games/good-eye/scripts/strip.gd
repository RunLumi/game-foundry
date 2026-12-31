extends Button
## The ten boards of a chapter as small papers: cut in two when done, whole with a ring when
## current, an outline when open, a dot when still closed. Pressing it opens the map.

const P = preload("res://scripts/palette.gd")

var marks: Array = []
var paper: Dictionary = P.PAPERS[0]


func show_marks(new_marks: Array, colors: Dictionary, spoken: String) -> void:
	marks = new_marks
	paper = colors
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	var step := size.x / maxf(1.0, marks.size())
	for i in marks.size():
		paint_mark(self, str(marks[i]), Vector2(step * (i + 0.5), size.y * 0.5), 9.0, paper)


static func paint_mark(on: CanvasItem, mark: String, c: Vector2, r: float, colors: Dictionary) -> void:
	match mark:
		"passed", "current_passed":
			on.draw_colored_polygon(_half(c + Vector2(0, 1.5), r, 0.0), colors["paper"])
			on.draw_colored_polygon(_half(c - Vector2(0, 1.5), r, PI), colors["light"])
			if mark == "current_passed":
				on.draw_arc(c, r + 6.0, 0.0, TAU, 32, P.INK, 2.5, true)
		"current":
			on.draw_circle(c, r, colors["paper"], true, -1.0, true)
			on.draw_arc(c, r + 6.0, 0.0, TAU, 32, P.INK, 2.5, true)
		"open":
			on.draw_arc(c, r, 0.0, TAU, 32, P.INK, 2.0, true)
		_:
			on.draw_circle(c, 3.0, P.MUTED, true, -1.0, true)


static func _half(c: Vector2, r: float, from: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 13:
		points.append(c + Vector2.from_angle(from + PI * i / 12.0) * r)
	return points
