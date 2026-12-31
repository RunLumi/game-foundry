extends Button
## Ten boards as ten islets: green with a house when done, a ring where you are, sand when still
## ahead; a bridge joins two that are done. Pressing it opens the books.

const P = preload("res://scripts/palette.gd")
const Icons = preload("res://scripts/icons.gd")

var marks: Array = []
var shape := 0


func show_marks(new_marks: Array, page: int, spoken: String) -> void:
	marks = new_marks
	shape = page
	accessibility_name = spoken
	queue_redraw()


func _draw() -> void:
	if marks.is_empty():
		return
	var step := size.x / marks.size()
	var swing := minf(size.y - 40.0, 60.0) * 0.5
	var points := PackedVector2Array()
	for i in marks.size():
		points.append(Vector2(step * (i + 0.5), size.y * 0.5 + swing * sin(i * 1.7 + shape * 2.1) + 2.0))
	for i in points.size() - 1:
		if str(marks[i]).ends_with("done") and str(marks[i + 1]).ends_with("done"):
			Icons.bridge(self, points[i], points[i + 1], 5.0)
		else:
			Icons.dots(self, points[i], points[i + 1], P.EDGE, 1.3, 6.0)
	for i in marks.size():
		paint_mark(self, str(marks[i]), points[i], 24.0, i + shape * 10)


## "done", "begun", "open", and the same with "here_" in front.
static func paint_mark(on: CanvasItem, mark: String, c: Vector2, u: float, seed: int = 3) -> void:
	if mark.begins_with("here"):
		on.draw_circle(c, u * 0.62, P.PAGE, true, -1.0, true)
		on.draw_arc(c, u * 0.6, 0.0, TAU, 32, P.CREAM, 2.5, true)
	match mark.trim_prefix("here_"):
		"done":
			Icons.isle(on, c, u * 0.3, seed, 1.0, 1.3)
		"begun":
			on.draw_circle(c, u * 0.24, P.SAND, true, -1.0, true)
			on.draw_circle(c, u * 0.11, P.INK, true, -1.0, true)
		_:
			on.draw_circle(c, u * 0.2, P.PAGE, true, -1.0, true)
			on.draw_arc(c, u * 0.2, 0.0, TAU, 20, P.MUTED, 2.0, true)
